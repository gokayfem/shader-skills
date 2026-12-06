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

// Smoke dye advection using RK2 backtrace + clamped Catmull-Rom cubic interpolation.
// Zero artificial interior decay so dye mass balance reflects pure transport and outflow.
// iChannel0 = previous dye (RGBA32F: .r = smoke density, .g = tracer streak, .b = vorticity)
// iChannel1 = projected/advected vel (RGBA32F)
// iChannel2 = mask level 0 (RGBA32F)

float bilerpVel(sampler2D tex, vec2 coord, int ch, ivec2 size) {
    vec2 c = clamp(coord, vec2(0.0), vec2(size - 1));
    ivec2 i0 = ivec2(floor(c));
    ivec2 i1 = min(i0 + 1, size - 1);
    vec2 f = c - vec2(i0);
    vec4 v00 = texelFetch(tex, i0, 0);
    vec4 v10 = texelFetch(tex, ivec2(i1.x, i0.y), 0);
    vec4 v01 = texelFetch(tex, ivec2(i0.x, i1.y), 0);
    vec4 v11 = texelFetch(tex, i1, 0);
    float a = ch == 0 ? mix(v00.r, v10.r, f.x) : mix(v00.g, v10.g, f.x);
    float b = ch == 0 ? mix(v01.r, v11.r, f.x) : mix(v01.g, v11.g, f.x);
    return mix(a, b, f.y);
}

vec2 sampleMACVel(sampler2D tex, vec2 uv, ivec2 size) {
    vec2 n = vec2(size);
    return vec2(
        bilerpVel(tex, uv * n - vec2(0.0, 0.5), 0, size),
        bilerpVel(tex, uv * n - vec2(0.5, 0.0), 1, size)
    );
}

vec2 catmullWeights(float t, out float w0, out float w1, out float w2, out float w3) {
    float t2 = t * t, t3 = t2 * t;
    w0 = -0.5 * t + t2 - 0.5 * t3;
    w1 = 1.0 - 2.5 * t2 + 1.5 * t3;
    w2 = 0.5 * t + 2.0 * t2 - 1.5 * t3;
    w3 = -0.5 * t2 + 0.5 * t3;
    return vec2(t, 1.0 - t);
}

vec2 sampleDyeBicubicClamped(sampler2D tex, vec2 uv, ivec2 size) {
    vec2 c = clamp(uv * vec2(size) - 0.5, vec2(0.0), vec2(size - 1));
    ivec2 i0 = ivec2(floor(c));
    vec2 f = c - vec2(i0);

    float wx0, wx1, wx2, wx3;
    float wy0, wy1, wy2, wy3;
    catmullWeights(f.x, wx0, wx1, wx2, wx3);
    catmullWeights(f.y, wy0, wy1, wy2, wy3);

    vec2 acc = vec2(0.0);
    vec2 minVal = vec2(1e9);
    vec2 maxVal = vec2(-1e9);

    for (int dy = -1; dy <= 2; dy++) {
        float wy = dy == -1 ? wy0 : (dy == 0 ? wy1 : (dy == 1 ? wy2 : wy3));
        int py = clamp(i0.y + dy, 0, size.y - 1);
        vec2 row = vec2(0.0);
        for (int dx = -1; dx <= 2; dx++) {
            float wx = dx == -1 ? wx0 : (dx == 0 ? wx1 : (dx == 1 ? wx2 : wx3));
            int px = clamp(i0.x + dx, 0, size.x - 1);
            vec2 s = texelFetch(tex, ivec2(px, py), 0).rg;
            row += wx * s;
            if ((dx == 0 || dx == 1) && (dy == 0 || dy == 1)) {
                minVal = min(minVal, s);
                maxVal = max(maxVal, s);
            }
        }
        acc += wy * row;
    }
    return clamp(acc, max(minVal, vec2(0.0)), maxVal);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    vec2 n = vec2(size);
    vec2 uv = (vec2(ij) + 0.5) / n;
    vec2 p = uvToDuct(uv);
    float cellType = texelFetch(iChannel2, ij, 0).a;

    if (cellType < 0.5) {
        fragColor = vec4(0.0);
        return;
    }

    if (iFrame == 0) {
        // Seed an initial smoke core in the inlet leg so frame 1 is immediately readable.
        float s = (p.y + 0.55) / DUCT_HALF_WIDTH;
        float prof = 1.0 - smoothstep(0.76, 0.96, abs(s));
        float puff = (1.0 - smoothstep(-0.83, -0.45, p.x)) * prof;
        fragColor = vec4(puff, puff, 0.0, 1.0);
        return;
    }

    vec2 v0 = sampleMACVel(iChannel1, uv, size);
    vec2 vMid = sampleMACVel(iChannel1, uv - 0.5 * SOLVER_DT * v0, size);
    vec2 src = uv - SOLVER_DT * vMid;

    vec2 dye = vec2(0.0);
    if (src.x < 0.0 && abs(p.y + 0.55) < DUCT_HALF_WIDTH) {
        float s = (p.y + 0.55) / DUCT_HALF_WIDTH;
        float core = 1.0 - smoothstep(0.76, 0.96, abs(s));
        float ribbon = 0.68 + 0.32 * cos(6.2 * iTime + 8.5 * s);
        dye = vec2(core * ribbon, core * (0.5 + 0.5 * sin(4.0 * s + 4.4 * iTime)));
    } else if (cellType < 1.5) {
        dye = sampleDyeBicubicClamped(iChannel0, src, size);
        if (p.x < -0.78) {
            float s = (p.y + 0.55) / DUCT_HALF_WIDTH;
            float jet = (1.0 - smoothstep(-0.85, -0.78, p.x)) * (1.0 - smoothstep(0.76, 0.96, abs(s)));
            float ribbon = 0.68 + 0.32 * cos(6.2 * iTime + 8.5 * s);
            dye.r = max(dye.r, jet * ribbon);
            dye.g = max(dye.g, jet * (0.5 + 0.5 * sin(4.0 * s + 4.4 * iTime)));
        }
    }

    // Compute local curl for visual/diagnostic richness.
    ivec2 xm = clamp(ij - ivec2(1, 0), ivec2(0), size - 1);
    ivec2 xp = clamp(ij + ivec2(1, 0), ivec2(0), size - 1);
    ivec2 ym = clamp(ij - ivec2(0, 1), ivec2(0), size - 1);
    ivec2 yp = clamp(ij + ivec2(0, 1), ivec2(0), size - 1);
    float dvdx = 0.5 * n.x * (texelFetch(iChannel1, xp, 0).g - texelFetch(iChannel1, xm, 0).g);
    float dudy = 0.5 * n.y * (texelFetch(iChannel1, yp, 0).r - texelFetch(iChannel1, ym, 0).r);
    float curl = dvdx - dudy;

    fragColor = vec4(dye.r, dye.g, curl, 1.0);
}
