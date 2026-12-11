// Shared constants, art controls, terrain heightfield, and probe path for the grass-contact simulation.
// Bind Buffer A to its own channel 0 and to Image channel 0 (RGBA32F, nearest filtering).

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;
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
float hash13(vec3 p) {
    uvec3 q = uvec3(ivec3(floor(p)));
    return uintToUnit(pcgHash(q.x + pcgHash(q.y + pcgHash(q.z))));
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
vec3 valueNoiseD(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = quinticFade(f), du = quinticFadeDeriv(f);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    float k1 = b - a, k2 = c - a, k3 = a - b - c + d;
    return vec3(a + k1 * u.x + k2 * u.y + k3 * u.x * u.y,
                du * vec2(k1 + k3 * u.y, k2 + k3 * u.x));
}
float valueNoise(vec2 p) { return valueNoiseD(p).x; }
float valueNoise(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = quinticFade(f);
    return mix(mix(mix(hash13(i + vec3(0, 0, 0)), hash13(i + vec3(1, 0, 0)), u.x),
                   mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x), u.y),
               mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x),
                   mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x), u.y), u.z);
}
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
float fbmLod(vec2 p, int octaves, float footprint) {
    int count = clamp(octaves, 0, FBM_MAX_OCTAVES);
    if (count == 0) return 0.0;
    float width = max(footprint, 0.0);
    float sum = 0.0, amplitude = 1.0;
    const mat2 rotation = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < FBM_MAX_OCTAVES; i++) {
        if (i >= count || width >= 0.5) break;
        float keep = 1.0 - smoothstep(0.25, 0.5, width);
        sum += amplitude * keep * gradientNoise(p);
        p = 2.01 * (rotation * p) + vec2(17.13, -3.71);
        amplitude *= 0.5;
        width *= 2.01;
    }
    // Normalize by the requested spectrum so removing detail never boosts the remaining bands.
    return 1.4 * sum / (2.0 * (1.0 - exp2(-float(count))));
}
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
vec2 iSphere(vec3 ro, vec3 rd, vec3 c, float r) {
    vec3 oc = ro - c;
    float b = dot(oc, rd);
    vec3 qc = oc - b * rd;
    float h = r * r - dot(qc, qc);
    if (h < 0.0) return vec2(-1.0);
    h = sqrt(h);
    return vec2(-b - h, -b + h);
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
float wrapDiffuse(vec3 n, vec3 l, float w) {
    return max((dot(n, l) + w) / ((1.0 + w) * (1.0 + w)), 0.0);
}
vec3 hemisphereLight(vec3 n, vec3 skyColor, vec3 groundColor) {
    return mix(groundColor, skyColor, 0.5 + 0.5 * n.y);
}
float translucency(vec3 n, vec3 v, vec3 l, float distortion, float power, float thickness) {
    vec3 h = normalize(l + n * distortion);
    return pow(clamp(dot(v, -h), 0.0, 1.0), power) * (1.0 - thickness);
}

// ---- shader-skills library: foliage ----
float foliageSpringHarmonic(float phase, float n) {
    float ratio = n / 3.35;
    float realPart = 1.0 - ratio * ratio;
    float loss = 2.0 * 0.24 * ratio;
    return (realPart * cos(n * phase) + loss * sin(n * phase))
         / (realPart * realPart + loss * loss);
}
mat3 foliageWindFrame(vec3 axis, vec3 bendDir) {
    float axisLen = length(axis);
    vec3 z = axisLen > 1e-6 ? axis / axisLen : vec3(0.0, 0.0, 1.0);
    vec3 y = bendDir - z * dot(bendDir, z);
    float bendLen2 = dot(bendDir, bendDir);
    if (dot(y, y) <= 1e-10 * max(bendLen2, 1e-10)) {
        vec3 ref = abs(z.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
        y = ref - z * dot(ref, z);
    }
    y = normalize(y);
    return mat3(cross(y, z), y, z);
}
vec3 foliageWindGust(float seconds, float period, float intensity, float flutterPhase) {
    float strength = clamp(intensity, 0.0, 1.0);
    if (strength <= 0.0 || period <= 0.0) return vec3(0.0);
    float phase = TAU * (mod(seconds, period) / period);
    float gust = 0.5 - 0.5 * cos(phase);
    gust *= gust;
    gust *= gust;
    float bend = (35.0 - 56.0 * foliageSpringHarmonic(phase, 1.0)
                + 28.0 * foliageSpringHarmonic(phase, 2.0)
                - 8.0 * foliageSpringHarmonic(phase, 3.0)
                + foliageSpringHarmonic(phase, 4.0)) / 128.0;
    float load = strength * gust;
    float flutter = smoothstep(0.18, 0.76, load);
    return vec3(strength * bend,
                0.16 * load + 0.43 * flutter * sin(8.0 * phase + flutterPhase - 0.55),
                flutter * sin(8.0 * phase + flutterPhase - 1.18));
}
vec4 foliageCombineWindContact(vec2 windBendXZ, float windRoll, vec2 contactDispXZ, float contactWeight) {
    float w = clamp(contactWeight, 0.0, 1.0);
    vec2 totalXZ = windBendXZ * (1.0 - 0.75 * w) + contactDispXZ;
    float roll = windRoll * (1.0 - 0.80 * w);
    return vec4(totalXZ, roll, w);
}
vec3 foliageDeformPoint(vec3 point, vec3 anchor, mat3 frame, float span, vec2 pose, float flatten) {
    float scaleZ = 1.0 - 0.42 * clamp(flatten, 0.0, 1.0);
    if (span <= 0.0 || (all(equal(pose, vec2(0.0))) && scaleZ == 1.0)) return point;
    vec3 p = transpose(frame) * (point - anchor);
    if (p.z <= 0.0) return point;
    float s = smoothstep(0.0, span, p.z);
    if (pose.y != 0.0) p.xy = rot2(pose.y * s) * p.xy;
    p.xy += vec2(0.0, pose.x * s);
    p.z *= scaleZ;
    return anchor + frame * p;
}
vec3 foliageDeformNormal(vec3 point, vec3 normal, vec3 anchor, mat3 frame, float span, vec2 pose, float flatten) {
    float scaleZ = 1.0 - 0.42 * clamp(flatten, 0.0, 1.0);
    if (span <= 0.0 || (all(equal(pose, vec2(0.0))) && scaleZ == 1.0)) return normal;
    vec3 p = transpose(frame) * (point - anchor);
    if (p.z <= 0.0) return normal;
    float u = clamp(p.z / span, 0.0, 1.0);
    float slope = 6.0 * u * (1.0 - u) / span;
    float angle = pose.y * smoothstep(0.0, span, p.z);
    vec2 radial = pose.y != 0.0 ? rot2(angle) * p.xy : p.xy;
    vec2 shear = slope * (pose.y * vec2(-radial.y, radial.x) + vec2(0.0, pose.x));
    vec3 n = transpose(frame) * normal;
    if (pose.y != 0.0) n.xy = rot2(angle) * n.xy;
    n.z = (n.z - dot(n.xy, shear)) / scaleZ;
    return normalize(frame * n);
}
ivec2 foliageToroidalTexel(ivec2 cell, ivec2 dim) {
    ivec2 safeDim = max(dim, ivec2(1));
    ivec2 q = ivec2(floor(vec2(cell) / vec2(safeDim)));
    ivec2 r = cell - q * safeDim;
    if (r.x < 0) r.x += safeDim.x;
    if (r.x >= safeDim.x) r.x -= safeDim.x;
    if (r.y < 0) r.y += safeDim.y;
    if (r.y >= safeDim.y) r.y -= safeDim.y;
    return r;
}
bool foliageCellInWindow(ivec2 worldCell, ivec2 originCell, ivec2 dim) {
    return all(greaterThanEqual(worldCell, originCell))
        && all(lessThan(worldCell, originCell + dim));
}
vec3 foliageSampleContact(sampler2D field, vec2 worldXZ, ivec2 originCell, float cellSize, ivec2 dim) {
    vec2 gridCoord = worldXZ / max(cellSize, 1e-5) - 0.5;
    vec2 local = gridCoord - vec2(originCell);
    vec2 fdim = vec2(dim);
    vec2 edge = smoothstep(vec2(0.0), vec2(1.5), local)
              * (1.0 - smoothstep(fdim - 2.5, fdim - 1.0, local));
    float windowMask = edge.x * edge.y;
    if (windowMask <= 0.0) return vec3(0.0);
    vec2 baseF = floor(gridCoord);
    vec2 f = gridCoord - baseF;
    ivec2 c00 = ivec2(baseF);
    vec3 s00 = foliageCellInWindow(c00, originCell, dim)
             ? texelFetch(field, foliageToroidalTexel(c00, dim), 0).rgb : vec3(0.0);
    vec3 s10 = foliageCellInWindow(c00 + ivec2(1, 0), originCell, dim)
             ? texelFetch(field, foliageToroidalTexel(c00 + ivec2(1, 0), dim), 0).rgb : vec3(0.0);
    vec3 s01 = foliageCellInWindow(c00 + ivec2(0, 1), originCell, dim)
             ? texelFetch(field, foliageToroidalTexel(c00 + ivec2(0, 1), dim), 0).rgb : vec3(0.0);
    vec3 s11 = foliageCellInWindow(c00 + ivec2(1, 1), originCell, dim)
             ? texelFetch(field, foliageToroidalTexel(c00 + ivec2(1, 1), dim), 0).rgb : vec3(0.0);
    return mix(mix(s00, s10, f.x), mix(s01, s11, f.x), f.y) * windowMask;
}
vec3 foliageCoverNormal(vec3 groundNormal, vec2 totalDispXZ, float contactWeight, float tiltStrength) {
    float scale = max(tiltStrength, 0.0) * (0.45 + 0.55 * clamp(contactWeight, 0.0, 1.0));
    vec3 tilted = groundNormal + vec3(totalDispXZ.x, 0.0, totalDispXZ.y) * scale;
    float len = length(tilted);
    return len > 1e-6 ? tilted / len : vec3(0.0, 1.0, 0.0);
}
float foliageCoverAO(float contactWeight, float minAO) {
    float floorAO = clamp(minAO, 0.0, 1.0);
    return mix(1.0, floorAO, clamp(contactWeight, 0.0, 1.0));
}

// ---- shader-skills library: color ----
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

// ---- shader-skills library: post ----
vec3 ditherTPDF(vec2 fragCoord, int frame) {
    vec2 r = hash22(vec2(floor(fragCoord) + 7919.0 * float(frame % 1024)));
    return vec3((r.x + r.y - 1.0) / 255.0);
}

// ---- shader-skills library: debug ----
vec3 debugNormal(vec3 n) { return 0.5 + 0.5 * n; }

// ---- shader ----
const float PROBE_MODE = 0.0;      // 0 = scripted LOD-crossing path, 1 = manual (PROBE_X, PROBE_Z)
const float PROBE_X = 0.0;
const float PROBE_Z = 6.0;
const float WIND_STRENGTH = 0.65;
const float SUN_AZIMUTH = 0.75;
const float SUN_ELEVATION = 0.42;
const float CAM_YAW = 0.0;
const float CAM_PITCH = 0.24;
const float CAM_DIST = 6.0;
const float LOD_BOUNDARY = 9.5;

const int   CONTACT_RES = 128;
const float CONTACT_CELL_SIZE = 0.25;
const float CONTACT_FIXED_DT = 1.0 / 60.0;
const float CONTACT_OMEGA = 2.5;
const float CONTACT_WEIGHT_DECAY = 0.85;
const float CONTACT_MAX_DISP = 0.62;
const float CONTACT_MAX_SPEED = 6.0;
const float PROBE_RADIUS = 0.42;
const float CONTACT_RADIUS = 0.96;

float grassTerrainHeight(vec2 xz) {
    float hill = 0.24 * sin(0.17 * xz.x + 0.30) * cos(0.15 * xz.y - 0.20);
    float undulation = 0.16 * (valueNoise(xz * 0.14) - 0.5);
    return hill + undulation;
}

vec3 grassTerrainNormal(vec2 xz) {
    float e = 0.06;
    float hx = grassTerrainHeight(xz + vec2(e, 0.0)) - grassTerrainHeight(xz - vec2(e, 0.0));
    float hz = grassTerrainHeight(xz + vec2(0.0, e)) - grassTerrainHeight(xz - vec2(0.0, e));
    return normalize(vec3(-hx, 2.0 * e, -hz));
}

vec2 grassScriptedProbe(float simTime) {
    float angle = TAU * simTime / 7.0;
    return vec2(3.2 * sin(angle), 9.5 - 5.5 * cos(angle));
}

vec2 grassProbeXZ(float simTime) {
    vec2 scripted = grassScriptedProbe(simTime);
    vec2 manual = vec2(PROBE_X, PROBE_Z);
    return mix(scripted, manual, step(0.5, PROBE_MODE));
}

ivec2 grassGridOrigin(vec2 focusXZ, ivec2 gridDim) {
    return ivec2(floor(focusXZ / CONTACT_CELL_SIZE)) - gridDim / 2;
}

// Image: near individual bent grass blades + far ground cover reading the same toroidal contact field.
#define DEBUG_MODE 0 // 0 final | 2 normals | 3 LOD & contact mask | 5 contact field | 6 lighting & AO

const float BLADE_CELL = 0.44;
const float BLADE_MAX_H = 0.48;
const float TERRAIN_MAX_Y = 0.40;

vec2 grassWindVector(vec2 worldXZ, float simTime) {
    vec2 dir = normalize(vec2(0.86, 0.51));
    vec3 g0 = foliageWindGust(simTime + dot(worldXZ, -dir) * 0.18, 4.8, clamp(WIND_STRENGTH, 0.0, 1.8) * 0.55, 0.0);
    float swirl = gradientNoise(worldXZ * 0.22 - dir * simTime * 0.45);
    vec2 perp = vec2(-dir.y, dir.x);
    return (dir * g0.x + perp * (0.14 * swirl * WIND_STRENGTH)) * 0.36;
}

float sphereShadow(vec3 p, vec3 l, vec3 center, float radius) {
    vec3 oc = p - center;
    float b = dot(oc, l);
    if (b > 0.0) return 1.0;
    vec3 closest = oc - l * b;
    float d = length(closest) - radius;
    return smoothstep(-0.06, 0.24, d);
}

vec3 pushOutOfProbe(vec3 pt, vec3 probeCenter, float collarR, vec2 fallbackDir) {
    vec3 d = pt - probeCenter;
    float dist = length(d);
    if (dist >= collarR) return pt;
    float hLen = length(d.xz);
    vec2 dirXZ = hLen > 1e-4 ? d.xz / hLen : fallbackDir;
    vec3 outDir = normalize(vec3(dirXZ.x, min(d.y / max(collarR, 1e-4), -0.08), dirXZ.y));
    return probeCenter + outDir * collarR;
}

// Intersect ray (ro, rd) with one quad segment [A, B] of width direction `side` and half-widths (wA, wB).
// [vMin, vMax] allows a small overlap at interior bend joints to eliminate hairline slit gaps.
vec3 intersectBladeQuad(vec3 ro, vec3 rd, vec3 A, vec3 B, vec3 side, float wA, float wB, float vMin, float vMax) {
    vec3 ab = B - A;
    vec3 n = cross(ab, side);
    float denom = dot(rd, n);
    if (abs(denom) < 1e-6) return vec3(-1.0);
    float t = dot(A - ro, n) / denom;
    if (t <= 0.01) return vec3(-1.0);
    vec3 rel = (ro + rd * t) - A;
    float ab2 = max(dot(ab, ab), 1e-7);
    float v = dot(rel, ab) / ab2;
    if (v < vMin || v > vMax) return vec3(-1.0);
    float vc = clamp(v, 0.0, 1.0);
    float u = dot(rel, side);
    float hw = mix(wA, wB, vc);
    if (abs(u) > hw) return vec3(-1.0);
    return vec3(t, u / max(hw, 1e-5), vc);
}

// Trace curved grass blades inside 2D DDA cells over [tStart, tEnd].
bool traceNearBlades(vec3 ro, vec3 rd, float tStart, float tEnd, float simTime,
                     ivec2 originCell, ivec2 gridDim, float lodStart, float lodEnd, vec3 probeCenter,
                     out vec4 hitInfo, out vec3 hitNormal, out vec2 bladeDisp) {
    hitInfo = vec4(1e9, 0.0, 0.0, 0.0);
    hitNormal = vec3(0.0, 1.0, 0.0);
    bladeDisp = vec2(0.0);
    if (tEnd <= tStart) return false;

    vec2 pStart = ro.xz + rd.xz * tStart;
    vec2 rDir = rd.xz;
    vec2 invDir = vec2(abs(rDir.x) > 1e-6 ? 1.0 / rDir.x : 1e6,
                       abs(rDir.y) > 1e-6 ? 1.0 / rDir.y : 1e6);
    ivec2 stepDir = ivec2(rDir.x >= 0.0 ? 1 : -1, rDir.y >= 0.0 ? 1 : -1);
    ivec2 cell = ivec2(floor(pStart / BLADE_CELL));

    vec2 nextBoundary = (vec2(cell) + vec2(stepDir.x > 0 ? 1.0 : 0.0, stepDir.y > 0 ? 1.0 : 0.0)) * BLADE_CELL;
    vec2 tMax = tStart + (nextBoundary - pStart) * invDir;
    vec2 tDelta = abs(invDir) * BLADE_CELL;

    float bestT = tEnd;
    bool hit = false;
    float tCurr = tStart;
    float collarR = PROBE_RADIUS + 0.10;
    float xzLen2 = max(dot(rd.xz, rd.xz), 1e-6);
    float yCellSpan = abs(rd.y) * BLADE_CELL * inversesqrt(xzLen2);
    ivec2 prevBase = ivec2(999999);

    for (int stepIdx = 0; stepIdx < 36; stepIdx++) {
        if (tCurr >= bestT || tCurr >= lodEnd) break;
        float tNext = min(min(tMax.x, tMax.y), tEnd);
        float tMid = 0.5 * (tCurr + tNext);
        vec2 pm = ro.xz + rd.xz * tMid;
        float cellMidY = grassTerrainHeight(pm);
        float yRayMin = min(ro.y + rd.y * tCurr, ro.y + rd.y * tNext);
        if (yRayMin <= cellMidY + BLADE_MAX_H + 0.14) {
            ivec2 base = ivec2(floor(pm / BLADE_CELL - 0.5));
            for (int oz = 0; oz < 2; oz++) {
                for (int ox = 0; ox < 2; ox++) {
                    ivec2 c = base + ivec2(ox, oz);
                    if (c.x >= prevBase.x && c.x <= prevBase.x + 1 && c.y >= prevBase.y && c.y <= prevBase.y + 1) continue;
                    vec2 cellCenter = (vec2(c) + 0.5) * BLADE_CELL;
                    float cellDist = length(cellCenter - ro.xz);
                    if (cellDist > lodEnd + 0.6) continue;

                    float lodFade = 1.0 - smoothstep(lodStart, lodEnd, cellDist);
                    if (lodFade <= 0.01) continue;

                    float cellY = grassTerrainHeight(cellCenter);
                    float tAtCell = dot(cellCenter - ro.xz, rd.xz) / xzLen2;
                    float yAtCell = ro.y + rd.y * max(tAtCell, 0.0);
                    if (yAtCell - yCellSpan > cellY + BLADE_MAX_H + 0.08) continue;
                    vec3 cellContact = foliageSampleContact(iChannel0, cellCenter, originCell, CONTACT_CELL_SIZE, gridDim);
                    bool nearProbe = length(cellCenter - probeCenter.xz) < PROBE_RADIUS + 1.05;
                    vec2 windXZ = grassWindVector(cellCenter, simTime);
                    int segCount = cellDist < 5.6 ? 2 : 1;

                    for (int b = 0; b < 4; b++) {
                        vec3 h = hash33(vec3(vec2(c), float(b) * 13.7 + 1.1));
                        float bladeKeep = smoothstep(0.0, 0.35, lodFade - 0.42 * float(b) / 4.0);
                        if (bladeKeep <= 0.01) continue;

                        vec2 rootXZ = (vec2(c) + 0.08 + 0.84 * h.xy) * BLADE_CELL;
                        vec3 root = vec3(rootXZ.x, cellY - 0.055, rootXZ.y);
                        float span = mix(0.28, BLADE_MAX_H + 0.03, h.z) * mix(0.60, 1.0, bladeKeep);
                        vec3 contact = cellContact;

                        float yaw = TAU * h.z;
                        vec2 facing = vec2(cos(yaw), sin(yaw));
                        vec2 sideXZ = vec2(-facing.y, facing.x);

                        float bladeFlutter = 0.09 * sin(simTime * 3.8 + yaw * 2.0) * (1.0 - 0.85 * contact.z);
                        vec2 localWind = windXZ * mix(0.75, 1.25, h.x) + facing * bladeFlutter;
                        vec4 pose4 = foliageCombineWindContact(localWind, 0.0, contact.xy, contact.z);
                        if (nearProbe) {
                            float dpRoot = length(rootXZ - probeCenter.xz);
                            float collarWeight = 1.0 - smoothstep(PROBE_RADIUS * 0.8, collarR + 0.35, dpRoot);
                            pose4.w = max(pose4.w, collarWeight * 0.9);
                        }
                        vec2 dispXZ = pose4.xy + facing * (0.24 * span);
                        mat3 frame = foliageWindFrame(vec3(0.0, 1.0, 0.0), vec3(dispXZ.x, 0.0, dispXZ.y));
                        vec2 pose = vec2(length(dispXZ), 0.0);

                        vec3 p0 = root;
                        vec3 p2 = foliageDeformPoint(root + vec3(0.0, span, 0.0), root, frame, span, pose, pose4.w);
                        if (nearProbe) {
                            vec2 pAway = length(rootXZ - probeCenter.xz) > 1e-4
                                       ? normalize(rootXZ - probeCenter.xz) : facing;
                            p2 = pushOutOfProbe(p2, probeCenter, collarR, pAway);
                        }
                        vec3 side = normalize(vec3(sideXZ.x, 0.0, sideXZ.y));
                        float baseW = 0.023 * mix(0.85, 1.22, h.y) * mix(0.55, 1.0, bladeKeep);

                        if (segCount == 1) {
                            vec3 q = intersectBladeQuad(ro, rd, p0, p2, side, baseW, 0.05 * baseW, 0.0, 1.0);
                            if (q.x > 0.0 && q.x < bestT) {
                                bestT = q.x;
                                hit = true;
                                float hFrac = q.z;
                                vec3 restN = normalize(vec3(facing.x * 0.45, 0.82, facing.y * 0.45) + side * (q.y * 0.36));
                                vec3 defN = foliageDeformNormal(root + vec3(0.0, hFrac * span, 0.0),
                                                                restN, root, frame, span, pose, pose4.w);
                                if (dot(defN, rd) > 0.0) defN = normalize(vec3(-defN.x, max(defN.y, 0.35), -defN.z));
                                hitNormal = defN;
                                hitInfo = vec4(bestT, hFrac, contact.z, q.y * 0.5 + 0.5 * h.z);
                                bladeDisp = contact.xy;
                            }
                        } else {
                            vec3 p1 = foliageDeformPoint(root + vec3(0.0, 0.48 * span, 0.0), root, frame, span, pose, pose4.w);
                            if (nearProbe) {
                                vec2 pAway = length(rootXZ - probeCenter.xz) > 1e-4
                                           ? normalize(rootXZ - probeCenter.xz) : facing;
                                p1 = pushOutOfProbe(p1, probeCenter, collarR, pAway);
                            }
                            for (int seg = 0; seg < 2; seg++) {
                                vec3 A = (seg == 0) ? p0 : p1;
                                vec3 B = (seg == 0) ? p1 : p2;
                                float wA = (seg == 0) ? baseW : 0.62 * baseW;
                                float wB = (seg == 0) ? 0.62 * baseW : 0.05 * baseW;
                                float vMin = (seg == 0) ? 0.0 : -0.04;
                                float vMax = (seg == 0) ? 1.04 : 1.0;
                                vec3 q = intersectBladeQuad(ro, rd, A, B, side, wA, wB, vMin, vMax);
                                if (q.x > 0.0 && q.x < bestT) {
                                    bestT = q.x;
                                    hit = true;
                                    float hFrac = (seg == 0) ? 0.48 * q.z : mix(0.48, 1.0, q.z);
                                    vec3 restN = normalize(vec3(facing.x * 0.45, 0.82, facing.y * 0.45) + side * (q.y * 0.36));
                                    vec3 defN = foliageDeformNormal(root + vec3(0.0, hFrac * span, 0.0),
                                                                    restN, root, frame, span, pose, pose4.w);
                                    if (dot(defN, rd) > 0.0) defN = normalize(vec3(-defN.x, max(defN.y, 0.35), -defN.z));
                                    hitNormal = defN;
                                    hitInfo = vec4(bestT, hFrac, contact.z, q.y * 0.5 + 0.5 * h.z);
                                    bladeDisp = contact.xy;
                                }
                            }
                        }
                    }
                }
            }
            prevBase = base;
        }

        if (tMax.x < tMax.y) {
            tCurr = tMax.x;
            tMax.x += tDelta.x;
            cell.x += stepDir.x;
        } else {
            tCurr = tMax.y;
            tMax.y += tDelta.y;
            cell.y += stepDir.y;
        }
    }
    return hit;
}

float traceGround(vec3 ro, vec3 rd, float tMax) {
    float t = 0.02;
    if (ro.y > TERRAIN_MAX_Y + 0.02) {
        if (rd.y >= 0.0) return -1.0;
        t = max(t, (TERRAIN_MAX_Y - ro.y) / rd.y);
    }
    if (t > tMax) return -1.0;
    float prevT = t;
    for (int i = 0; i < 42; i++) {
        float dt = clamp(0.18 + 0.055 * t, 0.18, 2.2);
        t += dt;
        if (t > tMax) break;
        float h = (ro.y + rd.y * t) - grassTerrainHeight(ro.xz + rd.xz * t);
        if (h <= 0.0) {
            float lo = prevT, hi = t;
            for (int j = 0; j < 5; j++) {
                float mid = 0.5 * (lo + hi);
                float hm = (ro.y + rd.y * mid) - grassTerrainHeight(ro.xz + rd.xz * mid);
                if (hm > 0.0) lo = mid; else hi = mid;
            }
            return 0.5 * (lo + hi);
        }
        prevT = t;
    }
    return -1.0;
}

vec3 shadeSky(vec3 rd, vec3 sunDir) {
    float up = clamp(rd.y, 0.0, 1.0);
    vec3 sky = mix(vec3(0.58, 0.71, 0.83), vec3(0.14, 0.30, 0.58), pow(up, 0.55));
    sky += vec3(0.45, 0.34, 0.22) * pow(1.0 - up, 5.0);
    float sunCos = max(dot(rd, sunDir), 0.0);
    sky += vec3(1.6, 1.15, 0.72) * pow(sunCos, 64.0) * 0.45;
    sky += vec3(4.5, 3.6, 2.4) * smoothstep(0.9992, 0.99985, sunCos);
    return sky;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 size = textureSize(iChannel0, 0);
    ivec2 gridDim = min(max(size - ivec2(0, 1), ivec2(1)), ivec2(CONTACT_RES));
    vec4 meta0 = texelFetch(iChannel0, ivec2(0, gridDim.y), 0);
    vec4 meta1 = texelFetch(iChannel0, ivec2(1, gridDim.y), 0);
    ivec2 originCell = ivec2(floor(meta0.xy + 0.5));
    float simTime = meta1.z;

    vec2 probeXZ = grassProbeXZ(simTime);
    vec3 probeCenter = vec3(probeXZ.x, grassTerrainHeight(probeXZ) + PROBE_RADIUS * 0.88, probeXZ.y);

    vec2 anchorXZ = mix(vec2(0.0, 7.6), probeXZ, step(0.5, PROBE_MODE));
    vec3 ta = vec3(anchorXZ.x, grassTerrainHeight(anchorXZ) + 0.25, anchorXZ.y);
    float cp = cos(clamp(CAM_PITCH, 0.04, 1.1));
    float sp = sin(clamp(CAM_PITCH, 0.04, 1.1));
    vec3 camOffset = vec3(sin(CAM_YAW) * cp, sp, -cos(CAM_YAW) * cp) * clamp(CAM_DIST, 1.5, 25.0);
    vec3 ro = ta + camOffset;
    float minCamY = grassTerrainHeight(ro.xz) + 0.55;
    if (ro.y < minCamY) ro.y = minCamY;

    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 rd = cameraRay(cam, uv, 1.75);

    vec3 sunDir = normalize(vec3(
        cos(SUN_ELEVATION) * sin(SUN_AZIMUTH),
        sin(SUN_ELEVATION),
        cos(SUN_ELEVATION) * cos(SUN_AZIMUTH)
    ));
    vec3 sunColor = vec3(2.85, 2.38, 1.82);
    vec3 skyFill = vec3(0.42, 0.58, 0.78);

    float lodStart = max(LOD_BOUNDARY - 2.4, 0.5);
    float lodEnd = max(LOD_BOUNDARY + 2.4, lodStart + 1.0);

    vec2 hitProbe = iSphere(ro, rd, probeCenter, PROBE_RADIUS);
    float tGround = traceGround(ro, rd, 85.0);

    if (tGround < 0.0 && hitProbe.x < 0.0) {
        vec3 sky = shadeSky(rd, sunDir);
#if DEBUG_MODE == 2
        sky = debugNormal(vec3(0.0, 1.0, 0.0));
#elif DEBUG_MODE == 3 || DEBUG_MODE == 5 || DEBUG_MODE == 6
        sky = vec3(0.04, 0.05, 0.07);
#endif
        fragColor = vec4(linearToSrgb(tonemapAgX(sky)), 1.0);
        return;
    }

    float maxSurfaceT = tGround > 0.0 ? tGround : 85.0;
    if (hitProbe.x > 0.0 && hitProbe.x < maxSurfaceT) maxSurfaceT = hitProbe.x;

    float tSlabEnter = 0.02;
    if (ro.y > TERRAIN_MAX_Y + BLADE_MAX_H) {
        tSlabEnter = rd.y < -1e-4 ? max(0.02, (TERRAIN_MAX_Y + BLADE_MAX_H - ro.y) / rd.y) : 1e9;
    }
    vec4 bladeHit;
    vec3 bladeNormal;
    vec2 bladeDisp;
    bool hitBlade = false;
    if (tSlabEnter < min(maxSurfaceT, lodEnd)) {
        hitBlade = traceNearBlades(ro, rd, tSlabEnter, min(maxSurfaceT, lodEnd), simTime,
                                   originCell, gridDim, lodStart, lodEnd, probeCenter,
                                   bladeHit, bladeNormal, bladeDisp);
    }

    vec3 col = vec3(0.0);
    vec3 outNormal = vec3(0.0, 1.0, 0.0);
    vec3 outKey = vec3(0.0), outFill = vec3(0.0);
    float outAO = 1.0;
    float nearMask = 0.0, coverMask = 0.0, contactVis = 0.0;
    vec3 contactDiag = vec3(0.5, 0.5, 0.0);

    if (hitProbe.x > 0.0 && (!hitBlade || hitProbe.x < bladeHit.x) && (tGround < 0.0 || hitProbe.x < tGround)) {
        vec3 p = ro + rd * hitProbe.x;
        vec3 n = normalize(p - probeCenter);
        // Subtle brushed bronze/stone sphere grain + basal collar occlusion near grass
        float grain = fbm(vec2(atan(n.z, n.x) * 4.5, n.y * 10.0), 3);
        vec3 nBrush = normalize(n + vec3(0.0, 0.04 * (grain - 0.5), 0.0));
        outNormal = nBrush;
        float NoL = max(dot(nBrush, sunDir), 0.0);
        float grassCollarAO = mix(0.55, 1.0, smoothstep(-0.85, 0.10, n.y));
        vec3 albedo = mix(vec3(0.36, 0.29, 0.21), vec3(0.54, 0.41, 0.25), 0.5 + 0.5 * grain);
        vec3 spec = specularGGX(nBrush, -rd, sunDir, mix(0.34, 0.24, 0.5 + 0.5 * grain), vec3(0.75, 0.60, 0.38));
        vec3 key = (albedo * NoL + spec) * sunColor * grassCollarAO;
        vec3 fill = albedo * hemisphereLight(nBrush, skyFill, vec3(0.08, 0.13, 0.04)) * 0.78 * grassCollarAO;
        col = key + fill;
        outKey = key; outFill = fill; outAO = grassCollarAO;
    } else {
        vec3 groundCol = shadeSky(rd, sunDir);
        vec3 nCover = vec3(0.0, 1.0, 0.0);
        vec3 keyG = groundCol;
        vec3 fillG = vec3(0.0);
        float coverAO = 1.0;

        if (tGround > 0.0) {
            vec3 pg = ro + rd * tGround;
            vec3 nGround = grassTerrainNormal(pg.xz);
            vec3 contactG = foliageSampleContact(iChannel0, pg.xz, originCell, CONTACT_CELL_SIZE, gridDim);
            vec2 windG = grassWindVector(pg.xz, simTime);
            vec4 poseG = foliageCombineWindContact(windG, 0.0, contactG.xy, contactG.z);

            float footprint = (2.0 * tGround / (iResolution.y * 1.75)) / max(abs(dot(nGround, rd)), 0.06);
            float tuftNoise = fbmLod(pg.xz * 3.2, 3, footprint * 3.2);
            // World-anchored anisotropic turf streaks (no rotating-frame UV swirls) + dry thatch flecks
            vec2 strandDir = length(poseG.xy) > 1e-4 ? normalize(poseG.xy) : normalize(vec2(0.86, 0.51));
            vec2 strandPerp = vec2(-strandDir.y, strandDir.x);
            vec2 turfUV = mat2(0.86, -0.51, 0.51, 0.86) * (pg.xz - poseG.xy * 0.45) * vec2(18.0, 6.5);
            float fineTurf = fbmLod(turfUV, 3, footprint * 14.0);
            float microClump = fbmLod(turfUV * 1.8 + vec2(3.7, 1.9), 2, footprint * 26.0);
            float thatch = smoothstep(0.28, 0.72, fbmLod(pg.xz * 8.5 + vec2(5.1, 2.3), 2, footprint * 8.5));
            float lodBlend = smoothstep(lodStart, lodEnd, tGround);

            // Basal turf pocket AO & probe contact shadow collar on ground
            float pocketAO = mix(0.64, 1.04, smoothstep(-0.45, 0.45, fineTurf));
            float probeCollarAO = 1.0 - 0.58 * exp(-3.5 * max(length(pg.xz - probeCenter.xz) - PROBE_RADIUS * 0.65, 0.0));

            vec3 turfNormal = normalize(nGround + vec3(strandPerp.x, 0.0, strandPerp.y) * (0.28 * microClump)
                                                + vec3(strandDir.x, 0.0, strandDir.y) * (0.14 * fineTurf));
            nCover = foliageCoverNormal(turfNormal, poseG.xy, contactG.z, 2.75);
            coverAO = foliageCoverAO(contactG.z, 0.38) * pocketAO * probeCollarAO * mix(0.76, 0.85, lodBlend);
            float probeShaG = sphereShadow(pg, sunDir, probeCenter, PROBE_RADIUS);

            vec3 lushCover = mix(vec3(0.056, 0.130, 0.030), vec3(0.145, 0.222, 0.052), 0.5 + 0.5 * tuftNoise);
            lushCover = mix(lushCover, vec3(0.155, 0.165, 0.052), 0.28 * thatch);
            vec3 crushedSoil = vec3(0.095, 0.102, 0.034);
            vec3 coverAlbedo = mix(lushCover, crushedSoil, 0.48 * contactG.z);

            float sheenAlign = max(dot(normalize(vec3(strandDir.x, 0.22, strandDir.y)), sunDir), 0.0);
            float grazingSheen = pow(max(1.0 - max(dot(nCover, -rd), 0.0), 0.0), 2.1);
            float rimWake = smoothstep(0.06, 0.42, length(contactG.xy)) * (1.0 - 0.45 * contactG.z);
            float wrapNoL = wrapDiffuse(nCover, sunDir, 0.36);

            keyG = coverAlbedo * sunColor * (wrapNoL + (0.30 + 0.34 * rimWake) * sheenAlign * grazingSheen) * probeShaG * coverAO;
            fillG = coverAlbedo * hemisphereLight(nCover, skyFill, vec3(0.05, 0.07, 0.02)) * coverAO * 0.88;
            groundCol = keyG + fillG;

            outNormal = nCover;
            outKey = keyG; outFill = fillG; outAO = coverAO;
            coverMask = lodBlend;
            contactVis = contactG.z;
            contactDiag = vec3(clamp(0.5 + 0.5 * contactG.xy / CONTACT_MAX_DISP, 0.0, 1.0), contactG.z);
        }

        if (hitBlade) {
            vec3 pb = ro + rd * bladeHit.x;
            float hFrac = bladeHit.y;
            float cWeight = bladeHit.z;
            float seed = bladeHit.w;
            float bladeLOD = smoothstep(lodStart, lodEnd, bladeHit.x);

            float probeShaB = sphereShadow(pb, sunDir, probeCenter, PROBE_RADIUS);
            // Smooth basal root shading without dark-notch discontinuity against understory
            float rootShadow = mix(0.46, 1.04, pow(hFrac, 0.55));
            float bladeAO = rootShadow * mix(1.0, 0.42, cWeight);

            vec3 rootCol = vec3(0.058, 0.128, 0.030);
            vec3 tipCol = mix(vec3(0.142, 0.226, 0.050), vec3(0.218, 0.260, 0.062), fract(seed * 2.0));
            vec3 bladeAlbedo = mix(rootCol, tipCol, hFrac);
            bladeAlbedo = mix(bladeAlbedo, vec3(0.098, 0.105, 0.034), 0.42 * cWeight);

            float wrapB = wrapDiffuse(bladeNormal, sunDir, 0.55);
            float trans = translucency(bladeNormal, -rd, sunDir, 0.38, 2.4, 0.20) * mix(0.45, 1.0, hFrac);
            vec3 keyB = bladeAlbedo * sunColor * (wrapB + 0.72 * trans) * probeShaB * bladeAO;
            vec3 fillB = bladeAlbedo * hemisphereLight(bladeNormal, skyFill, vec3(0.06, 0.08, 0.025)) * bladeAO * 0.90;
            vec3 bladeCol = keyB + fillB;

            col = mix(bladeCol, groundCol, bladeLOD);
            outNormal = normalize(mix(bladeNormal, nCover, bladeLOD));
            outKey = mix(keyB, keyG, bladeLOD);
            outFill = mix(fillB, fillG, bladeLOD);
            outAO = mix(bladeAO, coverAO, bladeLOD);
            nearMask = 1.0 - bladeLOD;
            coverMask = bladeLOD;
            contactVis = mix(cWeight, contactVis, bladeLOD);
            contactDiag = mix(vec3(clamp(0.5 + 0.5 * bladeDisp / CONTACT_MAX_DISP, 0.0, 1.0), cWeight),
                              contactDiag, bladeLOD);
        } else {
            col = groundCol;
        }

        float fogT = 1.0 - exp(-0.012 * max(maxSurfaceT - 4.0, 0.0));
        vec3 fogSky = shadeSky(normalize(vec3(rd.x, max(rd.y, 0.02), rd.z)), sunDir);
        col = mix(col, fogSky, clamp(fogT, 0.0, 0.85));
    }

#if DEBUG_MODE == 2
    col = debugNormal(outNormal);
    fragColor = vec4(col, 1.0);
    return;
#elif DEBUG_MODE == 3
    fragColor = vec4(nearMask, coverMask, contactVis, 1.0);
    return;
#elif DEBUG_MODE == 5
    fragColor = vec4(contactDiag, 1.0);
    return;
#elif DEBUG_MODE == 6
    fragColor = vec4(luminance(outKey), luminance(outFill), outAO, 1.0);
    return;
#endif

    fragColor = vec4(linearToSrgb(tonemapAgX(col * 1.15)) + ditherTPDF(fragCoord, iFrame), 1.0);
}
