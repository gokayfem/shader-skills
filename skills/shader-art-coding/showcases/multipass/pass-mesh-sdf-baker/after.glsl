// @render time=1.2
// Standalone review approximation of mesh-sdf-baker. Narrow-band procedural voxel reconstruction.
#define DEBUG_MODE 0
#define AA 2

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;
float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec3 saturate(vec3 x) { return clamp(x, 0.0, 1.0); }
mat2 rot2(float a) {
    vec2 cs = normalize(vec2(cos(a), sin(a)));
    return mat2(cs.x, cs.y, -cs.y, cs.x);
}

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
vec2 hash22(vec2 p) {
    ivec2 q = ivec2(floor(p));
    return uintToUnit(pcg3d(uvec3(q.x, q.y, 0x2545u))).xy;
}
vec3 hash33(vec3 p) { return uintToUnit(pcg3d(uvec3(ivec3(floor(p))))); }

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

// ---- shader-skills library: pattern ----
float filteredGrid(vec2 p, vec2 w, float n) {
    w = max(w, 1e-4);
    vec2 a = p + 0.5 * w;
    vec2 b = p - 0.5 * w;
    vec2 i = (floor(a) + min(fract(a) * n, 1.0) - floor(b) - min(fract(b) * n, 1.0)) / (n * w);
    return 1.0 - (1.0 - i.x) * (1.0 - i.y);
}

// ---- shader-skills library: sdf3d ----
float sdRoundBox(vec3 p, vec3 b, float r) {
    vec3 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}
float sdTorus(vec3 p, vec2 t) {
    vec2 q = vec2(length(p.xz) - t.x, p.y);
    return length(q) - t.y;
}

// ---- shader-skills library: raymarch ----
#define ZERO (min(iFrame, 0))
vec2 map(vec3 p);
const int RAYMARCH_MAX_STEPS = 256;
float sdfConservativeStep(float d, float stepScale, float voxelSize, float hitEps) {
    float s = clamp(stepScale, 0.1, 1.0);
    float ad = max(d, 0.0);
    if (ad <= hitEps) return 0.0;
    float baseStep = ad * s;
    if (voxelSize > 0.0 && ad < 1.5 * voxelSize) {
        float bandStep = min(baseStep, 0.35 * voxelSize);
        return max(bandStep, min(0.15 * voxelSize, max(0.5 * ad, hitEps)));
    }
    return max(baseStep, hitEps);
}
vec3 raymarchRefined(vec3 ro, vec3 rd, float tmin, float tmax, float stepScale, float voxelSize, int refineSteps) {
    float t = tmin;
    float tPrev = tmin;
    float dPrev = 1e9;
    for (int i = ZERO; i < RAYMARCH_MAX_STEPS; i++) {
        vec2 h = map(ro + rd * t);
        float hitEps = max(0.0002 * t, 1e-5);
        if (h.x <= 0.0 && dPrev > 0.0 && i > 0) {
            float tLo = tPrev;
            float tHi = t;
            float matId = h.y;
            int nRef = clamp(refineSteps, 0, 12);
            for (int j = ZERO; j < nRef; j++) {
                float tMid = 0.5 * (tLo + tHi);
                vec2 hm = map(ro + rd * tMid);
                if (hm.x > 0.0) {
                    tLo = tMid;
                } else {
                    tHi = tMid;
                    matId = hm.y;
                }
            }
            return vec3(0.5 * (tLo + tHi), matId, float(i + nRef));
        }
        if (abs(h.x) <= hitEps || h.x <= 0.0) {
            return vec3(t, h.y, float(i));
        }
        tPrev = t;
        dPrev = h.x;
        t += sdfConservativeStep(h.x, stepScale, voxelSize, hitEps);
        if (t > tmax) break;
    }
    return vec3(-1.0, -1.0, float(RAYMARCH_MAX_STEPS));
}
vec3 calcNormal(vec3 p, float eps) {
    vec3 n = vec3(0.0);
    for (int i = ZERO; i < 4; i++) {
        vec3 e = 0.5773 * (2.0 * vec3((((i + 3) >> 1) & 1), ((i >> 1) & 1), (i & 1)) - 1.0);
        n += e * map(p + e * eps).x;
    }
    return normalize(n);
}
float calcAO(vec3 p, vec3 n, float scale) {
    float occ = 0.0;
    float weight = 1.0;
    for (int i = ZERO; i < 5; i++) {
        float h = 0.01 + scale * float(i) / 4.0;
        float d = map(p + h * n).x;
        occ += (h - d) * weight;
        weight *= 0.95;
    }
    return clamp(1.0 - 3.0 * occ / max(scale / 0.12, 1e-3), 0.0, 1.0);
}

// ---- shader-skills library: camera ----
mat3 cameraMatrix(vec3 ro, vec3 ta, float roll) {
    vec3 w = normalize(ta - ro);
    vec3 up = vec3(sin(roll), cos(roll), 0.0);
    vec3 u = normalize(cross(w, up));
    vec3 v = cross(u, w);
    return mat3(u, v, w);
}
vec3 cameraRay(mat3 cam, vec2 uv, float focal) {
    return normalize(cam * vec3(uv, focal));
}

// ---- shader-skills library: shading ----
vec3 fresnelSchlick(float u, vec3 f0) {
    float m = clamp(1.0 - u, 0.0, 1.0);
    float m2 = m * m;
    return f0 + (1.0 - f0) * (m2 * m2 * m);
}
float distributionGGX(float NoH, float alpha) {
    float a2 = alpha * alpha;
    float d = NoH * NoH * (a2 - 1.0) + 1.0;
    return a2 / (PI * d * d);
}
float visibilitySmithGGX(float NoV, float NoL, float alpha) {
    float a2 = alpha * alpha;
    float gv = NoL * sqrt(NoV * NoV * (1.0 - a2) + a2);
    float gl = NoV * sqrt(NoL * NoL * (1.0 - a2) + a2);
    return 0.5 / max(gv + gl, 1e-6);
}
vec3 specularGGX(vec3 n, vec3 v, vec3 l, float roughness, vec3 f0) {
    vec3 h = normalize(v + l);
    float NoL = clamp(dot(n, l), 0.0, 1.0);
    float NoV = max(dot(n, v), 1e-4);
    float NoH = clamp(dot(n, h), 0.0, 1.0);
    float VoH = clamp(dot(v, h), 0.0, 1.0);
    float alpha = max(roughness, 0.045);
    alpha *= alpha;
    return PI * distributionGGX(NoH, alpha) * visibilitySmithGGX(NoV, NoL, alpha) * fresnelSchlick(VoH, f0) * NoL;
}
vec3 shadePBR(vec3 n, vec3 v, vec3 l, vec3 albedo, float roughness, float metallic) {
    vec3 f0 = mix(vec3(0.04), albedo, metallic);
    float NoL = clamp(dot(n, l), 0.0, 1.0);
    vec3 F = fresnelSchlick(max(dot(n, v), 0.0), f0);
    vec3 diffuse = albedo * (1.0 - metallic) * (1.0 - F) * NoL;
    return diffuse + specularGGX(n, v, l, roughness, f0);
}
vec3 envBRDFApprox(vec3 f0, float NoV, float roughness) {
    vec4 r = roughness * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
    float a = min(r.x * r.x, exp2(-9.28 * NoV)) * r.x + r.y;
    vec2 ab = vec2(-1.04, 1.04) * a + r.zw;
    return f0 * ab.x + ab.y;
}
vec3 hemisphereLight(vec3 n, vec3 skyColor, vec3 groundColor) {
    return mix(groundColor, skyColor, 0.5 + 0.5 * n.y);
}

// ---- shader-skills library: color ----
vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

// ---- shader-skills library: tonemap ----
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

// ---- shader-skills library: volume ----
float distanceFog(float t, float density) { return 1.0 - exp(-t * density); }

// ---- shader-skills library: post ----
vec2 aaOffset(int i) {
    return fract(0.5 + float(i) * vec2(0.7548776662, 0.5698402910)) - 0.5;
}
vec3 ditherTPDF(vec2 fragCoord, int frame) {
    vec2 r = hash22(vec2(floor(fragCoord) + 7919.0 * float(frame % 1024)));
    return vec3((r.x + r.y - 1.0) / 255.0);
}

// ---- shader ----
const float STEP_MODE = 1.0;         // 1 conservative + bisection refinement | 0 naive sphere trace
const float CAMERA_AZIMUTH = 0.46;   // camera orbit angle (radians)
const float CAMERA_ELEV = 0.38;      // camera elevation angle (radians)
const float LIGHT_ANGLE = 0.78;      // key sun azimuth (radians)
const float EXPOSURE = 1.05;
const float FOCAL = 4.38;

// Shared world bounds, grid metadata, mesh evaluators, and analytic references for the 2-pass 3D SDF atlas study.

const float WALL_THICKNESS = 0.068;  // hollow seed-capsule wall thickness in world units
const float CUTAWAY = 0.35;          // 0 closed capsule | >0 split-shell cutaway revealing inner wall

const vec3  VOL_MIN = vec3(-1.22, -0.02, -0.66);
const vec3  VOL_MAX = vec3(1.22, 1.26, 0.66);
const vec3  VOL_DIMS = vec3(128.0, 64.0, 64.0);
const float VOL_TILES_PER_ROW = 8.0; // 8 x 8 tiles of 128 x 64 slices = 1024 x 512 isotropic atlas (~0.020 voxel)

const vec3  TORUS_POS = vec3(-0.62, 0.56, 0.04);
const vec2  TORUS_RAD = vec2(0.40, 0.145);
const vec3  CAPSULE_POS = vec3(0.58, 0.66, -0.02);
const float CAPSULE_HALF_H = 0.22;
const float CAPSULE_MID_R = 0.36;
const float CAPSULE_CUT_Y = 0.18;

const float MAT_FLOOR = 1.0;
const float MAT_PLINTH = 2.0;
const float MAT_TORUS = 3.0;
const float MAT_CAPSULE = 4.0;

float sdfVoxelSpacing() {
    vec3 spacing = (VOL_MAX - VOL_MIN) / max(VOL_DIMS - 1.0, vec3(1.0));
    return max(spacing.x, max(spacing.y, spacing.z));
}

float sdHollowCapsuleExact(vec3 p, float halfH, float midR, float cutY, float wallThick) {
    vec2 q = vec2(length(p.xz), p.y);
    float dRim = length(q - vec2(midR, cutY));
    float dSide = abs(q.x - midR);
    float dBot = abs(length(vec2(q.x, q.y + halfH)) - midR);
    float dCenter = (q.y >= cutY) ? dRim : ((q.y >= -halfH) ? dSide : dBot);
    return dCenter - 0.5 * wallThick;
}

float smaxCut(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / max(k, 1e-5);
    return max(a, b) + h * h * k * 0.25;
}

float analyticCapsuleWithCutaway(vec3 p) {
    vec3 pc = p - CAPSULE_POS;
    pc.xz = rot2(-0.38) * pc.xz;
    float dc = sdHollowCapsuleExact(pc, CAPSULE_HALF_H, CAPSULE_MID_R, CAPSULE_CUT_Y, WALL_THICKNESS);
    if (CUTAWAY > 0.01) {
        float angle = mix(0.02, 1.12, clamp(CUTAWAY, 0.0, 1.0));
        float wedge = abs(pc.x) * cos(angle) - pc.z * sin(angle);
        float cutFloor = -0.34 - pc.y;
        float cutRegion = smaxCut(wedge, cutFloor, 0.028);
        dc = smaxCut(dc, -cutRegion, 0.014);
    }
    return dc;
}

vec2 analyticSubjects(vec3 p) {
    vec3 pt = p - TORUS_POS;
    pt.xz = rot2(-0.28) * pt.xz;
    pt.yz = rot2(1.18) * pt.yz;
    float dt = sdTorus(pt, TORUS_RAD);
    float dc = analyticCapsuleWithCutaway(p);
    return (dt < dc) ? vec2(dt, MAT_TORUS) : vec2(dc, MAT_CAPSULE);
}


// Review approximation. Fold into the nearest longitude and latitude
// face planes of the 72 x 36 ring instead of testing triangle patches.
float nodeField(vec3 p) {
    if (p.x > 0.05) return analyticCapsuleWithCutaway(p);
    vec3 q = p - TORUS_POS;
    q.xz = rot2(-0.28) * q.xz;
    q.yz = rot2(1.18) * q.yz;
    float u = TAU / 72.0, v = TAU / 36.0;
    float a = mod(atan(q.z, q.x + 1e-8), u) - 0.5*u;
    vec2 tube = vec2(length(q.xz)*cos(a)/cos(0.5*u)-TORUS_RAD.x,q.y);
    float b = mod(atan(tube.y,tube.x + 1e-8), v) - 0.5*v;
    return length(tube)*cos(b) - TORUS_RAD.y*cos(0.5*v);
}
float sliceField(vec3 p, vec3 h, vec2 f) {
    return mix(mix(nodeField(p),nodeField(p+vec3(h.x,0,0)),f.x),
               mix(nodeField(p+vec3(0,h.y,0)),nodeField(p+vec3(h.xy,0)),f.x),f.y);
}
float localVolume(vec3 p) {
    vec3 h = (VOL_MAX-VOL_MIN)/(VOL_DIMS-1.0);
    vec3 g = (p-VOL_MIN)/h;
    vec3 a = VOL_MIN + floor(g)*h;
    vec3 f = fract(g);
    float guide = analyticSubjects(p).x;
    if (guide > 0.052) return guide;
    return mix(sliceField(a,h,f.xy),sliceField(a+vec3(0,0,h.z),h,f.xy),f.z);
}

vec2 mapStage(vec3 p) {
    vec2 res = vec2(p.y + 0.24, MAT_FLOOR);
    float plinth = sdRoundBox(p - vec3(0.0, -0.10, 0.0), vec3(1.42, 0.14, 0.96), 0.025);
    if (plinth < res.x) res = vec2(plinth, MAT_PLINTH);
    return res;
}

vec2 map(vec3 p) {
    vec2 res = mapStage(p);
    float dVol = localVolume(p);
    if (dVol < res.x) {
        float id = (p.x < 0.0) ? MAT_TORUS : MAT_CAPSULE;
        res = vec2(dVol, id);
    }
    return res;
}

vec2 mapAnalytic(vec3 p) {
    vec2 res = mapStage(p);
    vec2 subj = analyticSubjects(p);
    if (subj.x < res.x) res = subj;
    return res;
}

vec3 traceAnalytic(vec3 ro, vec3 rd, float tmin, float tmax) {
    float t = tmin;
    for (int i = ZERO; i < 160; i++) {
        vec2 h = mapAnalytic(ro + rd * t);
        if (abs(h.x) < max(0.0002 * t, 1e-5)) return vec3(t, h.y, float(i));
        t += h.x;
        if (t > tmax) break;
    }
    return vec3(-1.0, -1.0, 160.0);
}

// Naive forward unrefined sampled-SDF stepper: no narrow-band sub-voxel cap and no zero-crossing bisection.
vec3 raymarchNaiveSampled(vec3 ro, vec3 rd, float tmin, float tmax, float voxelSize) {
    float t = tmin;
    for (int i = ZERO; i < RAYMARCH_MAX_STEPS; i++) {
        vec2 h = map(ro + rd * t);
        float hitEps = max(0.0002 * t, 1e-5);
        if (h.x <= hitEps) return vec3(t, h.y, float(i));
        bool inVol = (h.y == MAT_TORUS || h.y == MAT_CAPSULE);
        float minStep = inVol ? max(0.60 * voxelSize, hitEps) : hitEps;
        t += max(h.x, minStep);
        if (t > tmax) break;
    }
    return vec3(-1.0, -1.0, float(RAYMARCH_MAX_STEPS));
}

// Clearance-to-travel soft shadow immune to slight Lipschitz > 1 gradients in trilinearly sampled 3D SDFs.
float sampledSoftShadow(vec3 ro, vec3 rd, float tmin, float tmax, float k) {
    float res = 1.0;
    float t = tmin;
    for (int i = ZERO; i < 64; i++) {
        float d = map(ro + rd * t).x;
        if (d < 0.0002) return 0.0;
        res = min(res, k * d / t);
        t += clamp(d * 0.8, 0.008, 0.4);
        if (res < 0.005 || t > tmax) break;
    }
    res = clamp(res, 0.0, 1.0);
    return res * res * (3.0 - 2.0 * res);
}

// Symmetric differences across approximately one voxel suppress the stair
// pattern of sub-cell gradients. Contract the stencil for thin walls.
vec3 fieldNormal(vec3 p, float id, float h, vec3 fallback) {
    float r = id == MAT_TORUS ? h : min(0.91*h,0.30*WALL_THICKNESS);
    vec2 e = vec2(r,0);
    vec3 g = vec3(map(p+e.xyy).x-map(p-e.xyy).x,
                  map(p+e.yxy).x-map(p-e.yxy).x,
                  map(p+e.yyx).x-map(p-e.yyx).x);
    return dot(g,g)>1e-10 ? normalize(g) : fallback;
}

float stripe(float d, float width, float px) {
    return 1.0-smoothstep(width-px,width+px,abs(d));
}

void material(float id, vec3 p, float px, out vec3 albedo, out float rough, out float metal, inout vec3 n) {
    float clouds = fbm(p*8.0,5,2.02,0.51);
    float pore = gradientNoise(p*245.0);
    float pits = smoothstep(0.32,0.63,pore+clouds*0.18);
    rough = 0.53;
    metal = 0.0;
    albedo = vec3(0.012,0.021,0.033)*(1.0+0.52*clouds+0.29*pore);
    if (id == MAT_PLINTH) {
        float grid = filteredGrid(p.xz/(5.0*sdfVoxelSpacing()),vec2(px*17.0),55.0);
        albedo = vec3(0.022,0.038,0.05)*(1.0+0.48*clouds+0.27*pore+0.21*grid);
        float scratch = gradientNoise(rot2(0.42)*p.xz*vec2(5,265));
        albedo *= 1.0+0.24*scratch;
    }
    if (id == MAT_TORUS) {
        vec3 q = p-TORUS_POS;
        q.xz = rot2(-0.28)*q.xz;
        q.yz = rot2(1.18)*q.yz;
        float v = atan(q.y,length(q.xz)-TORUS_RAD.x);
        vec2 radial = vec2(cos(v),sin(v))*TORUS_RAD.y;
        vec3 tangent = vec3(normalize(q.xz)*(-sin(v)),cos(v)).xzy;
        tangent.yz = rot2(-1.18)*tangent.yz;
        tangent.xz = rot2(0.28)*tangent.xz;
        float machining = gradientNoise(radial*245.0 + q.xz*3.0);
        float scuff = gradientNoise(radial*86.0 + q.xz*6.0);
        float grooves = stripe(abs(v-1.32)*0.145-0.024,0.002,px);
        float oxide = smoothstep(0.22,0.64,clouds+0.27*pore);
        albedo = mix(vec3(0.94,0.345,0.118),vec3(0.41,0.093,0.025),oxide);
        albedo *= 1.0+0.26*machining+0.12*scuff-0.48*grooves-0.35*pits;
        rough = clamp(0.285+0.14*machining+0.11*oxide+0.06*pore,0.18,0.52);
        metal = 0.98-0.29*oxide;
        n = normalize(n+tangent*(0.045*machining+0.025*scuff)+0.011*vec3(pore,clouds,scuff));
    }
    if (id == MAT_CAPSULE) {
        vec3 q = p-CAPSULE_POS;
        q.xz = rot2(-0.38)*q.xz;
        float r = length(vec3(q.x,min(q.y+CAPSULE_HALF_H,0.0),q.z));
        float inner = 1.0-smoothstep(-0.008,0.008,r-CAPSULE_MID_R);
        float lip = q.y-CAPSULE_CUT_Y;
        float gold = max(stripe(lip+0.042,0.004,px),stripe(lip+0.057,0.0015,px));
        float angle = mix(0.02,1.12,clamp(CUTAWAY,0.0,1.0));
        float wedge = abs(q.x)*cos(angle)-q.z*sin(angle);
        float cut = CUTAWAY>0.01 ? 1.0-smoothstep(0.003,0.011,abs(smaxCut(wedge,-0.34-q.y,0.028))) : 0.0;
        gold = max(gold,max(cut,smoothstep(-0.006,0.0,lip)));
        // Cobalt slip pooled under a translucent ivory glaze.
        float wash = fbm(q*vec3(5,28,5)+clouds*0.92,5,2.07,0.55);
        float level = q.y+0.18+0.089*wash+0.063*clouds;
        float ink = (1.0-smoothstep(-0.085,0.028,level))*(1.0-inner);
        vec3 ivory = vec3(0.89,0.775,0.57)*(1.0+0.15*clouds+0.09*pore);
        vec3 cobalt = mix(vec3(0.007,0.022,0.088),vec3(0.022,0.21,0.30),saturate(0.44+wash+0.32*clouds));
        albedo = mix(ivory,cobalt,ink);
        albedo *= 1.0-0.53*pits-0.22*inner;
        albedo = mix(albedo,vec3(0.98,0.55,0.145)*(1.0+0.27*pore),gold);
        rough = 0.245+0.06*pore+0.14*inner;
        metal = gold;
        n = normalize(n+0.012*vec3(wash,pore,clouds));
    }
}

// Studio cards with angular penumbra driven by microsurface roughness.
vec3 studio(vec3 r,float rough) {
    float w = rough*rough*1.6;
    float high = smoothstep(-0.4,0.06,r.y);
    float left = stripe(r.x+0.64,0.155,w)*high;
    float top = smoothstep(0.68-w,0.68+w,r.y)*smoothstep(-0.4,0.4,-r.z);
    float right = smoothstep(0.83-w,0.83+w,r.x)*high;
    float rim = stripe(r.y-0.22,0.083,w)*smoothstep(0.31,0.78,-r.z);
    return vec3(0.032,0.043,0.056)+vec3(0.24,0.30,0.42)*high
         + vec3(4.2,5.2,6.4)*left+vec3(6.2,5.4,4.5)*top
         + vec3(3.6,2.7,1.9)*right+vec3(9.1,7.6,6.3)*rim;
}

// Cone clearance gives soft boundaries to reflected silhouettes.
vec3 reflectedLight(vec3 p,vec3 r,float rough,vec3 env) {
    float t = 0.016;
    float best = 1.0;
    vec3 radiance = env;
    vec3 nearest = p;
    float id = 0.0;
    for (int i=ZERO; i<34; ++i) {
        vec3 q = p+r*t;
        vec2 hit = map(q);
        float cone = max(0.002,t*rough*rough*0.83);
        float gap = hit.x/cone;
        if (gap<best) {
            best = gap;
            nearest = q;
            id = hit.y;
            radiance = hit.y==MAT_TORUS ? vec3(0.49,0.144,0.046) :
                       hit.y==MAT_CAPSULE ? mix(vec3(0.018,0.05,0.11),vec3(0.66,0.52,0.36),smoothstep(0.36,0.59,q.y)) :
                       vec3(0.045,0.071,0.085);
        }
        if (hit.x<0.001 || t>2.8) break;
        t += max(0.004,hit.x*0.84);
    }
    if (id >= MAT_TORUS) {
        vec3 m = calcNormal(nearest,0.023);
        vec3 rr = reflect(r,m);
        float facing = saturate(dot(m,normalize(vec3(-0.6,0.8,0.5))));
        vec3 card = studio(rr,rough+0.27);
        float openness = smoothstep(-0.32,0.57,rr.y);
        radiance *= 0.12 + 0.66*facing;
        radiance += card*mix(0.07,0.65,openness)*(id==MAT_TORUS ? vec3(0.65,0.22,0.075) : vec3(0.064));
    }
    return mix(radiance,env,smoothstep(0.0,1.0,best));
}

vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float az = CAMERA_AZIMUTH - 0.58 + 0.26 * sin(TAU * iTime / 3.0);
    float el = clamp(CAMERA_ELEV + 0.065 * cos(TAU * iTime / 3.0), 0.10, 1.35);
    float dist = 3.42;
    vec3 ta = vec3(-0.09, 0.52, 0.02);
    vec3 ro = ta + dist * vec3(cos(el) * sin(az), sin(el), cos(el) * cos(az));
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec3 rd = cameraRay(cam, uv, FOCAL);

    float keyAngle = LIGHT_ANGLE + 1.61 + 0.19*cos(TAU*iTime/3.0);
    vec3 sunDir = normalize(vec3(cos(keyAngle) * 0.82, 0.76, sin(keyAngle) * 0.82));
    vec3 sunCol = vec3(4.4, 3.85, 3.1);
    vec3 skyFill = vec3(0.29, 0.38, 0.54);
    vec3 groundFill = vec3(0.055, 0.047, 0.034);
    float h = sdfVoxelSpacing();



    vec3 sky = vec3(0.004,0.007,0.012);
    vec3 hit = (STEP_MODE >= 0.5)
        ? raymarchRefined(ro, rd, 0.05, 18.0, 0.75, h, 8)
        : raymarchNaiveSampled(ro, rd, 0.05, 18.0, h);









    if (hit.x < 0.0) return sky;

    float t = hit.x;
    vec3 p = ro + rd * t;
    float normEps = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * t, 0.48 * h) : max(0.0005 * t, 1e-4);
    vec3 n = calcNormal(p, normEps);
    vec3 v = -rd;

    vec3 albedo;
    float rough, metal;
    if (hit.y >= MAT_TORUS) n = fieldNormal(p, hit.y, h, n);
    vec3 surfaceNormal = n;
    material(hit.y, p, t * 2.0 / (iResolution.y * FOCAL), albedo, rough, metal, n);



    bool stage = hit.y<=MAT_PLINTH;
    float sha = sampledSoftShadow(p+n*0.004,sunDir,0.01,3.0,3.8);
    float ao = calcAO(p,n,0.23)*calcAO(p,n,0.52);
    vec3 refl = reflect(rd,n);
    vec3 f0 = mix(vec3(0.04),albedo,metal);
    vec3 key = shadePBR(n,v,sunDir,albedo,rough,metal)*sunCol*sha;
    vec3 fill = albedo*(1.0-metal)*hemisphereLight(n,skyFill,groundFill)*ao;
    vec3 env = stage ? vec3(0.018,0.029,0.041) : studio(refl,rough);
    if (hit.y!=MAT_FLOOR) env = reflectedLight(p+0.005*n,refl,rough,env);
    if (hit.y==MAT_PLINTH) env = mix(vec3(0.027,0.043,0.058),env,0.57);
    vec3 spec = envBRDFApprox(f0,max(dot(n,v),0.0),rough)*env*mix(0.25,1.0,ao);
    vec3 bounce = albedo*(1.0-metal)*vec3(0.52,0.63,0.83)*saturate(dot(n,normalize(vec3(-1,0.6,-0.74))))*ao;
    if (hit.y==MAT_CAPSULE) {
        bounce += albedo*vec3(0.48,0.28,0.125)*(1.0-ao)*saturate(p.y*2.0);
    }
    if (hit.y==MAT_FLOOR) {
        float spill = exp(-0.085*dot(p.xz,p.xz));
        key = spec = bounce = vec3(0.0);
        fill = vec3(0.004,0.007,0.012)+vec3(0.029,0.055,0.086)*spill+albedo*spill*ao;
    }
    else if (stage) {
        float falloff = exp(-0.51*dot(p.xz,p.xz));
        key *= falloff;
        fill *= 0.18+0.82*falloff;
        spec *= falloff;
        bounce *= falloff;
    }


    if (hit.y==MAT_FLOOR) return fill;
    vec3 col = key + fill + spec + bounce;
    return mix(col, sky, distanceFog(t, 0.003));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 acc = vec3(0.0);
    for (int i = 0; i < AA; i++) {
        vec3 c = render(fragCoord + (AA > 1 ? aaOffset(i) : vec2(0.0)));
#if DEBUG_MODE == 0
        c = tonemapAgX(c * EXPOSURE);
#endif
        acc += c;
    }
    vec3 col = acc / float(AA);
#if DEBUG_MODE == 0
    col = linearToSrgb(col) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
