// Single-frame approximation of Buffer A + Image. Periodic wind phases and wave frequencies, spatial AA instead of temporal history.
// Shared scene, wind deformation, slate bank, water reflection, and camera uniforms for temporal-slate-reed.
#define FEAT_SKY   0.0
#define FEAT_SLATE 1.0
#define FEAT_WATER 2.0
#define FEAT_REED  3.0

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;

// ---- shader-skills library: hash ----
// PCG-style 1D integer hash.
uint pcgHash(uint v) {
    uint state = v * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}
// 3D integer hash, three decorrelated outputs.
uvec3 pcg3d(uvec3 v) {
    v = v * 1664525u + 1013904223u;
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    v ^= v >> 16u;
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    return v;
}
// Map a uint to [0,1) using the top 24 bits, so the result can never round up to 1.0.
float uintToUnit(uint h) { return float(h >> 8u) * (1.0 / 16777216.0); }
vec2 uintToUnit(uvec2 h) { return vec2(h >> 8u) * (1.0 / 16777216.0); }
vec3 uintToUnit(uvec3 h) { return vec3(h >> 8u) * (1.0 / 16777216.0); }
vec4 uintToUnit(uvec4 h) { return vec4(h >> 8u) * (1.0 / 16777216.0); }
// Random float in [0,1) for an integer-valued 2D input.
float hash12(vec2 p) {
    uvec2 q = uvec2(ivec2(floor(p)));
    return uintToUnit(pcgHash(q.x + pcgHash(q.y)));
}
// Random vec2 in [0,1)^2 for an integer-valued 2D input.
vec2 hash22(vec2 p) {
    ivec2 q = ivec2(floor(p));
    return uintToUnit(pcg3d(uvec3(q.x, q.y, 0x2545u))).xy;
}
// Random vec3 in [0,1)^3 for an integer-valued 3D input.
vec3 hash33(vec3 p) { return uintToUnit(pcg3d(uvec3(ivec3(floor(p))))); }
// Random vec3 in [0,1)^3 for an integer-valued 2D input.
vec3 hash32(vec2 p) {
    ivec2 q = ivec2(floor(p));
    return uintToUnit(pcg3d(uvec3(q.x, q.y, 0x9E37u)));
}

// ---- shader-skills library: noise ----
// Quintic fade 6t^5 - 15t^4 + 10t^3: C2-continuous interpolation weights for lattice noise.
vec2 quinticFade(vec2 f) { return f * f * f * (f * (f * 6.0 - 15.0) + 10.0); }
vec3 quinticFade(vec3 f) { return f * f * f * (f * (f * 6.0 - 15.0) + 10.0); }
// Derivative of quinticFade: 30 t^2 (t - 1)^2.
vec2 quinticFadeDeriv(vec2 f) { return 30.0 * f * f * (f * (f - 2.0) + 1.0); }
vec3 quinticFadeDeriv(vec3 f) { return 30.0 * f * f * (f * (f - 2.0) + 1.0); }
// Unit gradient for a 2D lattice point.
vec2 latticeGradient(vec2 cell) {
    float a = TAU * hash12(cell);
    return vec2(cos(a), sin(a));
}
// 2D gradient (Perlin-style) noise with analytic derivatives. Returns vec3(value, d/dx, d/dy). Gradient noise has less grid-aligned blockiness than value noise. Prefer it for fBm.
vec3 gradientNoiseD(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = quinticFade(f), du = quinticFadeDeriv(f);
    vec2 ga = latticeGradient(i);
    vec2 gb = latticeGradient(i + vec2(1.0, 0.0));
    vec2 gc = latticeGradient(i + vec2(0.0, 1.0));
    vec2 gd = latticeGradient(i + vec2(1.0, 1.0));
    float va = dot(ga, f);
    float vb = dot(gb, f - vec2(1.0, 0.0));
    float vc = dot(gc, f - vec2(0.0, 1.0));
    float vd = dot(gd, f - vec2(1.0, 1.0));
    float k = va - vb - vc + vd;
    float value = va + u.x * (vb - va) + u.y * (vc - va) + u.x * u.y * k;
    vec2 deriv = ga + u.x * (gb - ga) + u.y * (gc - ga) + u.x * u.y * (ga - gb - gc + gd)
               + du * (vec2(vb - va, vc - va) + u.yx * k);
    return vec3(value, deriv);
}
// 2D gradient noise.
float gradientNoise(vec2 p) { return gradientNoiseD(p).x; }
// Dot product of a hashed 3D gradient with the offset to its lattice corner.
float latticeGradDot(vec3 cell, vec3 corner, vec3 f) {
    vec3 g = hash33(cell + corner) * 2.0 - 1.0;
    return dot(g, f - corner);
}
// 3D gradient noise.
float gradientNoise(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = quinticFade(f);
    return mix(mix(mix(latticeGradDot(i, vec3(0, 0, 0), f), latticeGradDot(i, vec3(1, 0, 0), f), u.x),
                   mix(latticeGradDot(i, vec3(0, 1, 0), f), latticeGradDot(i, vec3(1, 1, 0), f), u.x), u.y),
               mix(mix(latticeGradDot(i, vec3(0, 0, 1), f), latticeGradDot(i, vec3(1, 0, 1), f), u.x),
                   mix(latticeGradDot(i, vec3(0, 1, 1), f), latticeGradDot(i, vec3(1, 1, 1), f), u.x), u.y), u.z);
}
// 3D gradient noise with analytic derivatives. Returns vec4(value, d/dx, d/dy, d/dz); value equals gradientNoise(p). The trilinear blend is expanded as a polynomial in the fade weights, so the gradient is the same blend of the corner gradients plus the chain-rule term of the fade.
vec4 gradientNoiseD(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = quinticFade(f), du = quinticFadeDeriv(f);
    vec3 g000 = hash33(i) * 2.0 - 1.0;
    vec3 g100 = hash33(i + vec3(1, 0, 0)) * 2.0 - 1.0;
    vec3 g010 = hash33(i + vec3(0, 1, 0)) * 2.0 - 1.0;
    vec3 g110 = hash33(i + vec3(1, 1, 0)) * 2.0 - 1.0;
    vec3 g001 = hash33(i + vec3(0, 0, 1)) * 2.0 - 1.0;
    vec3 g101 = hash33(i + vec3(1, 0, 1)) * 2.0 - 1.0;
    vec3 g011 = hash33(i + vec3(0, 1, 1)) * 2.0 - 1.0;
    vec3 g111 = hash33(i + vec3(1, 1, 1)) * 2.0 - 1.0;
    float v000 = dot(g000, f);
    float v100 = dot(g100, f - vec3(1, 0, 0));
    float v010 = dot(g010, f - vec3(0, 1, 0));
    float v110 = dot(g110, f - vec3(1, 1, 0));
    float v001 = dot(g001, f - vec3(0, 0, 1));
    float v101 = dot(g101, f - vec3(1, 0, 1));
    float v011 = dot(g011, f - vec3(0, 1, 1));
    float v111 = dot(g111, f - vec3(1, 1, 1));
    // value = v000 + kx u.x + ky u.y + kz u.z + kxy u.x u.y + kyz u.y u.z + kzx u.z u.x + kxyz u.x u.y u.z
    float kx = v100 - v000, ky = v010 - v000, kz = v001 - v000;
    float kxy = v000 - v100 - v010 + v110;
    float kyz = v000 - v010 - v001 + v011;
    float kzx = v000 - v100 - v001 + v101;
    float kxyz = -v000 + v100 + v010 - v110 + v001 - v101 - v011 + v111;
    float value = v000 + kx * u.x + ky * u.y + kz * u.z
                + kxy * u.x * u.y + kyz * u.y * u.z + kzx * u.z * u.x + kxyz * u.x * u.y * u.z;
    vec3 grad = g000 + (g100 - g000) * u.x + (g010 - g000) * u.y + (g001 - g000) * u.z
              + (g000 - g100 - g010 + g110) * u.x * u.y
              + (g000 - g010 - g001 + g011) * u.y * u.z
              + (g000 - g100 - g001 + g101) * u.z * u.x
              + (-g000 + g100 + g010 - g110 + g001 - g101 - g011 + g111) * u.x * u.y * u.z
              + du * vec3(kx + kxy * u.y + kzx * u.z + kxyz * u.y * u.z,
                          ky + kxy * u.x + kyz * u.z + kxyz * u.x * u.z,
                          kz + kyz * u.y + kzx * u.x + kxyz * u.x * u.y);
    return vec4(value, grad);
}
const int FBM_MAX_OCTAVES = 12;
// Fractional Brownian motion over 2D gradient noise. Each octave is rotated to hide lattice alignment. persistence 0.5 is the classic look (H = 1). Lower is smoother, higher is rougher.
float fbm(vec2 p, int octaves, float lacunarity, float persistence) {
    const mat2 octaveRotation = mat2(0.8, 0.6, -0.6, 0.8);
    float sum = 0.0, amp = 1.0, norm = 0.0;
    for (int i = 0; i < FBM_MAX_OCTAVES; i++) {
        if (i >= octaves) break;
        sum += amp * gradientNoise(p);
        norm += amp;
        amp *= persistence;
        p = lacunarity * (octaveRotation * p) + vec2(17.13, -3.71);
    }
    return 1.4 * sum / max(norm, 1e-8);
}
// 2D fBm with the usual defaults (lacunarity 2.01 so octave peaks never re-align, persistence 0.5).
float fbm(vec2 p, int octaves) { return fbm(p, octaves, 2.01, 0.5); }
// fBm over 3D gradient noise.
float fbm(vec3 p, int octaves, float lacunarity, float persistence) {
    const mat3 octaveRotation = mat3(0.00, 0.80, 0.60,
                                     -0.80, 0.36, -0.48,
                                     -0.60, -0.48, 0.64);
    float sum = 0.0, amp = 1.0, norm = 0.0;
    for (int i = 0; i < FBM_MAX_OCTAVES; i++) {
        if (i >= octaves) break;
        sum += amp * gradientNoise(p);
        norm += amp;
        amp *= persistence;
        p = lacunarity * (octaveRotation * p) + vec3(17.13, -3.71, 5.29);
    }
    return sum / max(norm, 1e-8);
}

// ---- shader-skills library: intersect ----
// Ray vs plane dot(p, n) + h = 0 (unit n). Returns t, which is negative when the plane is behind the ray or parallel to it.
float iPlane(vec3 ro, vec3 rd, vec3 n, float h) {
    float denom = dot(rd, n);
    if (abs(denom) < 1e-8) return -1.0;
    return -(dot(ro, n) + h) / denom;
}
// Ray vs axis-aligned box centered at the origin with half-extents b (slab method). Returns vec2(tNear, tFar), or vec2(-1) on a miss. Works when the ray starts inside (tNear < 0 < tFar).
vec2 iBox(vec3 ro, vec3 rd, vec3 b) {
    // Parallel rays on a face are inside that slab. Avoid 0 * infinity at its boundary.
    bvec3 parallel = equal(rd, vec3(0.0));
    if (any(greaterThan(mix(vec3(0.0), abs(ro), parallel), b))) return vec2(-1.0);
    vec3 inv = 1.0 / mix(rd, vec3(1.0), parallel);
    vec3 lo = (-b - ro) * inv, hi = (b - ro) * inv;
    vec3 t1 = mix(min(lo, hi), vec3(-1e30), parallel);
    vec3 t2 = mix(max(lo, hi), vec3(1e30), parallel);
    float tN = max(max(t1.x, t1.y), t1.z);
    float tF = min(min(t2.x, t2.y), t2.z);
    if (tN > tF || tF < 0.0) return vec2(-1.0);
    return vec2(tN, tF);
}

// ---- shader-skills library: camera ----
// Camera-to-world matrix looking from ro toward ta, with roll in radians. Columns are (right, up, forward).
mat3 cameraMatrix(vec3 ro, vec3 ta, float roll) {
    vec3 w = normalize(ta - ro);
    vec3 up = vec3(sin(roll), cos(roll), 0.0);
    vec3 u = normalize(cross(w, up));
    vec3 v = cross(u, w);
    return mat3(u, v, w);
}
// Focal length (the z of the view-space ray) for a vertical field of view in degrees.
float fovToFocal(float fovDegrees) { return 1.0 / tan(radians(fovDegrees) * 0.5); }
// Primary ray direction for screen point uv. focal is about 1.5-2.5 for natural framing (see fovToFocal).
vec3 cameraRay(mat3 cam, vec2 uv, float focal) {
    return normalize(cam * vec3(uv, focal));
}

// ---- shader-skills library: water ----
// Exact unpolarized dielectric Fresnel for a positive incident cosine and positive refractive indices. Returns 1 for total internal reflection. Caller chooses etaIncident/etaTransmitted for the ray's side.
float fresnelDielectric(float cosIncident, float etaIncident, float etaTransmitted) {
    float ci = clamp(abs(cosIncident),0.0,1.0);
    float ei = max(etaIncident,0.000001), et = max(etaTransmitted,0.000001);
    if (abs(ei-et)<0.0000001) return 0.0;
    float sinT2 = (ei*ei)/(et*et)*max(0.0,1.0-ci*ci);
    if (sinT2>=1.0) return 1.0;
    float ct = sqrt(max(0.0,1.0-sinT2));
    float rs = (ei*ci-et*ct)/max(ei*ci+et*ct,0.000001);
    float rp = (et*ci-ei*ct)/max(et*ci+ei*ct,0.000001);
    return clamp(0.5*(rs*rs+rp*rp),0.0,1.0);
}
// Displace a rooted blade along the horizontal current, with zero offset and slope at its base. heightFraction is zero at the root and one at the tip. Amplitude uses world units; phase uses radians.
float currentBend(float heightFraction, float amplitude, float phase) {
    float h = clamp(heightFraction, 0.0, 1.0);
    return amplitude * h * h * (0.72 * sin(phase - 2.4*h) + 0.28 * sin(1.7*phase + 3.1*h));
}

// ---- shader-skills library: color ----
// Exact sRGB encode (OETF): linear -> display [0,1]. Apply exactly once, after tonemapping. pow(c, 1/2.2) is visibly wrong near black (0.001 encodes to 0.013 here vs 0.043 with 2.2).
vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

// ---- shader-skills library: tonemap ----
// AgX: log encoding plus a sigmoid inside an inset/outset gamut. Mid-grey 0.18 maps to about 0.5 display. Minimal implementation after Troy Sobotka's AgX and Benjamin Wrensch's polynomial fit (both MIT).
vec3 tonemapAgX(vec3 c) {
    const mat3 inset = mat3(0.842479062253094, 0.0423282422610123, 0.0423756549057051,
                            0.0784335999999992, 0.878468636469772, 0.0784336,
                            0.0792237451477643, 0.0791661274605434, 0.879142973793104);
    const mat3 outset = mat3(1.19687900512017, -0.0528968517574562, -0.0529716355144438,
                             -0.0980208811401368, 1.15190312990417, -0.0980434501171241,
                             -0.0990297440797205, -0.0989611768448433, 1.15107367264116);
    const float minEv = -12.47393, maxEv = 4.026069;
    c = inset * max(c, 0.0);
    c = clamp((log2(max(c, 1e-10)) - minEv) / (maxEv - minEv), 0.0, 1.0);
    vec3 x2 = c * c, x4 = x2 * x2;
    c = 15.5 * x4 * x2 - 40.14 * x4 * c + 31.96 * x4 - 6.868 * x2 * c + 0.4298 * x2 + 0.1191 * c - 0.00232;
    c = outset * c;
    return pow(max(c, 0.0), vec3(2.2));
}

// ---- shader-skills library: post ----
// Subpixel offset in [-0.5, 0.5)^2 for sample i of a supersampling loop (R2 low-discrepancy sequence). Better coverage than a regular grid for any sample count.
vec2 aaOffset(int i) {
    return fract(0.5 + float(i) * vec2(0.7548776662, 0.5698402910)) - 0.5;
}
// Triangular-PDF dither of +-1 LSB for 8-bit output. Add AFTER linearToSrgb, right before writing fragColor.
vec3 ditherTPDF(vec2 fragCoord, int frame) {
    vec2 r = hash22(vec2(floor(fragCoord) + 7919.0 * float(frame % 1024)));
    return vec3((r.x + r.y - 1.0) / 255.0);
}

// ---- shader ----
const float WIND_STRENGTH = 0.85;
const float RIPPLE_AMP = 0.22;
const float HISTORY_BLEND = 0.1;

struct TemporalCam {
    vec3 ro;
    mat3 mat;
    float focal;
    vec3 prevRo;
    mat3 prevMat;
    float prevFocal;
    float cut;
    float animTime;
    float prevAnimTime;
    int frameSeed;
};

// Shared deterministic per-frame subpixel TAA jitter so buffer-a and buffer-b trace identical primary rays.
vec2 temporalFrameJitter(int frameIdx) {
    return aaOffset(max(frameIdx, 0) % 8) * 0.25;
}

// ---- Slate bank heightfield (world y) ----
float slateHeight(vec2 xz) {
    // Bank rises on left and behind the water channel with angular cleaved slate strata.
    float shoreCurve = -0.78 + 0.28 * sin(xz.y * 0.58 - 0.35) + 0.10 * cos(xz.y * 1.35);
    float channel = smoothstep(shoreCurve - 0.55, shoreCurve + 0.75, xz.x);
    float farShore = 1.0 - smoothstep(-2.4, -0.55, xz.y - 0.20 * cos(xz.x * 0.85));
    float leftRise = 1.0 - smoothstep(-1.7, -0.30, xz.x);
    float baseSlope = mix(0.68, -0.24, channel) + 0.94 * farShore + 0.56 * leftRise;

    // Cleaved slate strata: tilted planar slabs with beveled terrace steps (smoothly differentiable)
    vec2 slabUv = mat2(0.92, -0.39, 0.39, 0.92) * xz;
    float tilt = 0.08 * slabUv.x + 0.45 * fbm(slabUv * 0.85 + vec2(2.3, -1.4), 3);
    float tier = tilt * 4.2;
    float tierIdx = floor(tier);
    float tierFrac = tier - tierIdx;
    // Smooth-beveled terrace step (avoids infinite slope while keeping crisp slate slab edges)
    float bevel = smoothstep(0.06, 0.32, tierFrac);
    float cleaved = (tierIdx + bevel) / 4.2;
    float grain = fbm(slabUv * vec2(2.6, 8.5) + vec2(0.0, tierIdx * 1.7), 3) - 0.5;
    float h = baseSlope + 0.22 * cleaved + 0.025 * grain - 0.14;
    // Foreground left shoulder rises smoothly into the bank without leaving a rear trough
    h += 0.14 * smoothstep(1.2, 2.7, xz.y) * leftRise;
    return h;
}

vec3 slateNormal(vec2 xz, float dist) {
    float e = max(0.008, 0.0022 * dist);
    float hx = slateHeight(xz + vec2(e, 0.0)) - slateHeight(xz - vec2(e, 0.0));
    float hz = slateHeight(xz + vec2(0.0, e)) - slateHeight(xz - vec2(0.0, e));
    return normalize(vec3(-hx, 2.0 * e, -hz));
}

// ---- Water ripples ----
vec3 waterNormal(vec2 xz, float animT, out float curvature) {
    float a = RIPPLE_AMP * 0.011;
    float p1 = dot(xz, vec2(3.1, 2.2)) - animT;
    float p2 = dot(xz, vec2(-2.3, 4.1)) + animT;
    float p3 = dot(xz, vec2(5.2, -2.8)) - animT * 2.0;
    float dx = a * (3.1 * cos(p1) - 2.3 * cos(p2) * 0.65 + 5.2 * cos(p3) * 0.30);
    float dz = a * (2.2 * cos(p1) + 4.1 * cos(p2) * 0.65 - 2.8 * cos(p3) * 0.30);
    // Short wind waves ride on the original three swells.
    float breeze = 0.68 + 0.32*sin(3.5*xz.y+1.8*xz.x-animT);
    vec2 cap = vec2(0.0);
    for(int i=0;i<7;i++) {
        vec2 h = hash22(vec2(8.0,float(i)));
        vec2 dir = normalize(vec2(1.65*h.x-0.82,1.0));
        float k = 21.0 + 13.0*float(i);
        cap += dir*cos(k*dot(dir,xz)-floor(sqrt(0.64*k)+0.5)*animT+6.28*h.y);
    }
    dx += a*5.6*breeze*cap.x;
    dz += a*5.6*breeze*cap.y;
    curvature = RIPPLE_AMP * 0.032;
    return normalize(vec3(-dx, 1.0, -dz));
}

// ---- Wind-animated reeds (8 clustered stalks with natural arch and tapered plumes) ----
void reedSpecs(int id, out vec3 root, out float height, out float baseRad, out float phase) {
    vec3 h = hash32(vec2(float(id) + 17.0, 41.0));
    // Two organic clumps crossing the reflected sky patch
    float cluster = (id < 4) ? mix(-0.46, -0.08, float(id) / 3.0)
                             : mix(0.06, 0.54, float(id - 4) / 3.0);
    float x = cluster + (h.x - 0.5) * 0.07;
    float z = mix(0.48, 1.38, h.y);
    root = vec3(x, -0.06, z);
    height = mix(0.86, 1.38, h.z);
    baseRad = mix(0.0095, 0.0135, h.x);
    phase = 6.28318 * h.y;
}

vec3 reedCurve(int id, float s, float animT) {
    vec3 root;
    float height, baseRad, phase;
    reedSpecs(id, root, height, baseRad, phase);
    float gust = 0.58 + 0.42 * sin(animT + root.x * 1.5);
    float bendX = currentBend(s, 0.21 * WIND_STRENGTH * gust, phase + 1.9*sin(animT + 0.65*root.x));
    float bendZ = currentBend(s, 0.07 * WIND_STRENGTH * gust, phase + 1.2*sin(animT+1.0) + 1.1);
    // Graceful natural arch across the reflected sky patch
    float archSign = (id == 1 || id == 5) ? -1.0 : 1.0;
    float leanX = (0.12 * archSign * (0.4 + 0.6 * sin(phase)) + 0.03) * s * s;
    float leanZ = -0.06 * cos(phase) * s * s;
    float arcY = height * s - 0.16 * (bendX * bendX + bendZ * bendZ + leanX * leanX * 0.5);
    return root + vec3(bendX + leanX, arcY, bendZ + leanZ);
}

// Match the four physical stem segments in both attachment and reprojection.
vec3 reedDeformedPoint(int id,float s,float animT) {
    float k=min(floor(s*4.0),3.0);
    return mix(reedCurve(id,k*0.25,animT),reedCurve(id,(k+1.0)*0.25,animT),4.0*s-k);
}

// Exact ray-capsule intersection returning (hitT, segParam s in [0,1]). Returns (-1, 0) on miss.
vec2 intersectCapsule(vec3 ro, vec3 rd, vec3 pa, vec3 pb, float r) {
    vec3 ba = pb - pa;
    vec3 oa = ro - pa;
    float baba = dot(ba, ba);
    float bard = dot(ba, rd);
    float baoa = dot(ba, oa);
    float rdoa = dot(rd, oa);
    float oaoa = dot(oa, oa);
    float a = baba - bard * bard;
    float b = baba * rdoa - baoa * bard;
    float c = baba * oaoa - baoa * baoa - r * r * baba;
    float h = b * b - a * c;
    if (h >= 0.0) {
        float t = (-b - sqrt(h)) / max(a, 1e-8);
        float y = baoa + t * bard;
        if (y > 0.0 && y < baba && t > 0.0) {
            return vec2(t, y / baba);
        }
        vec3 oc = (y <= 0.0) ? oa : ro - pb;
        b = dot(rd, oc);
        c = dot(oc, oc) - r * r;
        h = b * b - c;
        if (h > 0.0) {
            float tc = -b - sqrt(h);
            if (tc > 0.0) return vec2(tc, (y <= 0.0) ? 0.0 : 1.0);
        }
    }
    return vec2(-1.0, 0.0);
}

struct HitInfo {
    float t;
    float feature;
    vec3 pos;
    vec3 normal;
    int reedId;
    float reedS;
    float blade;
    vec3 reedLocalOffset;
};

HitInfo traceReeds(vec3 ro, vec3 rd, float animT, float maxT) {
    HitInfo best;
    best.blade = -1.0;
    best.t = maxT;
    best.feature = FEAT_SKY;
    best.reedId = -1;
    best.reedS = 0.0;
    best.reedLocalOffset = vec3(0.0);

    // Quick slab reject around reed clump
    vec2 boxHit = iBox(ro - vec3(0.0, 0.65, 0.95), rd, vec3(1.65, 1.25, 1.25));
    if (boxHit.y < 0.0 || boxHit.x > maxT) return best;

    for (int id = 0; id < 8; id++) {
        vec3 root;
        float height, baseRad, phase;
        reedSpecs(id, root, height, baseRad, phase);
        // Parabolic ribbon in a vertical plane through a moving leaf collar.
        // The whole ribbon translates with the collar, including in Buffer B.
        for(int j=0;j<4;j++){
            vec3 h=hash32(vec2(float(id),float(j)+6.2));
            float collar=0.11+0.13*float(j)+0.08*h.x;
            vec3 origin=reedDeformedPoint(id,collar,animT);
            float side=mod(float(id+j),2.0)*2.0-1.0;
            vec3 dir=normalize(vec3(side,0.0,1.8*h.z-0.9));
            vec3 plane=vec3(dir.z,0.0,-dir.x);
            float den=dot(plane,rd);
            if(abs(den)<0.0001) continue;
            float t=dot(plane,origin-ro)/den;
            if(t<0.001 || t>=best.t) continue;
            vec3 q=ro+rd*t-origin;
            float span=0.14+0.34*h.y;
            float u=dot(q,dir)/span;
            if(u<0.0 || u>=1.0) continue;
            float rise=0.32+0.43*h.z;
            float drop=rise*(0.2+0.98*h.x);
            float slope=(rise-2.0*drop*u)/span;
            float w=(0.006+0.009*h.z)*(1.0-u)*(0.32+1.9*sqrt(u))*sqrt(1.0+slope*slope);
            float v=(q.y-u*(rise-drop*u))/max(w,1e-6);
            if(abs(v)>1.0) continue;
            best.t=t;
            best.pos=ro+rd*t;
            best.feature=FEAT_REED;
            best.reedId=id;
            best.reedS=collar;
            best.reedLocalOffset=q;
            best.blade=v+1.0;
            vec3 across=normalize(vec3(0.0,1.0,0.0)-slope*dir);
            best.normal=normalize(-sign(den)*plane+across*(0.58*v+0.27*sin(5.0*u+phase)));
        }
        // A loose panicle. Cull the entire spray before trying individual spikelets.
        if(id==2 || id==5){
            vec3 stem2=reedCurve(id,0.5,animT);
            vec3 stem3=reedCurve(id,0.75,animT);
            vec3 stem4=reedCurve(id,1.0,animT);
            vec3 top=mix(stem3,stem4,0.28);
            vec3 rel=top-ro;
            if(length(rel-rd*dot(rel,rd))<0.42){
                for(int j=0;j<86;j++){
                    vec3 h=hash32(vec2(float(j)+32.0,float(id)));
                    float u=(float(j)+h.x)/86.0;
                    float anchor=0.66+0.337*u;
                    vec3 start=anchor<0.75 ? mix(stem2,stem3,4.0*anchor-2.0)
                                           : mix(stem3,stem4,4.0*anchor-3.0);
                    vec3 axis=normalize(mix(stem3-stem2,stem4-stem3,smoothstep(0.65,0.85,anchor)));
                    float angle=6.28318*h.y;
                    vec3 delta=vec3(cos(angle),0.0,sin(angle))*(0.019+0.066*h.z)*(1.0-u*u);
                    vec3 end=start+delta+axis*(0.046+0.099*h.x)*(1.0-0.50*u);
                    vec2 tuft=intersectCapsule(ro,rd,start,end,0.0014+0.0035*h.z);
                    if(tuft.x>0.0 && tuft.x<best.t){
                        best.t=tuft.x;
                        best.feature=FEAT_REED;
                        best.pos=ro+rd*best.t;
                        best.reedId=id;
                        best.reedS=anchor;
                        best.reedLocalOffset=best.pos-start;
                        best.normal=normalize(best.pos-mix(start,end,tuft.y));
                        best.blade=-2.0-h.x;
                    }
                }
            }
        }
        vec3 p0 = reedCurve(id, 0.0, animT);
        for (int k = 0; k < 4; k++) {
            float s0 = float(k) * 0.25;
            float s1 = float(k + 1) * 0.25;
            vec3 p1 = reedCurve(id, s1, animT);
            float sMid = 0.5 * (s0 + s1);
            float rad = mix(baseRad, baseRad * 0.24, sMid);
            // Smooth feathered reed plume on upper stalks of #2 and #5
            if ((id == 2 || id == 5) && sMid > 0.58) {
                float uPlume = clamp((sMid - 0.58) / 0.36, 0.0, 1.0);
                float env = pow(max(0.0,sin(uPlume * PI)), 0.72);
                rad = mix(rad, baseRad * 1.42, env) * (1.0-0.64*smoothstep(0.61,0.91,sMid));
            }
            vec2 hit = intersectCapsule(ro, rd, p0, p1, rad);
            if (hit.x > 0.0 && hit.x < best.t) {
                best.blade = -1.0;
                best.t = hit.x;
                best.feature = FEAT_REED;
                best.pos = ro + rd * hit.x;
                float sTot = mix(s0, s1, hit.y);
                vec3 axis = p1 - p0;
                float u = clamp(dot(best.pos - p0, axis) / max(dot(axis, axis), 1e-8), 0.0, 1.0);
                vec3 center = mix(p0, p1, u);
                best.normal = normalize(best.pos - center);
                best.reedId = id;
                best.reedS = sTot;
                best.reedLocalOffset = best.pos - center;
            }
            p0 = p1;
        }
    }
    return best;
}

float traceSlate(vec3 ro, vec3 rd, float maxT) {
    float t = 0.02;
    float tPrev = t;
    for (int i = 0; i < 220; i++) {
        vec3 p = ro + rd * t;
        float h = p.y - slateHeight(p.xz);
        if (h < 0.0012 * t) {
            float lo = tPrev, hi = t;
            for (int j = 0; j < 6; j++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = ro + rd * mid;
                if (pm.y - slateHeight(pm.xz) < 0.0) hi = mid;
                else lo = mid;
            }
            return 0.5 * (lo + hi);
        }
        tPrev = t;
        t += max(0.0005 * t, h * 0.45);
        if (t > maxT) break;
    }
    return -1.0;
}

HitInfo traceScene(vec3 ro, vec3 rd, float animT, bool includeWater) {
    HitInfo hit;
    hit.blade = -1.0;
    hit.t = 120.0;
    hit.feature = FEAT_SKY;
    hit.pos = ro + rd * 120.0;
    hit.normal = -rd;
    hit.reedId = -1;
    hit.reedS = 0.0;
    hit.reedLocalOffset = vec3(0.0);

    float tSlate = traceSlate(ro, rd, 80.0);
    if (tSlate > 0.0 && tSlate < hit.t) {
        hit.t = tSlate;
        hit.feature = FEAT_SLATE;
        hit.pos = ro + rd * tSlate;
        hit.normal = slateNormal(hit.pos.xz, tSlate);
    }

    if (includeWater) {
        float tWater = iPlane(ro, rd, vec3(0.0, 1.0, 0.0), 0.0);
        if (tWater > 0.0 && tWater < hit.t) {
            vec3 wp = ro + rd * tWater;
            if (slateHeight(wp.xz) < 0.0) {
                hit.t = tWater;
                hit.feature = FEAT_WATER;
                hit.pos = wp;
                float curv;
                hit.normal = waterNormal(wp.xz, animT, curv);
            }
        }
    }

    HitInfo reed = traceReeds(ro, rd, animT, hit.t);
    if (reed.feature == FEAT_REED && reed.t < hit.t) {
        hit = reed;
    }
    return hit;
}

// Low sun and layered atmospheric radiance in scene-linear units.
const vec3 SUN = vec3(0.24,0.174,-0.955);
vec3 airLight(vec3 rd){
    float a=length(rd-normalize(SUN));
    return vec3(0.31,0.46,0.62)+vec3(3.9,1.68,0.48)*exp(-6.0*a);
}
vec3 skyRadiance(vec3 rd){
    float a=length(rd-normalize(SUN));
    vec2 uv=rd.xz/max(0.15,rd.y+0.15);
    float cloud=fbm(uv*vec2(1.4,5.8),6);
    vec3 air=airLight(rd);
    vec3 sky=mix(vec3(2.65,1.64,0.89),vec3(0.12,0.32,0.64),smoothstep(0.0,0.43,rd.y+0.12*cloud));
    sky+=vec3(9.0,4.9,1.35)*exp(-14.0*a);
    sky+=vec3(65.0,48.0,21.0)*(1.0-smoothstep(0.026,0.029,a));
    sky*=1.0+0.44*cloud;
    // Several ridges at infinity, with a ragged, tree-sized lower skyline.
    for(int i=0;i<3;i++){
        float f=float(i);
        vec2 q=rd.xz/max(length(rd.xz),0.01)*(3.0+f)+f*17.0;
        float crest=0.167-0.052*f+0.118*fbm(q,6)-0.086*exp(-4.5*a);
        crest+=0.011*gradientNoise(q*62.0);
        vec3 ridge=air*(1.14-0.41*f+0.38*smoothstep(0.0,0.095,crest-rd.y));
        sky=mix(ridge,sky,smoothstep(crest-0.003,crest+0.003,rd.y));
    }
    return sky;
}

vec3 shadeSolid(HitInfo hit,vec3 V,float animT){
    vec3 p=hit.pos;
    vec3 L=normalize(SUN);
    vec3 n=hit.normal;
    float forward=max(0.0,dot(-V,L));
    float halo=pow(forward,18.0);
    vec3 sunCol=vec3(4.7,2.68,0.95);
    if(hit.feature==FEAT_REED){
        float edge=clamp(1.0-dot(n,V),0.0,1.0);
        float id=float(hit.reedId);
        float s=hit.reedS;
        float gold=smoothstep(0.26,0.99,s+0.21*sin(5.0*id));
        vec3 leaf=mix(vec3(0.034,0.093,0.023),vec3(0.38,0.18,0.034),gold);
        float trans=0.14;
        if(hit.blade>=0.0){
            float v=abs(hit.blade-1.0);
            leaf*=0.83+0.17*cos(16.0*v)+0.54*exp(-24.0*v);
            trans=0.23+0.31*v*v;
            edge=v;
        }
        if(hit.blade< -1.5){
            leaf=vec3(0.53,0.27,0.093)*(-1.42-hit.blade);
            trans=0.53;
        }
        float key=0.48*max(0.0,dot(n,L))+halo*(trans+0.76*edge*edge);
        vec3 col=leaf*(vec3(0.19,0.25,0.35)+sunCol*key);
        return col*(0.21+0.79*smoothstep(-0.09,0.54,p.y));
    }
    vec2 q=vec2(p.z+0.64*p.x,p.y+0.15*p.z-0.18*p.x);
    float rock=fbm(q*vec2(3.0,6.0),5);
    q.y+=0.035*rock;
    float layer=fbm(q*vec2(6.0,64.0),4);
    float grain=fbm(q*100.0,3);
    float seam=smoothstep(0.18,0.42,abs(layer));
    float wet=1.0-smoothstep(0.015,0.27,p.y+0.12*rock);
    n=normalize(n+vec3(grain,layer,rock)*0.52);
    vec3 base=mix(vec3(0.014,0.023,0.032),vec3(0.13,0.16,0.19),clamp(0.46+rock+layer,0.0,1.0));
    float lichen=smoothstep(0.15,0.36,rock+0.34*grain-0.12*layer)*smoothstep(0.17,0.52,p.y);
    base=mix(base,vec3(0.21,0.18,0.049),lichen);
    base*=(1.0-0.79*seam)*(1.0-0.67*wet)*max(0.1,1.0+grain);
    float diffuse=max(0.0,dot(n,L));
    float f=0.03+0.44*pow(clamp(1.0-dot(n,V),0.0,1.0),5.0);
    vec3 R=reflect(-V,n);
    float vis=1.0;
    for(int j=0;j<7;j++){
        float d=0.026*exp2(float(j));
        vec3 test=p+d*L;
        vis=min(vis,smoothstep(-0.08,0.06,(test.y-slateHeight(test.xz)+0.003)/d));
    }
    vec3 col=base*(vec3(0.21,0.35,0.53)*(0.58+0.42*n.y)+0.48*sunCol*diffuse*vis);
    col+=airLight(R)*f*(0.07+wet)*smoothstep(0.0,0.55,R.y);
    col+=0.48*sunCol*vis*f*pow(max(0.0,dot(R,L)),mix(26.0,115.0,wet));
    col*=smoothstep(-0.05,0.15,p.y);
    float fog=0.105*smoothstep(2.15,5.5,hit.t)+0.895*smoothstep(5.5,18.0,hit.t);
    return mix(col,airLight(-V),fog);
}

vec4 evalSceneBeauty(vec2 fragCoord, TemporalCam tc, bool useJitter, out HitInfo primaryHit, out HitInfo reflHit, out float waterCurv) {
    vec2 jitter = useJitter ? temporalFrameJitter(iFrame) : vec2(0.0);
    vec2 uv = (2.0 * (fragCoord + jitter) - iResolution.xy) / iResolution.y;
    vec3 rd = cameraRay(tc.mat, uv, tc.focal);
    primaryHit = traceScene(tc.ro, rd, tc.animTime, true);
    waterCurv = 0.0;
    reflHit.t = -1.0;
    reflHit.feature = FEAT_SKY;
    reflHit.reedId = -1;
    reflHit.reedS = 0.0;
    reflHit.reedLocalOffset = vec3(0.0);

    vec3 col;
    if (primaryHit.feature == FEAT_SKY) {
        col = skyRadiance(rd);
    } else if (primaryHit.feature == FEAT_WATER) {
        vec3 n = waterNormal(primaryHit.pos.xz, tc.animTime, waterCurv);
        primaryHit.normal = n;
        vec3 R = reflect(rd, n);
        R.y = max(R.y, 0.015);
        R = normalize(R);
        reflHit = traceScene(primaryHit.pos + vec3(0.0, 0.004, 0.0), R, tc.animTime, false);
        vec3 reflCol = (reflHit.feature == FEAT_SKY) ? skyRadiance(R) : shadeSolid(reflHit, -R, tc.animTime);
        // Atmospheric path includes the eye-to-water segment.
        if(reflHit.feature==FEAT_SLATE)
            reflCol=mix(reflCol,airLight(R),0.16*smoothstep(2.0,5.0,primaryHit.t));
        float fres = fresnelDielectric(max(dot(n, -rd), 0.02), 1.0, 1.333);
        vec3 bedCol = vec3(0.012,0.067,0.065);
        // Broaden the disk by unresolved capillary slopes only where the
        // reflected ray clears the bank. Keep calm water optically smooth.
        float depthBelow=-slateHeight(primaryHit.pos.xz);
        if(reflHit.feature==FEAT_SKY){
            float spread=min(0.075,0.29*RIPPLE_AMP);
            vec3 delta=R-normalize(SUN);
            float lobe=dot(delta.xz,delta.xz)*3.1+delta.y*delta.y;
            reflCol+=vec3(27.0,12.5,2.4)*exp(-lobe/max(0.00001,2.0*spread*spread))
                     *smoothstep(0.0,0.12,RIPPLE_AMP);
        }
        vec3 transmittance=exp(-vec3(9.6,5.1,4.2)*depthBelow);
        float gravel=fbm(primaryHit.pos.xz*56.0,3);
        bedCol=mix(bedCol*0.57,vec3(0.085,0.068,0.046)*(0.65+gravel),transmittance);
        col=mix(bedCol,reflCol,fres)*smoothstep(-0.04,0.095,depthBelow);
    } else {
        col = shadeSolid(primaryHit, -rd, tc.animTime);
    }
    float depth = (primaryHit.feature == FEAT_SKY) ? -1.0 : dot(primaryHit.pos - tc.ro, tc.mat[2]);
    return vec4(col, depth);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float a = iTime * (2.0 * PI / 3.0);
    TemporalCam tc;
    tc.animTime = a - 0.95;
    tc.ro = vec3(0.42 + 0.32*cos(a), 0.72, 3.4);
    tc.mat = cameraMatrix(tc.ro, vec3(0.0, 0.24, -0.4), 0.0);
    tc.focal = fovToFocal(44.0);
    vec3 rgb = vec3(0.0);
    for(int i=0;i<3;i++){
        HitInfo h,r;
        float k;
        rgb += tonemapAgX(evalSceneBeauty(fragCoord+aaOffset(i),tc,false,h,r,k).rgb);
    }
    fragColor=vec4(linearToSrgb(rgb/3.0)+ditherTPDF(fragCoord,0),1.0);
}
