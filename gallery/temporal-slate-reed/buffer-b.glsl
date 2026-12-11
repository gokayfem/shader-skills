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
uint pcgHash(uint v) {
    uint state = v * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}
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
float uintToUnit(uint h) { return float(h >> 8u) * (1.0 / 16777216.0); }
vec2 uintToUnit(uvec2 h) { return vec2(h >> 8u) * (1.0 / 16777216.0); }
vec3 uintToUnit(uvec3 h) { return vec3(h >> 8u) * (1.0 / 16777216.0); }
vec4 uintToUnit(uvec4 h) { return vec4(h >> 8u) * (1.0 / 16777216.0); }
float hash12(vec2 p) {
    uvec2 q = uvec2(ivec2(floor(p)));
    return uintToUnit(pcgHash(q.x + pcgHash(q.y)));
}
vec3 hash33(vec3 p) { return uintToUnit(pcg3d(uvec3(ivec3(floor(p))))); }
vec3 hash32(vec2 p) {
    ivec2 q = ivec2(floor(p));
    return uintToUnit(pcg3d(uvec3(q.x, q.y, 0x9E37u)));
}

// ---- shader-skills library: noise ----
vec2 quinticFade(vec2 f) { return f * f * f * (f * (f * 6.0 - 15.0) + 10.0); }
vec3 quinticFade(vec3 f) { return f * f * f * (f * (f * 6.0 - 15.0) + 10.0); }
vec2 quinticFadeDeriv(vec2 f) { return 30.0 * f * f * (f * (f - 2.0) + 1.0); }
vec3 quinticFadeDeriv(vec3 f) { return 30.0 * f * f * (f * (f - 2.0) + 1.0); }
vec2 latticeGradient(vec2 cell) {
    float a = TAU * hash12(cell);
    return vec2(cos(a), sin(a));
}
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
float gradientNoise(vec2 p) { return gradientNoiseD(p).x; }
float latticeGradDot(vec3 cell, vec3 corner, vec3 f) {
    vec3 g = hash33(cell + corner) * 2.0 - 1.0;
    return dot(g, f - corner);
}
float gradientNoise(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = quinticFade(f);
    return mix(mix(mix(latticeGradDot(i, vec3(0, 0, 0), f), latticeGradDot(i, vec3(1, 0, 0), f), u.x),
                   mix(latticeGradDot(i, vec3(0, 1, 0), f), latticeGradDot(i, vec3(1, 1, 0), f), u.x), u.y),
               mix(mix(latticeGradDot(i, vec3(0, 0, 1), f), latticeGradDot(i, vec3(1, 0, 1), f), u.x),
                   mix(latticeGradDot(i, vec3(0, 1, 1), f), latticeGradDot(i, vec3(1, 1, 1), f), u.x), u.y), u.z);
}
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
float fbm(vec2 p, int octaves) { return fbm(p, octaves, 2.01, 0.5); }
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
float iPlane(vec3 ro, vec3 rd, vec3 n, float h) {
    float denom = dot(rd, n);
    if (abs(denom) < 1e-8) return -1.0;
    return -(dot(ro, n) + h) / denom;
}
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
mat3 cameraMatrix(vec3 ro, vec3 ta, float roll) {
    vec3 w = normalize(ta - ro);
    vec3 up = vec3(sin(roll), cos(roll), 0.0);
    vec3 u = normalize(cross(w, up));
    vec3 v = cross(u, w);
    return mat3(u, v, w);
}
float fovToFocal(float fovDegrees) { return 1.0 / tan(radians(fovDegrees) * 0.5); }
vec3 cameraRay(mat3 cam, vec2 uv, float focal) {
    return normalize(cam * vec3(uv, focal));
}

// ---- shader-skills library: water ----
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
float currentBend(float heightFraction, float amplitude, float phase) {
    float h = clamp(heightFraction, 0.0, 1.0);
    return amplitude * h * h * (0.72 * sin(phase - 2.4*h) + 0.28 * sin(1.7*phase + 3.1*h));
}

// ---- shader-skills library: post ----
vec2 aaOffset(int i) {
    return fract(0.5 + float(i) * vec2(0.7548776662, 0.5698402910)) - 0.5;
}

// ---- shader-skills library: temporal ----
vec3 temporalProjectUV(vec3 worldPos, vec3 ro, mat3 cam, float focal, float aspect) {
    vec3 q = worldPos - ro;
    float z = dot(q, cam[2]);
    if (z <= 1e-5) return vec3(-1.0, -1.0, z);
    vec2 screenUv = focal * vec2(dot(q, cam[0]), dot(q, cam[1])) / z;
    vec2 texUv = 0.5 + 0.5 * vec2(screenUv.x / max(aspect, 1e-5), screenUv.y);
    return vec3(texUv, z);
}
vec3 temporalProjectDirection(vec3 rd, mat3 cam, float focal, float aspect) {
    float z = dot(rd, cam[2]);
    if (z <= 1e-5) return vec3(-1.0, -1.0, z);
    vec2 screenUv = focal * vec2(dot(rd, cam[0]), dot(rd, cam[1])) / z;
    vec2 texUv = 0.5 + 0.5 * vec2(screenUv.x / max(aspect, 1e-5), screenUv.y);
    return vec3(texUv, z);
}
vec3 temporalVirtualReflectionHit(vec3 ro, vec3 hitPos, float reflRayLen) {
    vec3 delta = hitPos - ro;
    float len = length(delta);
    vec3 dir = (len > 1e-6) ? (delta / len) : vec3(0.0, 0.0, 1.0);
    return hitPos + dir * max(reflRayLen, 0.0);
}
bool temporalReflectionValid(float curvature, float reflRayLen, float maxCurvature) {
    return curvature <= maxCurvature && reflRayLen > 0.01;
}
bool temporalInBounds(vec2 texUv) {
    return texUv.x >= 0.0 && texUv.x <= 1.0 && texUv.y >= 0.0 && texUv.y <= 1.0;
}
bool temporalDepthValid(float expectedDepth, float prevDepth, float relTol, float absTol) {
    bool curSky = expectedDepth < 0.0;
    bool prevSky = prevDepth < 0.0;
    if (curSky != prevSky) return false;
    if (curSky && prevSky) return true;
    return abs(prevDepth - expectedDepth) <= relTol * expectedDepth + absTol;
}

// ---- shader ----
const float WIND_STRENGTH = 0.85;
const float RIPPLE_AMP = 0.22;
const float HISTORY_BLEND = 0.1;

#ifdef VIEWER_HOST
uniform vec3 uCamPos;
uniform vec3 uCamTarget;
uniform mat3 uCamMat;
uniform float uCamFocal;
uniform vec3 uPrevCamPos;
uniform vec3 uPrevCamTarget;
uniform mat3 uPrevCamMat;
uniform float uPrevCamFocal;
uniform float uCut;
uniform float uWindActive;
uniform float uAnimTime;
uniform float uPrevAnimTime;
uniform float uTimeDelta;
uniform int uFrameSeed;
uniform int uPathId;
#endif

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

TemporalCam getTemporalCam() {
    TemporalCam tc;
#ifdef VIEWER_HOST
    tc.ro = uCamPos;
    tc.mat = uCamMat;
    tc.focal = uCamFocal;
    tc.prevRo = uPrevCamPos;
    tc.prevMat = uPrevCamMat;
    tc.prevFocal = uPrevCamFocal;
    tc.cut = uCut;
    tc.animTime = uAnimTime;
    tc.prevAnimTime = uPrevAnimTime;
    tc.frameSeed = uFrameSeed;
#else
    float dt = 1.0 / 60.0;
    float t0 = iTime;
    float tp = max(iTime - dt, 0.0);
    vec3 ta = vec3(0.0, 0.24, -0.4);
    tc.ro = vec3(0.75 * sin(t0 * 0.9), 0.72, 3.4);
    tc.prevRo = vec3(0.75 * sin(tp * 0.9), 0.72, 3.4);
    tc.mat = cameraMatrix(tc.ro, ta, 0.0);
    tc.prevMat = cameraMatrix(tc.prevRo, ta, 0.0);
    tc.focal = fovToFocal(44.0);
    tc.prevFocal = tc.focal;
    tc.cut = (iFrame == 0) ? 1.0 : 0.0;
    tc.animTime = t0;
    tc.prevAnimTime = tp;
    tc.frameSeed = iFrame;
#endif
    return tc;
}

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
    float p1 = dot(xz, vec2(3.1, 2.2)) - animT * 1.6;
    float p2 = dot(xz, vec2(-2.3, 4.1)) + animT * 1.3;
    float p3 = dot(xz, vec2(5.2, -2.8)) - animT * 1.9;
    float dx = a * (3.1 * cos(p1) - 2.3 * cos(p2) * 0.65 + 5.2 * cos(p3) * 0.30);
    float dz = a * (2.2 * cos(p1) + 4.1 * cos(p2) * 0.65 - 2.8 * cos(p3) * 0.30);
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

vec3 reedDeformedPoint(int id, float s, float animT) {
    vec3 root;
    float height, baseRad, phase;
    reedSpecs(id, root, height, baseRad, phase);
    float gust = 0.58 + 0.42 * sin(animT * 0.95 + root.x * 1.5);
    float bendX = currentBend(s, 0.21 * WIND_STRENGTH * gust, animT * 2.0 + phase);
    float bendZ = currentBend(s, 0.07 * WIND_STRENGTH * gust, animT * 1.55 + phase + 1.1);
    // Graceful natural arch across the reflected sky patch
    float archSign = (id == 1 || id == 5) ? -1.0 : 1.0;
    float leanX = (0.12 * archSign * (0.4 + 0.6 * sin(phase)) + 0.03) * s * s;
    float leanZ = -0.06 * cos(phase) * s * s;
    float arcY = height * s - 0.16 * (bendX * bendX + bendZ * bendZ + leanX * leanX * 0.5);
    return root + vec3(bendX + leanX, arcY, bendZ + leanZ);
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
    vec3 reedLocalOffset;
};

HitInfo traceReeds(vec3 ro, vec3 rd, float animT, float maxT) {
    HitInfo best;
    best.t = maxT;
    best.feature = FEAT_SKY;
    best.reedId = -1;
    best.reedS = 0.0;
    best.reedLocalOffset = vec3(0.0);

    // Quick slab reject around reed clump
    vec2 boxHit = iBox(ro - vec3(0.0, 0.65, 0.95), rd, vec3(1.15, 0.95, 0.95));
    if (boxHit.y < 0.0 || boxHit.x > maxT) return best;

    for (int id = 0; id < 8; id++) {
        vec3 root;
        float height, baseRad, phase;
        reedSpecs(id, root, height, baseRad, phase);
        vec3 p0 = reedDeformedPoint(id, 0.0, animT);
        for (int k = 0; k < 4; k++) {
            float s0 = float(k) * 0.25;
            float s1 = float(k + 1) * 0.25;
            vec3 p1 = reedDeformedPoint(id, s1, animT);
            float sMid = 0.5 * (s0 + s1);
            float rad = mix(baseRad, baseRad * 0.24, sMid);
            // Smooth feathered reed plume on upper stalks of #2 and #5
            if ((id == 2 || id == 5) && sMid > 0.58) {
                float uPlume = clamp((sMid - 0.58) / 0.36, 0.0, 1.0);
                float env = pow(sin(uPlume * PI), 0.72);
                rad = mix(rad, baseRad * 1.42, env);
            }
            vec2 hit = intersectCapsule(ro, rd, p0, p1, rad);
            if (hit.x > 0.0 && hit.x < best.t) {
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

// ---- Lighting & Sky (linear HDR) ----
vec3 skyRadiance(vec3 rd) {
    vec3 sunDir = normalize(vec3(0.14, 0.23, -0.96));
    float up = clamp(rd.y, 0.0, 1.0);
    vec3 zenith = vec3(0.055, 0.11, 0.23);
    vec3 horizon = vec3(0.24, 0.32, 0.44);
    vec3 sky = mix(horizon, zenith, pow(up, 0.58));
    // Bright clearing sky patch reflected directly in the water channel
    float patchDot = max(dot(rd, sunDir), 0.0);
    float cloudNoise = 0.60 + 0.40 * fbm(rd.xz / max(rd.y + 0.28, 0.15) * 1.4, 3);
    vec3 brightPatch = vec3(1.85, 1.42, 0.96) * pow(patchDot, 7.5) * cloudNoise;
    vec3 sunCore = vec3(3.2, 2.3, 1.35) * pow(patchDot, 64.0);
    return sky + brightPatch + sunCore;
}

vec3 shadeSolid(HitInfo hit, vec3 V, float animT) {
    vec3 sunDir = normalize(vec3(0.14, 0.23, -0.96));
    if (hit.feature == FEAT_SLATE) {
        vec2 slabUv = mat2(0.92, -0.39, 0.39, 0.92) * hit.pos.xz;
        float strata = fbm(slabUv * vec2(1.8, 5.4) + vec2(0.0, hit.pos.y * 10.0), 4);
        float micro = fbm(slabUv * vec2(8.0, 22.0), 3);
        float wet = 1.0 - smoothstep(0.0, 0.16, max(hit.pos.y, 0.0));
        vec3 drySlate = mix(vec3(0.022, 0.026, 0.034), vec3(0.045, 0.052, 0.064), strata);
        vec3 wetSlate = drySlate * 0.42;
        vec3 base = mix(drySlate, wetSlate, wet);
        float detailFade = 1.0 / (1.0 + 0.08 * hit.t);
        vec3 n = normalize(hit.normal + vec3(micro - 0.5, 0.0, strata - 0.5) * mix(0.11, 0.035, wet) * detailFade);
        float ndl = max(dot(n, sunDir), 0.0);
        float ndv = max(dot(n, V), 0.08);
        vec3 H = normalize(sunDir + V);
        float rough = mix(0.64, 0.10, wet);
        float spec = pow(max(dot(n, H), 0.0), mix(16.0, 120.0, wet)) * mix(0.05, 0.70, wet);
        float fres = mix(0.02, 0.20, wet) + mix(0.06, 0.52, wet) * pow(1.0 - ndv, 5.0);
        vec3 envRefl = skyRadiance(reflect(-V, n)) * mix(0.04, 0.50, wet) * fres * smoothstep(0.05, 0.28, ndv);
        vec3 ambient = base * mix(vec3(0.10, 0.15, 0.24), vec3(0.22, 0.24, 0.28), 0.5 + 0.5 * n.y);
        return ambient + base * vec3(1.35, 1.10, 0.85) * ndl + vec3(1.45, 1.18, 0.90) * spec * (1.0 - rough * 0.45) + envRefl;
    }
    if (hit.feature == FEAT_REED) {
        bool plume = (hit.reedId == 2 || hit.reedId == 5) && hit.reedS > 0.56 && hit.reedS < 0.94;
        vec3 stemCol = mix(vec3(0.042, 0.100, 0.036), vec3(0.19, 0.165, 0.068), smoothstep(0.10, 0.90, hit.reedS));
        vec3 plumeCol = mix(vec3(0.11, 0.062, 0.032), vec3(0.18, 0.125, 0.065), smoothstep(0.56, 0.94, hit.reedS));
        vec3 albedo = plume ? plumeCol : stemCol;
        float ndl = max(dot(hit.normal, sunDir), 0.0);
        float rim = pow(1.0 - max(dot(hit.normal, V), 0.0), 2.5);
        float back = pow(max(dot(-V, sunDir), 0.0), 2.8);
        vec3 amb = albedo * vec3(0.16, 0.22, 0.28);
        vec3 diff = albedo * vec3(1.35, 1.12, 0.82) * (0.24 + 0.76 * ndl);
        vec3 trans = albedo * vec3(1.90, 1.42, 0.62) * (back * 0.82 + rim * 0.28 * (plume ? 1.2 : 0.7));
        return amb + diff + trans;
    }
    return skyRadiance(-V);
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
        float fres = fresnelDielectric(max(dot(n, -rd), 0.02), 1.0, 1.333);
        vec3 bedCol = vec3(0.018, 0.024, 0.030);
        col = mix(bedCol, reflCol, clamp(fres * 1.15 + 0.08, 0.0, 1.0));
    } else {
        col = shadeSolid(primaryHit, -rd, tc.animTime);
    }
    float depth = (primaryHit.feature == FEAT_SKY) ? -1.0 : dot(primaryHit.pos - tc.ro, tc.mat[2]);
    return vec4(col, depth);
}

// Buffer B: Per-feature ID (R), expected previous forward depth (G), and reprojected previous UV (BA).
// iChannel0 = current Buffer A, iChannel1 = previous Buffer A (for water surface disocclusion check).
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    TemporalCam tc = getTemporalCam();
    ivec2 size = ivec2(iResolution.xy);
    vec2 invSize = 1.0 / vec2(size);
    float aspect = iResolution.x / max(iResolution.y, 1.0);
    vec2 curJitter = temporalFrameJitter(iFrame);
    vec2 prevJitter = temporalFrameJitter(max(iFrame - 1, 0));
    vec2 uv = (2.0 * (fragCoord + curJitter) - iResolution.xy) / iResolution.y;
    vec3 rd = cameraRay(tc.mat, uv, tc.focal);
    HitInfo hit = traceScene(tc.ro, rd, tc.animTime, true);

    vec2 prevTexUv = vec2(-1.0);
    float expectedPrevDepth = -1.0;

    if (hit.feature == FEAT_SKY) {
        vec3 proj = temporalProjectDirection(rd, tc.prevMat, tc.prevFocal, aspect);
        prevTexUv = proj.xy - prevJitter * invSize;
        expectedPrevDepth = -1.0;
    } else if (hit.feature == FEAT_SLATE) {
        vec3 proj = temporalProjectUV(hit.pos, tc.prevRo, tc.prevMat, tc.prevFocal, aspect);
        prevTexUv = proj.xy - prevJitter * invSize;
        expectedPrevDepth = proj.z;
    } else if (hit.feature == FEAT_REED && hit.reedId >= 0) {
        // Foliage reprojection: evaluate previous-frame deformed world position.
        vec3 prevCenter = reedDeformedPoint(hit.reedId, hit.reedS, tc.prevAnimTime);
        vec3 prevPos = prevCenter + hit.reedLocalOffset;
        vec3 proj = temporalProjectUV(prevPos, tc.prevRo, tc.prevMat, tc.prevFocal, aspect);
        prevTexUv = proj.xy - prevJitter * invSize;
        expectedPrevDepth = proj.z;
    } else if (hit.feature == FEAT_WATER) {
        vec3 surfProj = temporalProjectUV(hit.pos, tc.prevRo, tc.prevMat, tc.prevFocal, aspect);
        vec2 surfUv = surfProj.xy - prevJitter * invSize;
        bool surfValid = temporalInBounds(surfUv);
        if (surfValid) {
            // Check nearest texel in prevBufferA (exact since buffer-a and buffer-b share curJitter)
            // so newly uncovered water pixels behind moving reeds immediately trigger disocclusion rejection.
            ivec2 sp = clamp(ivec2(floor(surfUv * vec2(size))), ivec2(0), size - 1);
            float pd = texelFetch(iChannel1, sp, 0).a;
            surfValid = temporalDepthValid(surfProj.z, pd, 0.06, 0.04);
        }
        if (surfValid) {
            float curv;
            vec3 n = waterNormal(hit.pos.xz, tc.animTime, curv);
            vec3 R = reflect(rd, n);
            R.y = max(R.y, 0.015);
            R = normalize(R);
            HitInfo refl = traceScene(hit.pos + vec3(0.0, 0.004, 0.0), R, tc.animTime, false);
            vec2 candUnjittered = surfProj.xy;
            bool isReflReed = false;
            if (refl.feature == FEAT_SKY) {
                candUnjittered = temporalReflectionValid(curv, 10.0, 0.08)
                    ? temporalProjectDirection(rd, tc.prevMat, tc.prevFocal, aspect).xy
                    : surfProj.xy;
            } else if (refl.feature == FEAT_REED && refl.reedId >= 0 && temporalReflectionValid(curv, refl.t, 0.08)) {
                vec3 prevReed = reedDeformedPoint(refl.reedId, refl.reedS, tc.prevAnimTime) + refl.reedLocalOffset;
                vec3 virtPrev = vec3(prevReed.x, -prevReed.y, prevReed.z);
                candUnjittered = temporalProjectUV(virtPrev, tc.prevRo, tc.prevMat, tc.prevFocal, aspect).xy;
                isReflReed = true;
            } else if (temporalReflectionValid(curv, refl.t, 0.08)) {
                vec3 virt = temporalVirtualReflectionHit(tc.ro, hit.pos, refl.t);
                candUnjittered = temporalProjectUV(virt, tc.prevRo, tc.prevMat, tc.prevFocal, aspect).xy;
            }
            vec2 candUv = candUnjittered - prevJitter * invSize;

            // Validate that candUv in the previous frame sampled the water plane (not a foreground reed/bank/sky).
            bool candOk = false;
            if (temporalInBounds(candUv)) {
                vec2 prevScreenUv = (candUnjittered * 2.0 - 1.0) * vec2(aspect, 1.0);
                vec3 prevRd = cameraRay(tc.prevMat, prevScreenUv, tc.prevFocal);
                if (prevRd.y < -1e-4) {
                    float tW = -tc.prevRo.y / prevRd.y;
                    if (tW > 0.0) {
                        float expZ = tW * dot(prevRd, tc.prevMat[2]);
                        ivec2 cp = clamp(ivec2(floor(candUv * vec2(size))), ivec2(0), size - 1);
                        float prevCandDepth = texelFetch(iChannel1, cp, 0).a;
                        if (temporalDepthValid(expZ, prevCandDepth, 0.08, 0.06)) {
                            prevTexUv = candUv;
                            expectedPrevDepth = expZ;
                            candOk = true;
                        }
                    }
                }
            }
            if (!candOk && !isReflReed) {
                prevTexUv = surfUv;
                expectedPrevDepth = surfProj.z;
            }
        }
    }

    fragColor = vec4(hit.feature, expectedPrevDepth, prevTexUv);
}
