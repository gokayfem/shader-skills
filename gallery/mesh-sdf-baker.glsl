// Mesh-to-distance-field baking study with an error budget:
// Compares a trilinearly sampled 3D SDF grid (closed torus + hollow thin-walled seed capsule) against exact
// analytic SDFs, alongside an exact closed oriented triangle-mesh calibration octahedron (udTriangle +
// triangleSolidAngle generalized winding number). Supports conservative stepping with zero-crossing bisection
// refinement vs naive sphere tracing, cutaway inspection, and world-space error / missed-wall diagnostics.
// Paste-ready version: python3 scripts/glsl_tools.py bundle templates/mesh-sdf-baker.glsl -o scene.glsl
// @render time=0.0
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=5

#define DEBUG_MODE 0   // 0 final | 1 distance slice | 2 normals | 3 analytic vs sampled & sign | 4 steps | 5 world error & missed wall | 6 lighting terms
#define AA 1           // samples per pixel (4 for stills)

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;
// Clamp to [0,1].
float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec3 saturate(vec3 x) { return clamp(x, 0.0, 1.0); }
// 2D rotation matrix. `rot2(a) * v` rotates v counter-clockwise by a radians. (cos, sin) is renormalized because GLSL ES leaves trig precision undefined: on SwiftShader and some mobile GPUs a raw cos/sin pair is far enough from unit length that rotations stop preserving distances.
mat2 rot2(float a) {
    vec2 cs = normalize(vec2(cos(a), sin(a)));
    return mat2(cs.x, cs.y, -cs.y, cs.x);
}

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

// ---- shader-skills library: pattern ----
// Box-filtered grid lines (unit cells, line width = 1/n of a cell). Returns 1 on lines, 0 inside cells.
float filteredGrid(vec2 p, vec2 w, float n) {
    w = max(w, 1e-4);
    vec2 a = p + 0.5 * w;
    vec2 b = p - 0.5 * w;
    vec2 i = (floor(a) + min(fract(a) * n, 1.0) - floor(b) - min(fract(b) * n, 1.0)) / (n * w);
    return 1.0 - (1.0 - i.x) * (1.0 - i.y);
}

// ---- shader-skills library: sdf3d ----
// Box with rounded edges. The outer size stays b; r is the edge radius (r <= min(b)).
float sdRoundBox(vec3 p, vec3 b, float r) {
    vec3 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}
// Torus in the XZ plane. t.x = major radius, t.y = tube radius.
float sdTorus(vec3 p, vec2 t) {
    vec2 q = vec2(length(p.xz) - t.x, p.y);
    return length(q) - t.y;
}
// Closest point on 3D triangle (a, b, c) to query point p using Voronoi-region barycentric projection. Handles degenerate triangles safely without division by zero.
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
// Unsigned Euclidean distance from p to 3D triangle (a, b, c). Subtract a radius for a thickened plate or shell.
float udTriangle(vec3 p, vec3 a, vec3 b, vec3 c) {
    return length(p - closestPointOnTriangle(p, a, b, c));
}
// Signed solid angle subtended by oriented triangle (a, b, c) as seen from p (van Oosterom and Strackee formula). Summing over all outward-CCW triangles of a closed mesh and dividing by 4*PI gives 1 inside and 0 outside.
float triangleSolidAngle(vec3 p, vec3 a, vec3 b, vec3 c) {
    vec3 pa = a - p;
    vec3 pb = b - p;
    vec3 pc = c - p;
    float la = length(pa);
    float lb = length(pb);
    float lc = length(pc);
    if (la < 1e-8 || lb < 1e-8 || lc < 1e-8) return 0.0;
    float num = dot(pa, cross(pb, pc));
    float den = la * lb * lc + dot(pa, pb) * lc + dot(pb, pc) * la + dot(pc, pa) * lb;
    if (abs(num) < 1e-12 && abs(den) < 1e-12) return 0.0;
    return 2.0 * atan(num, den);
}
// Maps world position p inside [bMin, bMax] to voxel-center coordinates [0, gridDims - 1]. Clamps to the bounding box so slice-atlas lookups stay inside valid texel centers.
vec3 sdfAtlasWorldToVoxel(vec3 p, vec3 bMin, vec3 bMax, vec3 gridDims) {
    vec3 span = max(bMax - bMin, vec3(1e-6));
    vec3 uvw = clamp((p - bMin) / span, 0.0, 1.0);
    return uvw * max(gridDims - 1.0, vec3(0.0));
}

// ---- shader-skills library: raymarch ----
#define ZERO (min(iFrame, 0))
vec2 map(vec3 p);
const int RAYMARCH_MAX_STEPS = 256;
// Conservative step size for a sampled 3D SDF with voxel spacing voxelSize. Uses stepScale * d outside the narrow band and caps steps near zero to avoid skipping thin walls or grazing silhouettes under trilinear interpolation error.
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
// Conservative sphere trace with zero-crossing detection and bisection refinement for sampled distance fields. Returns vec3(t, materialId, stepCount) with t = -1 on a miss. Whenever a step crosses from positive to negative distance, refines the bracket [tPrev, t] with refineSteps bisection iterations so hit depth and normals stay accurate on thin shells and grazing rays.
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
// Surface normal from 4 tetrahedral samples (cheaper than 6 central differences, and still centered). eps should scale with distance, e.g. 0.0005 * t: that filters distant detail and avoids sparkling.
vec3 calcNormal(vec3 p, float eps) {
    vec3 n = vec3(0.0);
    for (int i = ZERO; i < 4; i++) {
        vec3 e = 0.5773 * (2.0 * vec3((((i + 3) >> 1) & 1), ((i >> 1) & 1), (i & 1)) - 1.0);
        n += e * map(p + e * eps).x;
    }
    return normalize(n);
}
// Ambient occlusion from 5 distance samples along the normal. Compares the expected distance with the actual one. scale is the sampling reach in scene units (about 0.12 for a unit-sized object). Returns 0 (occluded) .. 1 (open).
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
// Camera-to-world matrix looking from ro toward ta, with roll in radians. Columns are (right, up, forward).
mat3 cameraMatrix(vec3 ro, vec3 ta, float roll) {
    vec3 w = normalize(ta - ro);
    vec3 up = vec3(sin(roll), cos(roll), 0.0);
    vec3 u = normalize(cross(w, up));
    vec3 v = cross(u, w);
    return mat3(u, v, w);
}
// Primary ray direction for screen point uv. focal is about 1.5-2.5 for natural framing (see fovToFocal).
vec3 cameraRay(mat3 cam, vec2 uv, float focal) {
    return normalize(cam * vec3(uv, focal));
}

// ---- shader-skills library: shading ----
// Schlick Fresnel. u is VoH for lights and NoV for environment reflections and rims. f0 = 0.04 for dielectrics (plastic, skin, stone, water ~0.02); for metals f0 = base color.
vec3 fresnelSchlick(float u, vec3 f0) {
    float m = clamp(1.0 - u, 0.0, 1.0);
    float m2 = m * m;
    return f0 + (1.0 - f0) * (m2 * m2 * m);
}
// GGX / Trowbridge-Reitz normal distribution. alpha = roughness^2.
float distributionGGX(float NoH, float alpha) {
    float a2 = alpha * alpha;
    float d = NoH * NoH * (a2 - 1.0) + 1.0;
    return a2 / (PI * d * d);
}
// Height-correlated Smith visibility. Already contains the 1 / (4 NoL NoV) term.
float visibilitySmithGGX(float NoV, float NoL, float alpha) {
    float a2 = alpha * alpha;
    float gv = NoL * sqrt(NoV * NoV * (1.0 - a2) + a2);
    float gl = NoV * sqrt(NoL * NoL * (1.0 - a2) + a2);
    return 0.5 / max(gv + gl, 1e-6);
}
// Microfacet specular for one light: pi * D * V * F * NoL (artist units). roughness is perceptual, in [0,1].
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
// Complete metallic-roughness shading for one light (diffuse + specular, NoL included, artist units). Multiply by light color and shadow. Keep albedo around 0.05-0.7 (linear); brighten lights, not albedo.
vec3 shadePBR(vec3 n, vec3 v, vec3 l, vec3 albedo, float roughness, float metallic) {
    vec3 f0 = mix(vec3(0.04), albedo, metallic);
    float NoL = clamp(dot(n, l), 0.0, 1.0);
    vec3 F = fresnelSchlick(max(dot(n, v), 0.0), f0);
    vec3 diffuse = albedo * (1.0 - metallic) * (1.0 - F) * NoL;
    return diffuse + specularGGX(n, v, l, roughness, f0);
}
// Split-sum environment specular without a lookup texture (Karis 2014, after Lazarov). Multiply by the sky or environment color in the reflection direction.
vec3 envBRDFApprox(vec3 f0, float NoV, float roughness) {
    vec4 r = roughness * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
    float a = min(r.x * r.x, exp2(-9.28 * NoV)) * r.x + r.y;
    vec2 ab = vec2(-1.04, 1.04) * a + r.zw;
    return f0 * ab.x + ab.y;
}
// Hemisphere light: sky color from above blended to ground color from below.
vec3 hemisphereLight(vec3 n, vec3 skyColor, vec3 groundColor) {
    return mix(groundColor, skyColor, 0.5 + 0.5 * n.y);
}

// ---- shader-skills library: color ----
// Exact sRGB decode (EOTF): encoded [0,1] -> linear.
vec3 srgbToLinear(vec3 c) {
    c = max(c, 0.0);
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
// Exact sRGB encode (OETF): linear -> display [0,1]. Apply exactly once, after tonemapping. pow(c, 1/2.2) is visibly wrong near black (0.001 encodes to 0.013 here vs 0.043 with 2.2).
vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
// Relative luminance of linear Rec.709 / sRGB color.
float luminance(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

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

// ---- shader-skills library: volume ----
// Distance fog amount (0 = clear, 1 = fully fogged) for distance t.
float distanceFog(float t, float density) { return 1.0 - exp(-t * density); }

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

// ---- shader-skills library: debug ----
// Distance field as contour bands: warm outside, cool inside, white zero line. Bands are 0.1 units apart.
vec3 debugDistance(float d) {
    vec3 col = (d > 0.0) ? vec3(0.9, 0.6, 0.3) : vec3(0.4, 0.7, 0.85);
    col *= 1.0 - exp(-4.0 * abs(d));
    col *= 0.8 + 0.2 * cos(TAU * d / 0.1);
    return mix(col, vec3(1.0), 1.0 - smoothstep(0.0, 0.01, abs(d)));
}
// Normal as RGB.
vec3 debugNormal(vec3 n) { return 0.5 + 0.5 * n; }
// Heat ramp for a value in [0,1]: black, blue, magenta, orange, yellow, white.
vec3 debugHeat(float t) {
    t = clamp(t, 0.0, 1.0);
    return clamp(vec3(1.5 * t, 1.6 * t * t * t - 0.1, 0.9 * sin(PI * t) + 0.2 * t * t), 0.0, 1.0);
}

// ---- shader ----
// ---- art and metrology controls (exposed as live sliders in the offline viewer) ----
const float GRID_RES = 64.0;         // discrete 3D SDF grid resolution per axis (16..96)
const float WALL_THICKNESS = 0.068;  // hollow seed-capsule wall thickness in world units (sub-voxel fails!)
const float STEP_MODE = 1.0;         // 1 conservative + bisection refinement | 0 naive unrefined forward trace
const float CUTAWAY = 0.35;          // 0 closed capsule | >0 split-shell cutaway revealing inner wall
const float CAMERA_AZIMUTH = 0.46;   // camera orbit angle (radians)
const float CAMERA_ELEV = 0.38;      // camera elevation angle (radians)
const float LIGHT_ANGLE = 0.78;      // key sun azimuth (radians)
const float EXPOSURE = 1.05;
const float FOCAL = 2.25;

// Tight world-space AABB hugging both the closed torus and hollow seed capsule for finer isotropic voxels.
const vec3 VOL_MIN = vec3(-1.22, -0.02, -0.66);
const vec3 VOL_MAX = vec3(1.22, 1.26, 0.66);

// Subject transforms and dimensions (cleanly separated across x = 0)
const vec3  TORUS_POS = vec3(-0.62, 0.56, 0.04);
const vec2  TORUS_RAD = vec2(0.40, 0.145);
const vec3  CAPSULE_POS = vec3(0.58, 0.66, -0.02);
const float CAPSULE_HALF_H = 0.22;
const float CAPSULE_MID_R = 0.36;
const float CAPSULE_CUT_Y = 0.18;
const vec3  OCTA_POS = vec3(-0.02, 0.20, 0.54);
const float OCTA_RAD = 0.16;

const float MAT_FLOOR = 1.0;
const float MAT_PLINTH = 2.0;
const float MAT_TORUS = 3.0;
const float MAT_CAPSULE = 4.0;
const float MAT_OCTA = 5.0;

// Exact analytic SDF of the open-mouthed hollow seed capsule (matches scripts/bake_mesh_sdf.py).
float sdHollowCapsuleExact(vec3 p, float halfH, float midR, float cutY, float wallThick) {
    vec2 q = vec2(length(p.xz), p.y);
    float dRim = length(q - vec2(midR, cutY));
    float dSide = abs(q.x - midR);
    float dBot = abs(length(vec2(q.x, q.y + halfH)) - midR);
    float dCenter = (q.y >= cutY) ? dRim : ((q.y >= -halfH) ? dSide : dBot);
    return dCenter - 0.5 * wallThick;
}

// Exact signed distance to a closed outward-oriented 8-triangle octahedron via udTriangle + triangleSolidAngle.
float sdOctahedronMesh(vec3 p, float r) {
    float bound = length(p) - r * 1.15;
    if (bound > 0.22) return bound;
    vec3 xp = vec3(r, 0.0, 0.0), xn = vec3(-r, 0.0, 0.0);
    vec3 yp = vec3(0.0, r, 0.0), yn = vec3(0.0, -r, 0.0);
    vec3 zp = vec3(0.0, 0.0, r), zn = vec3(0.0, 0.0, -r);

    float d = 1e9;
    float w = 0.0;
    d = min(d, udTriangle(p, xp, yp, zp)); w += triangleSolidAngle(p, xp, yp, zp);
    d = min(d, udTriangle(p, yp, xn, zp)); w += triangleSolidAngle(p, yp, xn, zp);
    d = min(d, udTriangle(p, xn, yn, zp)); w += triangleSolidAngle(p, xn, yn, zp);
    d = min(d, udTriangle(p, yn, xp, zp)); w += triangleSolidAngle(p, yn, xp, zp);
    d = min(d, udTriangle(p, yp, xp, zn)); w += triangleSolidAngle(p, yp, xp, zn);
    d = min(d, udTriangle(p, xn, yp, zn)); w += triangleSolidAngle(p, xn, yp, zn);
    d = min(d, udTriangle(p, yn, xn, zn)); w += triangleSolidAngle(p, yn, xn, zn);
    d = min(d, udTriangle(p, xp, yn, zn)); w += triangleSolidAngle(p, xp, yn, zn);

    float s = (w / (4.0 * PI) >= 0.5) ? -1.0 : 1.0;
    return s * d;
}

// Smooth maximum for clean slightly-beveled split-shell cutaway edges (avoids C0 trilinear corner collapse).
float smaxCut(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / max(k, 1e-5);
    return max(a, b) + h * h * k * 0.25;
}

// Exact analytic field of the two baked subjects (torus + hollow seed capsule).
vec2 analyticSubjects(vec3 p) {
    vec3 pt = p - TORUS_POS;
    pt.xz = rot2(-0.28) * pt.xz;
    pt.yz = rot2(1.18) * pt.yz;
    float dt = sdTorus(pt, TORUS_RAD);

    vec3 pc = p - CAPSULE_POS;
    pc.xz = rot2(-0.38) * pc.xz;
    float dc = sdHollowCapsuleExact(pc, CAPSULE_HALF_H, CAPSULE_MID_R, CAPSULE_CUT_Y, WALL_THICKNESS);
    if (CUTAWAY > 0.01) {
        // Subtract a front inspection window centered on +Z, stopping smoothly above the intact rounded base pole.
        float angle = mix(0.02, 1.12, clamp(CUTAWAY, 0.0, 1.0));
        float wedge = abs(pc.x) * cos(angle) - pc.z * sin(angle);
        float cutFloor = -0.34 - pc.y;
        float cutRegion = smaxCut(wedge, cutFloor, 0.028);
        dc = smaxCut(dc, -cutRegion, 0.014);
    }
    return (dt < dc) ? vec2(dt, MAT_TORUS) : vec2(dc, MAT_CAPSULE);
}

// Isotropic grid dimensions proportional to [VOL_MIN, VOL_MAX] so X, Y, and Z share the same voxel spacing h.
vec3 volumeGridDims() {
    vec3 bSpan = VOL_MAX - VOL_MIN;
    float minSpan = min(bSpan.x, min(bSpan.y, bSpan.z));
    float baseN = max(floor(GRID_RES + 0.5), 8.0);
    return max(floor(baseN * (bSpan / minSpan) + 0.5), vec3(8.0));
}

// Discrete isotropic trilinearly sampled 3D SDF volume matching a baked float grid over [VOL_MIN, VOL_MAX].
float sampledSubjectsField(vec3 p) {
    vec3 clamped = clamp(p, VOL_MIN, VOL_MAX);
    float outDist = length(p - clamped);
    vec3 dims = volumeGridDims();
    vec3 vc = sdfAtlasWorldToVoxel(clamped, VOL_MIN, VOL_MAX, dims);
    vec3 i0 = floor(vc);
    vec3 i1 = min(i0 + 1.0, dims - 1.0);
    vec3 f = vc - i0;
    vec3 invSpan = 1.0 / max(dims - 1.0, vec3(1.0));
    vec3 bSpan = VOL_MAX - VOL_MIN;

    float c000 = analyticSubjects(VOL_MIN + vec3(i0.x, i0.y, i0.z) * invSpan * bSpan).x;
    float c100 = analyticSubjects(VOL_MIN + vec3(i1.x, i0.y, i0.z) * invSpan * bSpan).x;
    float c010 = analyticSubjects(VOL_MIN + vec3(i0.x, i1.y, i0.z) * invSpan * bSpan).x;
    float c110 = analyticSubjects(VOL_MIN + vec3(i1.x, i1.y, i0.z) * invSpan * bSpan).x;
    float c001 = analyticSubjects(VOL_MIN + vec3(i0.x, i0.y, i1.z) * invSpan * bSpan).x;
    float c101 = analyticSubjects(VOL_MIN + vec3(i1.x, i0.y, i1.z) * invSpan * bSpan).x;
    float c011 = analyticSubjects(VOL_MIN + vec3(i0.x, i1.y, i1.z) * invSpan * bSpan).x;
    float c111 = analyticSubjects(VOL_MIN + vec3(i1.x, i1.y, i1.z) * invSpan * bSpan).x;

    float dBox = mix(
        mix(mix(c000, c100, f.x), mix(c010, c110, f.x), f.y),
        mix(mix(c001, c101, f.x), mix(c011, c111, f.x), f.y),
        f.z
    );
    return (outDist > 0.0) ? length(vec2(outDist, max(dBox, 0.0))) : dBox;
}

float voxelSpacing() {
    vec3 bSpan = VOL_MAX - VOL_MIN;
    vec3 spacing = bSpan / max(volumeGridDims() - 1.0, vec3(1.0));
    return max(spacing.x, max(spacing.y, spacing.z));
}

vec2 mapStage(vec3 p) {
    vec2 res = vec2(p.y + 0.24, MAT_FLOOR);
    float plinth = sdRoundBox(p - vec3(0.0, -0.10, 0.0), vec3(1.42, 0.14, 0.96), 0.025);
    if (plinth < res.x) res = vec2(plinth, MAT_PLINTH);
    vec3 po = p - OCTA_POS;
    po.xz = rot2(0.45) * po.xz;
    float octa = sdOctahedronMesh(po, OCTA_RAD);
    if (octa < res.x) res = vec2(octa, MAT_OCTA);
    return res;
}

vec2 map(vec3 p) {
    vec2 res = mapStage(p);
    float dVol = sampledSubjectsField(p);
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
        float h = voxelSpacing();
        float voxGrid = filteredGrid(p.xz / max(h, 0.01), vec2(footprint / max(h, 0.01)), 18.0);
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
    } else if (id == MAT_CAPSULE) {
        vec3 pc = p - CAPSULE_POS;
        pc.xz = rot2(-0.38) * pc.xz;
        // True signed shell-centerline radius (spherical below -CAPSULE_HALF_H so the outer base never turns dark).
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
    } else {
        albedo = srgbToLinear(vec3(0.24, 0.62, 0.66));
        rough = 0.22;
        metal = 0.75;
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
    float h = voxelSpacing();

#if DEBUG_MODE == 1
    // Vertical cross-section at z = 0 showing baked sampled SDF contours with analytic zero-set overlay.
    vec3 sp = vec3(uv.x * 1.45, uv.y * 0.95 + 0.58, 0.0);
    float dS = sampledSubjectsField(sp);
    float dA = analyticSubjects(sp).x;
    vec3 c = debugDistance(dS);
    float analyticContour = 1.0 - smoothstep(0.0, 0.008, abs(dA));
    c = mix(c, vec3(0.05, 0.95, 0.55), 0.75 * analyticContour);
    return c;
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
    // Analytic vs sampled & sign disagreement diagnostic across the 3D scene and a lower 2D slice band.
    float stripY = 0.22 * iResolution.y;
    if (fragCoord.y < stripY) {
        vec2 suv = vec2((fragCoord.x / iResolution.x - 0.5) * 2.5, (fragCoord.y / stripY) * 1.15 + 0.04);
        vec3 sp3 = vec3(suv.x, suv.y, 0.0);
        float dS3 = sampledSubjectsField(sp3);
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
            vec3 neutral = (hit.y == MAT_PLINTH) ? vec3(0.26, 0.28, 0.31) : (hit.y == MAT_OCTA ? vec3(0.22, 0.38, 0.42) : vec3(0.13, 0.15, 0.18));
            col3 = neutral * lit3;
        }
    }
    float divTop = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - stripY));
    return mix(col3, vec3(0.95), divTop);
#endif

#if DEBUG_MODE == 5
    // Legible dark-slate shaded base; R = world-space surface error, G = missed wall / punch-through, B = sub-voxel wall warning.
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
    // Fixed world-space error scale (0.015 units) so 32^3 -> 64^3 -> 128^3 shows true monotonic world-error decay.
    float errNorm = saturate(worldErr / 0.015);
    float thinWarn = (hit.y == MAT_CAPSULE) ? (1.0 - smoothstep(0.6, 1.5, WALL_THICKNESS / max(h, 1e-4))) : 0.0;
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
        // Warm internal inter-reflection inside the concave hollow seed-capsule cavity.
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
