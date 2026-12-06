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
    float pulse = 1.0 + 0.12 * sin(5.4 * time + 3.4 * s);
    return (INLET_SPEED / DUCT_DOMAIN_SIZE) * prof * pulse;
}

// Discrete MAC velocity divergence pass.
// iFrame == 0 (pre-projection):
//   iChannel0 = vel, iChannel1 = mask level 0 -> outputs vec4(-div, div, 0.0, 1.0) into rhsLevels[0].
// iFrame == 1 (post-projection diagnostic pack):
//   iChannel0 = projected vel, iChannel1 = mask level 0, iChannel2 = p, iChannel3 = rhs (with preDiv in .g)
//   -> outputs vec4(p, residual, preDiv, postDiv) into diag.

float computeDiv(sampler2D velTex, sampler2D maskTex, ivec2 ij, ivec2 size) {
    float cellType = texelFetch(maskTex, ij, 0).a;
    if (cellType < 0.5 || cellType > 1.5) return 0.0;

    float uL = texelFetch(velTex, ij, 0).r;
    float vB = texelFetch(velTex, ij, 0).g;

    ivec2 rightIj = ij + ivec2(1, 0);
    float kR = rightIj.x < size.x ? texelFetch(maskTex, rightIj, 0).a : 0.0;
    float uR = (kR > 0.5) ? texelFetch(velTex, rightIj, 0).r : 0.0;

    ivec2 topIj = ij + ivec2(0, 1);
    float kT = topIj.y < size.y ? texelFetch(maskTex, topIj, 0).a : 0.0;
    float vT = (kT > 0.5) ? texelFetch(velTex, topIj, 0).g : 0.0;

    float kL = ij.x > 0 ? texelFetch(maskTex, ij - ivec2(1, 0), 0).a : 1.0;
    if (ij.x > 0 && kL < 0.5) uL = 0.0;

    float kB = ij.y > 0 ? texelFetch(maskTex, ij - ivec2(0, 1), 0).a : 0.0;
    if (kB < 0.5) vB = 0.0;

    float invH = float(size.x);
    return invH * ((uR - uL) + (vT - vB));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    float div = computeDiv(iChannel0, iChannel1, ij, size);

    if (iFrame == 0) {
        fragColor = vec4(-div, div, 0.0, 1.0);
        return;
    }

    vec4 m = texelFetch(iChannel1, ij, 0);
    float pC = texelFetch(iChannel2, ij, 0).r;
    vec4 rhs = texelFetch(iChannel3, ij, 0);
    float res = 0.0;
    if (m.a > 0.5 && m.a < 1.5 && m.b > 1e-6) {
        float wW = ij.x > 0 ? texelFetch(iChannel1, ij - ivec2(1, 0), 0).r : 0.0;
        float wS = ij.y > 0 ? texelFetch(iChannel1, ij - ivec2(0, 1), 0).g : 0.0;
        float pW = ij.x > 0 ? texelFetch(iChannel2, ij - ivec2(1, 0), 0).r : 0.0;
        float pE = ij.x + 1 < size.x ? texelFetch(iChannel2, ij + ivec2(1, 0), 0).r : 0.0;
        float pS = ij.y > 0 ? texelFetch(iChannel2, ij - ivec2(0, 1), 0).r : 0.0;
        float pN = ij.y + 1 < size.y ? texelFetch(iChannel2, ij + ivec2(0, 1), 0).r : 0.0;
        float invH2 = float(size.x) * float(size.x);
        float Ap = invH2 * (m.b * pC - wW * pW - m.r * pE - wS * pS - m.g * pN);
        res = rhs.r - Ap;
    }
    fragColor = vec4(pC, res, rhs.g, div);
}
