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

// Staggered MAC velocity advection (RK2 semi-Lagrangian) + inlet jet + mild vorticity confinement.
// iChannel0 = previous vel (RGBA32F: .r = u at left face, .g = v at bottom face)
// iChannel1 = previous dye (RGBA32F)
// iChannel2 = mask level 0 (RGBA32F)

float bilerpChannel(sampler2D tex, vec2 coord, int ch, ivec2 size) {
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

float cubicVelChannel(sampler2D tex, vec2 coord, int ch, ivec2 size) {
    vec2 c = clamp(coord, vec2(0.0), vec2(size - 1));
    ivec2 i0 = ivec2(floor(c));
    vec2 f = c - vec2(i0);
    vec2 f2 = f * f, f3 = f2 * f;
    float wx[4], wy[4];
    wx[0] = -0.5 * f.x + f2.x - 0.5 * f3.x;
    wx[1] = 1.0 - 2.5 * f2.x + 1.5 * f3.x;
    wx[2] = 0.5 * f.x + 2.0 * f2.x - 1.5 * f3.x;
    wx[3] = -0.5 * f2.x + 0.5 * f3.x;
    wy[0] = -0.5 * f.y + f2.y - 0.5 * f3.y;
    wy[1] = 1.0 - 2.5 * f2.y + 1.5 * f3.y;
    wy[2] = 0.5 * f.y + 2.0 * f2.y - 1.5 * f3.y;
    wy[3] = -0.5 * f2.y + 0.5 * f3.y;
    float acc = 0.0, minV = 1e9, maxV = -1e9;
    for (int dy = -1; dy <= 2; dy++) {
        int py = clamp(i0.y + dy, 0, size.y - 1);
        float row = 0.0;
        for (int dx = -1; dx <= 2; dx++) {
            int px = clamp(i0.x + dx, 0, size.x - 1);
            vec4 texv = texelFetch(tex, ivec2(px, py), 0);
            float s = ch == 0 ? texv.r : texv.g;
            row += wx[dx + 1] * s;
            if ((dx == 0 || dx == 1) && (dy == 0 || dy == 1)) {
                minV = min(minV, s);
                maxV = max(maxV, s);
            }
        }
        acc += wy[dy + 1] * row;
    }
    return clamp(acc, minV, maxV);
}

vec2 sampleMAC(sampler2D tex, vec2 uv, ivec2 size) {
    vec2 n = vec2(size);
    float u = bilerpChannel(tex, uv * n - vec2(0.0, 0.5), 0, size);
    float v = bilerpChannel(tex, uv * n - vec2(0.5, 0.0), 1, size);
    return vec2(u, v);
}

vec2 sampleMACCubic(sampler2D tex, vec2 uv, ivec2 size) {
    vec2 n = vec2(size);
    float u = cubicVelChannel(tex, uv * n - vec2(0.0, 0.5), 0, size);
    float v = cubicVelChannel(tex, uv * n - vec2(0.5, 0.0), 1, size);
    return vec2(u, v);
}

float cellCurl(sampler2D tex, ivec2 ij, ivec2 size, float invH) {
    ivec2 xm = clamp(ij - ivec2(1, 0), ivec2(0), size - 1);
    ivec2 xp = clamp(ij + ivec2(1, 0), ivec2(0), size - 1);
    ivec2 ym = clamp(ij - ivec2(0, 1), ivec2(0), size - 1);
    ivec2 yp = clamp(ij + ivec2(0, 1), ivec2(0), size - 1);
    float vR = 0.5 * (texelFetch(tex, xp, 0).g + texelFetch(tex, clamp(xp + ivec2(0, 1), ivec2(0), size - 1), 0).g);
    float vL = 0.5 * (texelFetch(tex, xm, 0).g + texelFetch(tex, clamp(xm + ivec2(0, 1), ivec2(0), size - 1), 0).g);
    float uT = 0.5 * (texelFetch(tex, yp, 0).r + texelFetch(tex, clamp(yp + ivec2(1, 0), ivec2(0), size - 1), 0).r);
    float uB = 0.5 * (texelFetch(tex, ym, 0).r + texelFetch(tex, clamp(ym + ivec2(1, 0), ivec2(0), size - 1), 0).r);
    return 0.5 * invH * ((vR - vL) - (uT - uB));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    vec2 n = vec2(size);

    float mC = texelFetch(iChannel2, ij, 0).a;
    float mL = ij.x > 0 ? texelFetch(iChannel2, ij - ivec2(1, 0), 0).a : 0.0;
    float mB = ij.y > 0 ? texelFetch(iChannel2, ij - ivec2(0, 1), 0).a : 0.0;

    if (iFrame == 0) {
        vec2 uvU = (vec2(ij) + vec2(0.0, 0.5)) / n;
        float u0 = (ij.x == 0 && mC > 0.5 && mC < 1.5) ? ductInletVelocity(uvU, 0.0) : 0.0;
        fragColor = vec4(u0, 0.0, 0.0, 1.0);
        return;
    }

    float uNew = 0.0;
    float vNew = 0.0;

    bool uInlet = (ij.x == 0 && mC > 0.5 && mC < 1.5);
    bool uInterior = (ij.x > 0 && mC > 0.5 && mC < 1.5 && mL > 0.5 && mL < 1.5);

    if (uInlet) {
        vec2 uvU = (vec2(ij) + vec2(0.0, 0.5)) / n;
        uNew = ductInletVelocity(uvU, iTime);
    } else if (uInterior) {
        vec2 posU = (vec2(ij) + vec2(0.0, 0.5)) / n;
        vec2 v0 = sampleMAC(iChannel0, posU, size);
        vec2 vMid = sampleMAC(iChannel0, posU - 0.5 * SOLVER_DT * v0, size);
        vec2 src = posU - SOLVER_DT * vMid;
        uNew = sampleMACCubic(iChannel0, src, size).x;
    }

    bool vOutlet = (mC > 1.5 && mB > 0.5 && mB < 1.5);
    bool vInterior = (ij.y > 0 && mC > 0.5 && mC < 1.5 && mB > 0.5 && mB < 1.5);

    if (vOutlet) {
        vNew = max(0.0, texelFetch(iChannel0, ij - ivec2(0, 1), 0).g);
    } else if (vInterior) {
        vec2 posV = (vec2(ij) + vec2(0.5, 0.0)) / n;
        vec2 v0 = sampleMAC(iChannel0, posV, size);
        vec2 vMid = sampleMAC(iChannel0, posV - 0.5 * SOLVER_DT * v0, size);
        vec2 src = posV - SOLVER_DT * vMid;
        vNew = sampleMACCubic(iChannel0, src, size).y;
        if (ij.x <= 2) {
            float s = (uvToDuct(posV).y + 0.55) / DUCT_HALF_WIDTH;
            vNew += 0.05 * (INLET_SPEED / DUCT_DOMAIN_SIZE) * sin(7.5 * iTime) * max(0.0, 1.0 - s * s);
        }
    }

    // Vorticity confinement inside interior fluid cells (>=3 cells from solid walls) to keep boundary layers clean.
    bool vcSafe = ij.x > 3 && ij.x < size.x - 3 && ij.y > 3 && ij.y < size.y - 3;
    if (vcSafe) {
        float mR = texelFetch(iChannel2, ij + ivec2(2, 0), 0).a;
        float mL2 = texelFetch(iChannel2, ij - ivec2(2, 0), 0).a;
        float mT = texelFetch(iChannel2, ij + ivec2(0, 2), 0).a;
        float mB2 = texelFetch(iChannel2, ij - ivec2(0, 2), 0).a;
        vcSafe = (mR > 0.5 && mR < 1.5 && mL2 > 0.5 && mL2 < 1.5 && mT > 0.5 && mT < 1.5 && mB2 > 0.5 && mB2 < 1.5);
    }
    if (uInterior && vcSafe) {
        float wC = cellCurl(iChannel0, ij, size, n.x);
        float wL = abs(cellCurl(iChannel0, ij - ivec2(1, 0), size, n.x));
        float wR = abs(cellCurl(iChannel0, ij + ivec2(1, 0), size, n.x));
        float wD = abs(cellCurl(iChannel0, ij - ivec2(0, 1), size, n.x));
        float wU = abs(cellCurl(iChannel0, ij + ivec2(0, 1), size, n.x));
        vec2 grad = 0.5 * n.x * vec2(wR - wL, wU - wD);
        float gl = length(grad);
        if (gl > 1e-4) {
            vec2 eta = grad / gl;
            float eps = 0.36 / n.x;
            uNew += SOLVER_DT * eps * (eta.y * wC);
        }
    }
    if (vInterior && vcSafe) {
        float wC = cellCurl(iChannel0, ij, size, n.x);
        float wL = abs(cellCurl(iChannel0, ij - ivec2(1, 0), size, n.x));
        float wR = abs(cellCurl(iChannel0, ij + ivec2(1, 0), size, n.x));
        float wD = abs(cellCurl(iChannel0, ij - ivec2(0, 1), size, n.x));
        float wU = abs(cellCurl(iChannel0, ij + ivec2(0, 1), size, n.x));
        vec2 grad = 0.5 * n.x * vec2(wR - wL, wU - wD);
        float gl = length(grad);
        if (gl > 1e-4) {
            vec2 eta = grad / gl;
            float eps = 0.36 / n.x;
            vNew += SOLVER_DT * eps * (-eta.x * wC);
        }
    }

    fragColor = vec4(uNew, vNew, 0.0, 1.0);
}
