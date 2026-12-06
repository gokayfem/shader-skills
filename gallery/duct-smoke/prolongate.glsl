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

// Baffle-aware masked bilinear prolongation: p_f += P(e_c).
// Prevents interpolating coarse corrections across solid walls or the interior baffle.
// iChannel0 = fine p, iChannel1 = coarse e_c, iChannel2 = fine mgMask[l], iChannel3 = coarse mgMask[l+1]

bool sameBaffleSide(vec2 pf, vec2 pc) {
    if (BAFFLE_LEN <= 0.005) return true;
    const vec2 nBaf = vec2(0.70710678, 0.70710678);
    const vec2 dirBaf = vec2(0.70710678, -0.70710678);
    float rTip = clamp(1.0 - BAFFLE_LEN, 0.44, 0.99);
    float rf = dot(pf - DUCT_BEND_CENTER, dirBaf);
    float rc = dot(pc - DUCT_BEND_CENTER, dirBaf);
    if (rf > rTip - 0.06 && rc > rTip - 0.06) {
        float sf = dot(pf - DUCT_BEND_CENTER, nBaf);
        float sc = dot(pc - DUCT_BEND_CENTER, nBaf);
        if (sf * sc < 0.0) return false;
    }
    return true;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 fSize = ivec2(iResolution.xy);
    vec4 mf = texelFetch(iChannel2, ij, 0);
    if (mf.a < 0.5 || mf.a > 1.5) {
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }

    float pF = texelFetch(iChannel0, ij, 0).r;
    ivec2 cSize = textureSize(iChannel1, 0);
    vec2 pf = uvToDuct((vec2(ij) + 0.5) / vec2(fSize));
    vec2 pos = (vec2(ij) + 0.5) * 0.5 - 0.5;
    ivec2 i0 = ivec2(floor(pos));
    vec2 f = pos - vec2(i0);

    float acc = 0.0;
    float wSum = 0.0;
    for (int dy = 0; dy <= 1; dy++) {
        float wy = dy == 0 ? (1.0 - f.y) : f.y;
        for (int dx = 0; dx <= 1; dx++) {
            float wx = dx == 0 ? (1.0 - f.x) : f.x;
            ivec2 c = i0 + ivec2(dx, dy);
            if (c.x >= 0 && c.x < cSize.x && c.y >= 0 && c.y < cSize.y) {
                float ac = texelFetch(iChannel3, c, 0).a;
                if (ac > 0.5 && ac < 1.5) {
                    vec2 pc = uvToDuct((vec2(c) + 0.5) / vec2(cSize));
                    if (sameBaffleSide(pf, pc)) {
                        float w = wx * wy;
                        acc += w * texelFetch(iChannel1, c, 0).r;
                        wSum += w;
                    }
                }
            }
        }
    }

    float corr = wSum > 1e-6 ? (acc / wSum) : 0.0;
    fragColor = vec4(pF + corr, 0.0, 0.0, 1.0);
}
