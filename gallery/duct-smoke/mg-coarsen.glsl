// Shared canonical 90-degree elbow-duct geometry, grid transforms, and inflow profile.
// Canonical geometry shared with glsl-studies (vfx_realistic/11_bent_duct_smoke.glsl):
//   Bend center C = (-0.15, 0.15), channel width W = 0.60 (half-width 0.30),
//   extruded Z-depth D = 0.60 (|z| <= 0.30), glass wall thickness t_wall = 0.045,
//   bend centerline R_bend = 0.70 (R_in = 0.40, R_out = 1.00), theta in [-PI/2, 0],
//   inlet leg x in [-0.85, -0.15] at y = -0.55, outlet leg y in [0.15, 0.85] at x = 0.55.
//   Interior baffle at theta = -PI/4 from r = 1.00 inward by BAFFLE_LEN (default 0.30), thickness 0.05.
//   2D [0,1]^2 simulation mapping: x = -0.85 + 1.80 * u, y = -0.95 + 1.80 * v.

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: sdf2d ----
float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

// ---- shader ----
const float BAFFLE_LEN = 0.30;
const float INLET_SPEED = 1.15;
const float SOLVER_DT = 0.012;

const vec2 DUCT_BEND_CENTER = vec2(-0.15, 0.15);
const float DUCT_HALF_WIDTH = 0.30;
const float DUCT_BEND_R = 0.70;
const float DUCT_WALL_T = 0.045;
const float DUCT_HALF_DEPTH = 0.30;
const float DUCT_DOMAIN_SIZE = 1.80;
const vec2 DUCT_DOMAIN_ORIGIN = vec2(-0.85, -0.95);

vec2 uvToDuct(vec2 uv) {
    return DUCT_DOMAIN_ORIGIN + DUCT_DOMAIN_SIZE * uv;
}

vec2 ductToUv(vec2 p) {
    return (p - DUCT_DOMAIN_ORIGIN) / DUCT_DOMAIN_SIZE;
}

float ductChannelSDF(vec2 p) {
    float dIn = sdSegment(p, vec2(-2.0, -0.55), vec2(-0.15, -0.55));
    float dOut = sdSegment(p, vec2(0.55, 0.15), vec2(0.55, 2.0));
    vec2 q = p - DUCT_BEND_CENTER;
    float dArc = (q.x >= 0.0 && q.y <= 0.0)
        ? abs(length(q) - DUCT_BEND_R)
        : min(length(q - vec2(0.0, -DUCT_BEND_R)), length(q - vec2(DUCT_BEND_R, 0.0)));
    return min(min(dIn, dOut), dArc) - DUCT_HALF_WIDTH;
}

float ductBaffleSDF(vec2 p) {
    if (BAFFLE_LEN <= 0.005) return 1e5;
    const vec2 dir = vec2(0.70710678, -0.70710678);
    float rTip = clamp(1.0 - BAFFLE_LEN, 0.44, 0.99);
    vec2 a = DUCT_BEND_CENTER + rTip * dir;
    vec2 b = DUCT_BEND_CENTER + 1.02 * dir;
    return sdSegment(p, a, b) - 0.025;
}

// Negative inside open fluid domain, positive inside solid duct walls or baffle.
float ductFluidSDF(vec2 p) {
    return max(ductChannelSDF(p), -ductBaffleSDF(p));
}

float ductInletVelocity(vec2 uv, float time) {
    vec2 p = uvToDuct(uv);
    float s = (p.y + 0.55) / DUCT_HALF_WIDTH;
    float prof = max(0.0, 1.0 - s * s * s * s);
    float pulse = 1.0 + 0.07 * sin(4.2 * time + 2.8 * s);
    return (INLET_SPEED / DUCT_DOMAIN_SIZE) * prof * pulse;
}

// Geometric coarse-grid Poisson operator bake: builds exact symmetric -Delta_{h_l} at level l+1
// while keeping the interior baffle watertight (non-bridging) down to the coarsest level.
// @see https://github.com/vassvik/vertex-grid-multigrid/blob/a074401020db3eab256111a3e2ae11ee92a8f5a2/main.odin#L522

float coarseKind(ivec2 ij, ivec2 size) {
    if (ij.x < 0 || ij.x >= size.x || ij.y < 0 || ij.y >= size.y) return 0.0;
    vec2 uv = (vec2(ij) + 0.5) / vec2(size);
    vec2 p = uvToDuct(uv);
    float wallPad = 0.52 * DUCT_DOMAIN_SIZE / float(size.x);
    if (ductChannelSDF(p) >= wallPad) return 0.0;
    // Keep baffle at least ~0.65 coarse cell half-diagonal thick so it never develops pinholes.
    float pad = max(0.0, 0.62 * DUCT_DOMAIN_SIZE / float(size.x) - 0.025);
    if (ductBaffleSDF(p) < pad) return 0.0;
    if (ij.y == size.y - 1) return 2.0;
    return 1.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    float c = coarseKind(ij, size);
    if (c < 0.5 || c > 1.5) {
        fragColor = vec4(0.0, 0.0, 0.0, c);
        return;
    }

    float kW = coarseKind(ij + ivec2(-1, 0), size);
    float kE = coarseKind(ij + ivec2(1, 0), size);
    float kS = coarseKind(ij + ivec2(0, -1), size);
    float kN = coarseKind(ij + ivec2(0, 1), size);

    float wW = (kW > 0.5 && kW < 1.5) ? 1.0 : 0.0;
    float wE = (kE > 0.5 && kE < 1.5) ? 1.0 : 0.0;
    float wS = (kS > 0.5 && kS < 1.5) ? 1.0 : 0.0;
    float wN = (kN > 0.5 && kN < 1.5) ? 1.0 : 0.0;
    float wDir = (kN > 1.5 ? 1.0 : 0.0) + (kE > 1.5 ? 1.0 : 0.0)
               + (kS > 1.5 ? 1.0 : 0.0) + (kW > 1.5 ? 1.0 : 0.0);

    float wD = wW + wE + wS + wN + wDir;
    fragColor = vec4(wE, wN, wD, 1.0);
}
