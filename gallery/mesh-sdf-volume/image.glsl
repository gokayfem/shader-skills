// Image pass: Raymarches the baked 64^3 3D SDF slice atlas stored in iChannel0 using sampleSdfAtlas() and
// conservative stepping with zero-crossing bisection refinement (raymarchRefined vs naive raymarch).
// Bind Buffer A to iChannel0 with linear filtering, clamp wrapping, floating-point storage, no mipmaps.

#define DEBUG_MODE 0   // 0 final | 1 atlas slice contours | 2 normals | 3 sign disagreement | 4 steps | 5 world error & missed wall | 6 lighting terms
#define AA 1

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
vec3 closestPointOnTriangle(vec3 p, vec3 a, vec3 b, vec3 c) {
    vec3 ab = b - a;
    vec3 ac = c - a;
    vec3 ap = p - a;
    float d1 = dot(ab, ap);
    float d2 = dot(ac, ap);
    if (d1 <= 0.0 && d2 <= 0.0) return a;

    vec3 bp = p - b;
    float d3 = dot(ab, bp);
    float d4 = dot(ac, bp);
    if (d3 >= 0.0 && d4 <= d3) return b;

    float vc = d1 * d4 - d3 * d2;
    if (vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0) {
        float v = d1 / max(d1 - d3, 1e-12);
        return a + v * ab;
    }

    vec3 cp = p - c;
    float d5 = dot(ab, cp);
    float d6 = dot(ac, cp);
    if (d6 >= 0.0 && d5 <= d6) return c;

    float vb = d5 * d2 - d1 * d6;
    if (vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0) {
        float w = d2 / max(d2 - d6, 1e-12);
        return a + w * ac;
    }

    float va = d3 * d6 - d5 * d4;
    if (va <= 0.0 && (d4 - d3) >= 0.0 && (d5 - d6) >= 0.0) {
        float w = (d4 - d3) / max((d4 - d3) + (d5 - d6), 1e-12);
        return b + w * (c - b);
    }

    float denom = 1.0 / max(va + vb + vc, 1e-12);
    float v = vb * denom;
    float w = vc * denom;
    return a + ab * v + ac * w;
}
vec3 sdfAtlasWorldToVoxel(vec3 p, vec3 bMin, vec3 bMax, vec3 gridDims) {
    vec3 span = max(bMax - bMin, vec3(1e-6));
    vec3 uvw = clamp((p - bMin) / span, 0.0, 1.0);
    return uvw * max(gridDims - 1.0, vec3(0.0));
}
vec2 sdfAtlasSliceUV(vec2 voxelXY, float sliceIdx, vec2 sliceDims, float tilesPerRow, vec2 atlasSize) {
    float tx = mod(sliceIdx, tilesPerRow);
    float ty = floor(sliceIdx / tilesPerRow);
    vec2 localXY = clamp(voxelXY, vec2(0.0), max(sliceDims - 1.0, vec2(0.0))) + 0.5;
    vec2 tileOrigin = vec2(tx * sliceDims.x, ty * sliceDims.y);
    return (tileOrigin + localXY) / max(atlasSize, vec2(1.0));
}
float sampleSdfAtlas(sampler2D atlas, vec3 p, vec3 bMin, vec3 bMax, vec3 gridDims, float tilesPerRow) {
    vec3 clamped = clamp(p, bMin, bMax);
    float outDist = length(p - clamped);
    vec3 vc = sdfAtlasWorldToVoxel(clamped, bMin, bMax, gridDims);
    float z0 = floor(vc.z);
    float z1 = min(z0 + 1.0, max(gridDims.z - 1.0, 0.0));
    float fz = vc.z - z0;
    vec2 atlasSize = vec2(textureSize(atlas, 0));
    vec2 uv0 = sdfAtlasSliceUV(vc.xy, z0, gridDims.xy, tilesPerRow, atlasSize);
    vec2 uv1 = sdfAtlasSliceUV(vc.xy, z1, gridDims.xy, tilesPerRow, atlasSize);
    float d0 = textureLod(atlas, uv0, 0.0).r;
    float d1 = textureLod(atlas, uv1, 0.0).r;
    float dBox = mix(d0, d1, fz);
    return (outDist > 0.0) ? length(vec2(outDist, max(dBox, 0.0))) : dBox;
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
vec3 srgbToLinear(vec3 c) {
    c = max(c, 0.0);
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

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

// ---- shader-skills library: debug ----
vec3 debugDistance(float d) {
    vec3 col = (d > 0.0) ? vec3(0.9, 0.6, 0.3) : vec3(0.4, 0.7, 0.85);
    col *= 1.0 - exp(-4.0 * abs(d));
    col *= 0.8 + 0.2 * cos(TAU * d / 0.1);
    return mix(col, vec3(1.0), 1.0 - smoothstep(0.0, 0.01, abs(d)));
}
vec3 debugNormal(vec3 n) { return 0.5 + 0.5 * n; }
vec3 debugHeat(float t) {
    t = clamp(t, 0.0, 1.0);
    return clamp(vec3(1.5 * t, 1.6 * t * t * t - 0.1, 0.9 * sin(PI * t) + 0.2 * t * t), 0.0, 1.0);
}

// ---- shader ----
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

vec3 torusMeshVertex(float iu, float iv, float nu, float nv) {
    float u = TAU * iu / nu;
    float v = TAU * iv / nv;
    float rr = TORUS_RAD.x + TORUS_RAD.y * cos(v);
    return vec3(rr * cos(u), TORUS_RAD.y * sin(v), rr * sin(u));
}

// Local-patch closest-triangle query on a closed 72 x 36 oriented torus mesh (5,184 tris, matching bake_mesh_sdf.py).
// Returns vec2(signedMeshDist, signDisagreementFlag).
vec2 meshTorusSigned(vec3 p) {
    const float NU = 72.0;
    const float NV = 36.0;
    float rXZ = length(p.xz);
    float angU = (rXZ > 1e-6) ? atan(p.z, p.x) : 0.0;
    if (angU < 0.0) angU += TAU;
    float angV = atan(p.y, rXZ - TORUS_RAD.x);
    if (angV < 0.0) angV += TAU;

    float uCenter = floor(angU / TAU * NU + 0.5);
    float vCenter = floor(angV / TAU * NV + 0.5);

    float bestD = 1e9;
    vec3 bestQ = vec3(0.0);
    vec3 bestN = vec3(0.0, 1.0, 0.0);

    for (int du = -1; du <= 0; du++) {
        for (int dv = -1; dv <= 0; dv++) {
            float iu0 = mod(uCenter + float(du), NU);
            float iu1 = mod(iu0 + 1.0, NU);
            float iv0 = mod(vCenter + float(dv), NV);
            float iv1 = mod(iv0 + 1.0, NV);

            vec3 v00 = torusMeshVertex(iu0, iv0, NU, NV);
            vec3 v01 = torusMeshVertex(iu0, iv1, NU, NV);
            vec3 v11 = torusMeshVertex(iu1, iv1, NU, NV);
            vec3 v10 = torusMeshVertex(iu1, iv0, NU, NV);

            vec3 q1 = closestPointOnTriangle(p, v00, v01, v11);
            float d1 = length(p - q1);
            if (d1 < bestD) {
                bestD = d1;
                bestQ = q1;
                bestN = normalize(cross(v01 - v00, v11 - v00));
            }

            vec3 q2 = closestPointOnTriangle(p, v00, v11, v10);
            float d2 = length(p - q2);
            if (d2 < bestD) {
                bestD = d2;
                bestQ = q2;
                bestN = normalize(cross(v11 - v00, v10 - v00));
            }
        }
    }

    // Independent sign check: compare closest-triangle normal sign against torus tube-center radial sign.
    vec3 tubeCenter = (rXZ > 1e-6) ? vec3(p.xz / rXZ * TORUS_RAD.x, 0.0).xzy : vec3(TORUS_RAD.x, 0.0, 0.0);
    vec3 smoothOut = normalize(bestQ - tubeCenter);
    float signSmooth = (dot(p - bestQ, smoothOut) >= 0.0) ? 1.0 : -1.0;
    float signFace = (dot(p - bestQ, bestN) >= 0.0) ? 1.0 : -1.0;
    float disagree = (bestD > 0.004 && signSmooth != signFace) ? 1.0 : 0.0;
    return vec2(signSmooth * bestD, disagree);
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

// Evaluates the baked subjects (faceted torus mesh + hollow capsule) and returns vec3(dBaked, dAnalytic, signDisagree).
vec3 evaluateBakeVoxel(vec3 p) {
    vec3 pt = p - TORUS_POS;
    pt.xz = rot2(-0.28) * pt.xz;
    pt.yz = rot2(1.18) * pt.yz;
    vec2 mt = meshTorusSigned(pt);
    float dtRef = sdTorus(pt, TORUS_RAD);
    float dc = analyticCapsuleWithCutaway(p);

    float dBaked = min(mt.x, dc);
    float dRef = min(dtRef, dc);
    float disagree = ((dBaked < 0.0) != (dRef < 0.0)) ? 1.0 : mt.y;
    return vec3(dBaked, dRef, disagree);
}

const float STEP_MODE = 1.0;         // 1 conservative + bisection refinement | 0 naive sphere trace
const float CAMERA_AZIMUTH = 0.46;   // camera orbit angle (radians)
const float CAMERA_ELEV = 0.38;      // camera elevation angle (radians)
const float LIGHT_ANGLE = 0.78;      // key sun azimuth (radians)
const float EXPOSURE = 1.05;
const float FOCAL = 2.25;

vec2 mapStage(vec3 p) {
    vec2 res = vec2(p.y + 0.24, MAT_FLOOR);
    float plinth = sdRoundBox(p - vec3(0.0, -0.10, 0.0), vec3(1.42, 0.14, 0.96), 0.025);
    if (plinth < res.x) res = vec2(plinth, MAT_PLINTH);
    return res;
}

vec2 map(vec3 p) {
    vec2 res = mapStage(p);
    float dVol = sampleSdfAtlas(iChannel0, p, VOL_MIN, VOL_MAX, VOL_DIMS, VOL_TILES_PER_ROW);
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

void material(float id, vec3 p, float footprint, out vec3 albedo, out float rough, out float metal) {
    rough = 0.55;
    metal = 0.0;
    if (id == MAT_FLOOR) {
        float majorG = filteredGrid(p.xz * 1.0, vec2(footprint * 1.0), 40.0);
        float minorG = filteredGrid(p.xz * 4.0, vec2(footprint * 4.0), 28.0);
        vec3 base = srgbToLinear(vec3(0.14, 0.16, 0.19));
        base = mix(base, srgbToLinear(vec3(0.19, 0.22, 0.26)), 0.45 * minorG);
        albedo = mix(base, srgbToLinear(vec3(0.30, 0.34, 0.38)), 0.70 * majorG);
        rough = 0.78;
    } else if (id == MAT_PLINTH) {
        float h = sdfVoxelSpacing();
        float voxGrid = filteredGrid(p.xz / h, vec2(footprint / h), 18.0);
        float topMask = smoothstep(0.02, 0.039, p.y);
        vec3 stone = srgbToLinear(vec3(0.70, 0.68, 0.63));
        vec3 lines = srgbToLinear(vec3(0.46, 0.50, 0.48));
        albedo = mix(stone, lines, 0.32 * voxGrid * topMask);
        rough = 0.72;
    } else if (id == MAT_TORUS) {
        float grainFade = 1.0 - smoothstep(0.004, 0.020, footprint);
        float glazeVar = 0.035 * gradientNoise(p.xz * 14.0 + p.y * 9.0) * grainFade;
        albedo = srgbToLinear(vec3(0.80, 0.37, 0.24)) * (1.0 + glazeVar);
        rough = clamp(0.27 - 0.04 * glazeVar, 0.20, 0.36);
    } else {
        vec3 pc = p - CAPSULE_POS;
        pc.xz = rot2(-0.38) * pc.xz;
        float rShell = (pc.y < -CAPSULE_HALF_H) ? length(pc - vec3(0.0, -CAPSULE_HALF_H, 0.0)) : length(pc.xz);
        float innerMask = 1.0 - smoothstep(CAPSULE_MID_R - 0.006, CAPSULE_MID_R + 0.006, rShell);
        float cutFace = 0.0;
        if (CUTAWAY > 0.01) {
            float angle = mix(0.02, 1.12, clamp(CUTAWAY, 0.0, 1.0));
            float wedge = abs(pc.x) * cos(angle) - pc.z * sin(angle);
            float cutFloor = -0.34 - pc.y;
            float cutRegion = smaxCut(wedge, cutFloor, 0.028);
            cutFace = 1.0 - smoothstep(0.002, 0.010, abs(cutRegion));
        }
        float grainFade = 1.0 - smoothstep(0.004, 0.022, footprint);
        float fineGrain = gradientNoise(pc.xz * 26.0 + vec2(pc.y * 18.0)) * grainFade;
        vec3 outerCol = srgbToLinear(vec3(0.58, 0.50, 0.35)) * (1.0 + 0.045 * fineGrain);
        vec3 innerCol = srgbToLinear(vec3(0.30, 0.26, 0.20)) * (1.0 + 0.055 * fineGrain);
        vec3 cutCol = srgbToLinear(vec3(0.74, 0.68, 0.54)) * (1.0 + 0.03 * fineGrain);
        albedo = mix(mix(outerCol, innerCol, innerMask), cutCol, 0.85 * cutFace);
        rough = mix(mix(0.38, 0.68, innerMask), 0.54, cutFace);
        metal = mix(0.08, 0.0, cutFace);
    }
}

vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float az = CAMERA_AZIMUTH + 0.18 * iTime;
    float el = clamp(CAMERA_ELEV, 0.10, 1.35);
    float dist = 2.68;
    vec3 ta = vec3(-0.02, 0.48, 0.02);
    vec3 ro = ta + dist * vec3(cos(el) * sin(az), sin(el), cos(el) * cos(az));
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec3 rd = cameraRay(cam, uv, FOCAL);

    vec3 sunDir = normalize(vec3(cos(LIGHT_ANGLE) * 0.82, 0.76, sin(LIGHT_ANGLE) * 0.82));
    vec3 sunCol = vec3(3.1, 2.75, 2.35);
    vec3 skyFill = vec3(0.34, 0.44, 0.58);
    vec3 groundFill = vec3(0.18, 0.16, 0.13);
    float h = sdfVoxelSpacing();

#if DEBUG_MODE == 1
    vec3 sp = vec3(uv.x * 1.45, uv.y * 0.95 + 0.58, 0.0);
    float dS = sampleSdfAtlas(iChannel0, sp, VOL_MIN, VOL_MAX, VOL_DIMS, VOL_TILES_PER_ROW);
    float dA = analyticSubjects(sp).x;
    vec3 c = debugDistance(dS);
    float analyticContour = 1.0 - smoothstep(0.0, 0.008, abs(dA));
    return mix(c, vec3(0.05, 0.95, 0.55), 0.75 * analyticContour);
#endif

    vec3 sky = mix(srgbToLinear(vec3(0.12, 0.15, 0.19)), srgbToLinear(vec3(0.28, 0.36, 0.46)), saturate(0.5 + 0.8 * rd.y));
    vec3 hit = (STEP_MODE >= 0.5)
        ? raymarchRefined(ro, rd, 0.05, 18.0, 0.75, h, 8)
        : raymarchNaiveSampled(ro, rd, 0.05, 18.0, h);

#if DEBUG_MODE == 4
    return debugHeat(hit.z / float(RAYMARCH_MAX_STEPS));
#endif

#if DEBUG_MODE == 3 || DEBUG_MODE == 5
    vec3 hitA = traceAnalytic(ro, rd, 0.05, 18.0);
#endif

#if DEBUG_MODE == 3
    float stripY = 0.22 * iResolution.y;
    if (fragCoord.y < stripY) {
        vec2 suv = vec2((fragCoord.x / iResolution.x - 0.5) * 2.5, (fragCoord.y / stripY) * 1.15 + 0.04);
        vec3 sp3 = vec3(suv.x, suv.y, 0.0);
        float dS3 = sampleSdfAtlas(iChannel0, sp3, VOL_MIN, VOL_MAX, VOL_DIMS, VOL_TILES_PER_ROW);
        float dA3 = analyticSubjects(sp3).x;
        bool signBad = (dS3 < 0.0) != (dA3 < 0.0);
        vec3 base = (dA3 < 0.0) ? vec3(0.18, 0.45, 0.70) : vec3(0.10, 0.14, 0.17);
        if (signBad) base = vec3(1.0, 0.12, 0.42);
        base = mix(base, vec3(1.0), 1.0 - smoothstep(0.0, 0.008, abs(dA3)));
        float div = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - stripY));
        return mix(base, vec3(0.95), div);
    }
    vec3 col3 = vec3(0.08, 0.10, 0.13);
    if (hitA.x > 0.0 && (hitA.y == MAT_TORUS || hitA.y == MAT_CAPSULE) && (hit.x < 0.0 || abs(hit.x - hitA.x) > 1.8 * h)) {
        col3 = vec3(1.0, 0.12, 0.44);
    } else if (hit.x > 0.0) {
        vec3 p3 = ro + rd * hit.x;
        float eps3 = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * hit.x, 0.48 * h) : max(0.0005 * hit.x, 1e-4);
        vec3 n3 = calcNormal(p3, eps3);
        float lit3 = 0.35 + 0.65 * max(dot(n3, sunDir), 0.0);
        if (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) {
            float dErr3 = mapAnalytic(p3).x;
            float signFlip = (abs(dErr3) > 0.35 * h) ? 1.0 : 0.0;
            vec3 errTint = (dErr3 >= 0.0)
                ? mix(vec3(0.16, 0.72, 0.66), vec3(1.0, 0.66, 0.14), saturate(dErr3 / max(0.6 * h, 1e-4)))
                : mix(vec3(0.16, 0.72, 0.66), vec3(0.24, 0.48, 1.0), saturate(-dErr3 / max(0.6 * h, 1e-4)));
            col3 = mix(errTint * lit3, vec3(1.0, 0.14, 0.42), 0.7 * signFlip);
        } else {
            vec3 neutral = (hit.y == MAT_PLINTH) ? vec3(0.26, 0.28, 0.31) : vec3(0.13, 0.15, 0.18);
            col3 = neutral * lit3;
        }
    }
    float divTop = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - stripY));
    return mix(col3, vec3(0.95), divTop);
#endif

#if DEBUG_MODE == 5
    bool missedWall = (hitA.x > 0.0 && (hitA.y == MAT_TORUS || hitA.y == MAT_CAPSULE))
                   && (hit.x < 0.0 || abs(hit.x - hitA.x) > 1.8 * h);
    if (missedWall) return vec3(0.06, 0.96, 0.26);
    if (hit.x < 0.0) return vec3(0.08, 0.10, 0.14);
    vec3 p5 = ro + rd * hit.x;
    float eps5 = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * hit.x, 0.48 * h) : max(0.0005 * hit.x, 1e-4);
    vec3 n5 = calcNormal(p5, eps5);
    float lit5 = 0.30 + 0.70 * max(dot(n5, sunDir), 0.0);
    if (hit.y != MAT_TORUS && hit.y != MAT_CAPSULE) {
        vec3 stageCol = (hit.y == MAT_PLINTH) ? vec3(0.22, 0.24, 0.27) : vec3(0.12, 0.14, 0.17);
        return stageCol * lit5;
    }
    float worldErr = abs(mapAnalytic(p5).x);
    // Fixed world-space error scale (0.015 units) matching templates/mesh-sdf-baker.glsl.
    float errNorm = saturate(worldErr / 0.015);
    float thinWarn = (hit.y == MAT_CAPSULE) ? (1.0 - smoothstep(0.6, 1.5, WALL_THICKNESS / h)) : 0.0;
    vec3 base5 = vec3(0.16, 0.18, 0.22) * lit5;
    return clamp(base5 + vec3(0.85 * errNorm, 0.12 * errNorm, 0.78 * thinWarn), 0.0, 1.0);
#endif

    if (hit.x < 0.0) return sky;

    float t = hit.x;
    vec3 p = ro + rd * t;
    float normEps = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * t, 0.48 * h) : max(0.0005 * t, 1e-4);
    vec3 n = calcNormal(p, normEps);
    vec3 v = -rd;

    vec3 albedo;
    float rough, metal;
    material(hit.y, p, t * 2.0 / (iResolution.y * FOCAL), albedo, rough, metal);

#if DEBUG_MODE == 2
    return debugNormal(n);
#endif

    float sha = sampledSoftShadow(p + n * max(0.012, 0.35 * h), sunDir, max(0.02, 0.45 * h), 7.0, 10.0);
    float ao = calcAO(p, n, 0.18);
    vec3 refl = reflect(rd, n);
    vec3 f0 = mix(vec3(0.04), albedo, metal);

    vec3 key = shadePBR(n, v, sunDir, albedo, rough, metal) * sunCol * sha;
    vec3 fill = albedo * (1.0 - metal) * hemisphereLight(n, skyFill, groundFill) * ao;
    vec3 spec = envBRDFApprox(f0, max(dot(n, v), 0.0), rough)
              * mix(groundFill, skyFill * 1.4, smoothstep(-0.2, 0.4, refl.y)) * ao;
    vec3 bounceDir = normalize(vec3(-sunDir.x, 0.15, -sunDir.z));
    vec3 bounce = albedo * (1.0 - metal) * vec3(0.26, 0.22, 0.17) * clamp(dot(n, bounceDir), 0.0, 1.0) * ao;
    if (hit.y == MAT_CAPSULE) {
        bounce += albedo * vec3(0.28, 0.23, 0.16) * (1.0 - ao) * (0.45 + 0.55 * saturate(n.y * 0.5 + 0.5));
    }

#if DEBUG_MODE == 6
    return vec3(luminance(key), luminance(fill + bounce), luminance(spec));
#endif

    vec3 col = key + fill + spec + bounce;
    return mix(col, sky, distanceFog(t, 0.035));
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
