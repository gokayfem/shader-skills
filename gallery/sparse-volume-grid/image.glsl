// Sparse volumetric transport: a sun shaft crossing two narrow fog strands separated by a wide empty gap.
// Compares brick-DDA ratio tracking, naive global-majorant ratio tracking, and deterministic fine-step quadrature.
// @render time=1.2
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6

#define DEBUG_MODE 0 // 0 final | 4 traversal cost | 5 optical depth | 6 estimator diff vs quadrature

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;
// Clamp to [0,1].
float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec3 saturate(vec3 x) { return clamp(x, 0.0, 1.0); }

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
// Interleaved gradient noise: cheap per-pixel noise whose 3x3 neighborhoods are nearly stratified. Not a hash. pixel must be integer pixel coordinates (floor(fragCoord)). The frame overload animates it for accumulation and TAA.
float interleavedGradientNoise(vec2 pixel) {
    return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}
float interleavedGradientNoise(vec2 pixel, int frame) {
    return interleavedGradientNoise(pixel + 5.588238 * float(frame % 64));
}

// ---- shader-skills library: pattern ----
// Triangle wave, the integral of a square wave. Building block for box-filtered patterns.
vec2 triangleWave(vec2 x) { return 1.0 - 2.0 * abs(fract(x * 0.5) - 0.5); }
// Box-filtered checkerboard with unit squares: 0 or 1 up close, fading to 0.5 where squares are smaller than a pixel. Compute the footprint before any branching: w = fwidth(p) (or max(abs(dFdx(p)), abs(dFdy(p)))).
float filteredChecker(vec2 p, vec2 w) {
    w = max(w, 1e-4);
    vec2 i = (triangleWave(p + 0.5 * w) - triangleWave(p - 0.5 * w)) / w;
    return 0.5 - 0.5 * i.x * i.y;
}
// Box-filtered grid lines (unit cells, line width = 1/n of a cell). Returns 1 on lines, 0 inside cells.
float filteredGrid(vec2 p, vec2 w, float n) {
    w = max(w, 1e-4);
    vec2 a = p + 0.5 * w;
    vec2 b = p - 0.5 * w;
    vec2 i = (floor(a) + min(fract(a) * n, 1.0) - floor(b) - min(fract(b) * n, 1.0)) / (n * w);
    return 1.0 - (1.0 - i.x) * (1.0 - i.y);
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
// Primary ray direction for screen point uv. focal is about 1.5-2.5 for natural framing (see fovToFocal).
vec3 cameraRay(mat3 cam, vec2 uv, float focal) {
    return normalize(cam * vec3(uv, focal));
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

// ---- shader-skills library: volume ----
// Henyey-Greenstein phase function. g in (-1, 1): > 0 forward (silver linings), < 0 backward.
float phaseHG(float mu, float g) {
    float g2 = g * g;
    return (1.0 - g2) / (4.0 * PI * pow(max(1.0 + g2 - 2.0 * g * mu, 1e-6), 1.5));
}
// Two-lobe Henyey-Greenstein: a forward lobe gF and a backward lobe gB, mixed by w (weight of the forward lobe). Keeps the silver lining while clouds lit from behind the camera still show detail.
float phaseDualHG(float mu, float gF, float gB, float w) {
    return mix(phaseHG(mu, gB), phaseHG(mu, gF), w);
}
// One energy-conserving step of volume integration. sigmaT is extinction per unit length (RGB for tinted media), inScatter is in-scattered radiance at this point (including sigmaS, phase and light), ds is step length. Accumulates into radiance and transmittance. At zero extinction the source contributes inScatter * ds.
void volumeStep(inout vec3 radiance, inout vec3 transmittance, vec3 sigmaT, vec3 inScatter, float ds) {
    vec3 tau = sigmaT * ds;
    vec3 stepT = exp(-tau);
    // (1 - exp(-x)) / x loses precision near zero. Use its Taylor limit per channel.
    vec3 x = min(tau, vec3(0.05));
    vec3 thin = 1.0 + x * (x * (1.0 / 6.0 - x / 24.0) - 0.5);
    vec3 weight = mix(thin, (1.0 - stepT) / max(tau, vec3(0.05)), step(vec3(0.05), tau));
    radiance += transmittance * inScatter * (ds * weight);
    transmittance *= stepT;
}
// Analytic uniform slab transmission exp(-sigmaT * distance) for scalar extinction sigmaT >= 0. Negative inputs are clamped to zero so homogeneous analytical baselines never exceed 1.
float slabTransmittance(float sigmaT, float distance) {
    return exp(-max(sigmaT, 0.0) * max(distance, 0.0));
}
// Clip a ray (ro, rd) to the axis-aligned box [boxMin, boxMax] and [0, tMax]. Returns vec2(tEnter, tExit), or vec2(-1.0) when the clipped interval is empty.
vec2 volumeBoxBounds(vec3 ro, vec3 rd, vec3 boxMin, vec3 boxMax, float tMax) {
    vec3 center = 0.5 * (boxMin + boxMax);
    vec3 halfExtents = max(0.5 * (boxMax - boxMin), vec3(1e-6));
    vec2 hit = iBox(ro - center, rd, halfExtents);
    if (hit.y < 0.0) return vec2(-1.0);
    float tEnter = max(hit.x, 0.0);
    float tExit = min(hit.y, tMax);
    if (tExit <= tEnter) return vec2(-1.0);
    return vec2(tEnter, tExit);
}
// Accumulate one deterministic quadrature step into opticalDepth and return updated transmittance exp(-opticalDepth).
float quadratureStep(inout float opticalDepth, float sigmaT, float ds) {
    opticalDepth += max(sigmaT, 0.0) * max(ds, 0.0);
    return exp(-opticalDepth);
}
// Exponential free-flight distance -ln(1 - u) / majorant for delta and ratio tracking in bounded media. Clamps u away from 1 and majorant away from 0 to prevent NaN or division by zero.
float deltaTrackFreeFlight(float majorant, float u) {
    float xi = clamp(u, 0.0, 0.999999);
    return -log(max(1.0 - xi, 1e-6)) / max(majorant, 1e-6);
}
// Ratio-tracking null-collision weight (1 - sigmaT / majorant) with explicit majorant bound checking. Increments boundViolations when sigmaT exceeds majorant beyond floating-point tolerance.
float ratioTrackNullWeight(float sigmaT, float majorant, inout int boundViolations) {
    float maj = max(majorant, 1e-6);
    if (sigmaT > maj + 1e-5) boundViolations += 1;
    return clamp(1.0 - max(sigmaT, 0.0) / maj, 0.0, 1.0);
}
// Apply one ratio-tracking null-scattering event, updating transmittance, randomEvents and boundViolations.
void ratioTrackStep(inout float transmittance, float sigmaT, float majorant, inout int randomEvents, inout int boundViolations) {
    randomEvents += 1;
    transmittance *= ratioTrackNullWeight(sigmaT, majorant, boundViolations);
}
// Map a 3D lattice index idx in [0, dims - 1] to a 2D texture coordinate packed with slicesPerRow z-slices per row.
ivec2 atlasCoord3D(ivec3 idx, ivec3 dims, int slicesPerRow) {
    ivec3 c = clamp(idx, ivec3(0), dims - 1);
    int sx = c.z % slicesPerRow;
    int sy = c.z / slicesPerRow;
    return ivec2(sx * dims.x + c.x, sy * dims.y + c.y);
}
// Sample a trilinearly interpolated scalar density field from a 2D atlas storing (cellDims + 1) lattice nodes in .r. Clamping cell indices to [minCell, maxCell] keeps all 8 corners inside the brick's +1-padded sample block.
float sampleTrilinearAtlas(sampler2D atlas, vec3 p, vec3 boxMin, vec3 boxMax, ivec3 cellDims,
                           int slicesPerRow, ivec3 minCell, ivec3 maxCell) {
    vec3 u = clamp((p - boxMin) / max(boxMax - boxMin, vec3(1e-6)), vec3(0.0), vec3(1.0)) * vec3(cellDims);
    ivec3 c = clamp(ivec3(floor(u)), minCell, maxCell);
    vec3 f = clamp(u - vec3(c), vec3(0.0), vec3(1.0));
    ivec3 sampleDims = cellDims + 1;
    float c000 = texelFetch(atlas, atlasCoord3D(c + ivec3(0, 0, 0), sampleDims, slicesPerRow), 0).r;
    float c100 = texelFetch(atlas, atlasCoord3D(c + ivec3(1, 0, 0), sampleDims, slicesPerRow), 0).r;
    float c010 = texelFetch(atlas, atlasCoord3D(c + ivec3(0, 1, 0), sampleDims, slicesPerRow), 0).r;
    float c110 = texelFetch(atlas, atlasCoord3D(c + ivec3(1, 1, 0), sampleDims, slicesPerRow), 0).r;
    float c001 = texelFetch(atlas, atlasCoord3D(c + ivec3(0, 0, 1), sampleDims, slicesPerRow), 0).r;
    float c101 = texelFetch(atlas, atlasCoord3D(c + ivec3(1, 0, 1), sampleDims, slicesPerRow), 0).r;
    float c011 = texelFetch(atlas, atlasCoord3D(c + ivec3(0, 1, 1), sampleDims, slicesPerRow), 0).r;
    float c111 = texelFetch(atlas, atlasCoord3D(c + ivec3(1, 1, 1), sampleDims, slicesPerRow), 0).r;
    float x00 = mix(c000, c100, f.x);
    float x10 = mix(c010, c110, f.x);
    float x01 = mix(c001, c101, f.x);
    float x11 = mix(c011, c111, f.x);
    return mix(mix(x00, x10, f.y), mix(x01, x11, f.y), f.z);
}
float sampleTrilinearAtlas(sampler2D atlas, vec3 p, vec3 boxMin, vec3 boxMax, ivec3 cellDims, int slicesPerRow) {
    return sampleTrilinearAtlas(atlas, p, boxMin, boxMax, cellDims, slicesPerRow, ivec3(0), cellDims - 1);
}
// Fetch a precomputed brick majorant stored in .r of a 2D atlas starting at row yOffset.
float brickMajorantFetch(sampler2D atlas, ivec3 brick, ivec3 brickDims, int slicesPerRow, int yOffset) {
    return texelFetch(atlas, ivec2(0, yOffset) + atlasCoord3D(brick, brickDims, slicesPerRow), 0).r;
}
// Initialize Amanatides-Woo 3D DDA brick traversal at ray parameter tEnter inside [boxMin, boxMax]. Sets the starting brick index, integer step sign, distance to next brick boundary tNext, and per-axis step tDelta.
void brickDdaInit(vec3 ro, vec3 rd, float tEnter, vec3 boxMin, vec3 boxMax, ivec3 brickDims,
                  out ivec3 brick, out ivec3 stepDir, out vec3 tNext, out vec3 tDelta) {
    vec3 extent = max(boxMax - boxMin, vec3(1e-6));
    vec3 brickSize = extent / vec3(brickDims);
    vec3 pStart = ro + rd * (tEnter + 1e-5);
    vec3 g = clamp((pStart - boxMin) / brickSize, vec3(0.0), vec3(brickDims) - 1e-4);
    brick = clamp(ivec3(floor(g)), ivec3(0), brickDims - 1);
    for (int a = 0; a < 3; a++) {
        float d = rd[a];
        if (abs(d) < 1e-8) {
            stepDir[a] = 1;
            tDelta[a] = 1e20;
            tNext[a] = 1e20;
        } else if (d > 0.0) {
            stepDir[a] = 1;
            float nextPlane = boxMin[a] + float(brick[a] + 1) * brickSize[a];
            tDelta[a] = brickSize[a] / d;
            tNext[a] = max(tEnter, (nextPlane - ro[a]) / d);
        } else {
            stepDir[a] = -1;
            float nextPlane = boxMin[a] + float(brick[a]) * brickSize[a];
            tDelta[a] = -brickSize[a] / d;
            tNext[a] = max(tEnter, (nextPlane - ro[a]) / d);
        }
    }
}
// Ray parameter t where the DDA exits the current brick.
float brickDdaNextT(vec3 tNext) {
    return min(tNext.x, min(tNext.y, tNext.z));
}
// Advance the 3D DDA state by one brick across the nearest exit plane.
void brickDdaStep(inout ivec3 brick, ivec3 stepDir, inout vec3 tNext, vec3 tDelta) {
    if (tNext.x <= tNext.y && tNext.x <= tNext.z) {
        brick.x += stepDir.x;
        tNext.x += tDelta.x;
    } else if (tNext.y <= tNext.z) {
        brick.y += stepDir.y;
        tNext.y += tDelta.y;
    } else {
        brick.z += stepDir.z;
        tNext.z += tDelta.z;
    }
}
// Return true if brick lies inside [0, brickDims - 1].
bool brickInBounds(ivec3 brick, ivec3 brickDims) {
    return all(greaterThanEqual(brick, ivec3(0))) && all(lessThan(brick, brickDims));
}

// ---- shader-skills library: post ----
// Triangular-PDF dither of +-1 LSB for 8-bit output. Add AFTER linearToSrgb, right before writing fragColor.
vec3 ditherTPDF(vec2 fragCoord, int frame) {
    vec2 r = hash22(vec2(floor(fragCoord) + 7919.0 * float(frame % 1024)));
    return vec3((r.x + r.y - 1.0) / 255.0);
}

// ---- shader-skills library: debug ----
// Heat ramp for a value in [0,1]: black, blue, magenta, orange, yellow, white.
vec3 debugHeat(float t) {
    t = clamp(t, 0.0, 1.0);
    return clamp(vec3(1.5 * t, 1.6 * t * t * t - 0.1, 0.9 * sin(PI * t) + 0.2 * t * t), 0.0, 1.0);
}

// ---- shader ----
const float TRANSPORT_MODE = 0.0; // 0 brick-DDA ratio tracking, 1 naive majorant ratio tracking, 2 quadrature
const float WORK_CAP = 64.0;      // finite step cap per tracking or quadrature ray
const float SIGMA_SCALE = 1.0;    // extinction scale multiplier
const float SHAFT_GAIN = 1.0;     // sun shaft intensity multiplier

const vec3  VOL_MIN = vec3(-2.4, -0.8, -1.2);
const vec3  VOL_MAX = vec3(2.4, 1.6, 1.2);
const ivec3 BRICK_DIMS = ivec3(16, 8, 8);
const float SIGMA_T_MAX = 6.5;
const vec3  SUN_DIR = normalize(vec3(-0.96, 0.25, -0.08));
const vec3  SHAFT_ORIGIN = vec3(-1.42, 0.62, -0.04);
const float SHAFT_RADIUS = 0.52;
const vec3  SUN_COLOR = vec3(7.2, 5.4, 3.6);
const float FLOOR_Y = -0.84;

vec2 strandCenter1(float y, float ang) {
    return vec2(-1.42 + 0.10 * (y - 0.50) + 0.10 * sin(2.2 * y + 0.5 + ang),
                -0.04 + 0.11 * sin(1.8 * y - 0.4 - ang));
}

vec2 strandCenter2(float y, float ang) {
    return vec2(1.42 + 0.10 * (y - 0.25) - 0.10 * sin(2.0 * y + 0.9 - ang),
                0.18 + 0.11 * cos(1.9 * y + 0.2 + ang));
}

float sparseFogDensityExact(vec3 p, float t) {
    if (any(lessThan(p, VOL_MIN)) || any(greaterThan(p, VOL_MAX))) return 0.0;
    if (abs(p.x) <= 0.82) return 0.0;
    float ang = TAU * fract(t / 3.0);
    float rad1 = 1.0 - smoothstep(0.03, 0.36, length(p.xz - strandCenter1(p.y, ang)));
    float yWin1 = smoothstep(-0.60, -0.25, p.y) * (1.0 - smoothstep(1.05, 1.45, p.y));
    float rad2 = 1.0 - smoothstep(0.03, 0.36, length(p.xz - strandCenter2(p.y, ang)));
    float yWin2 = smoothstep(-0.65, -0.30, p.y) * (1.0 - smoothstep(0.95, 1.35, p.y));
    float env = max(rad1 * yWin1, rad2 * yWin2);
    if (env <= 0.0) return 0.0;

    vec3 drift = 0.22 * vec3(cos(ang), 0.8 * sin(ang), sin(ang + 1.1));
    vec3 qa = vec3(p.x * 2.35, p.y * 1.45 - 0.55 * p.x, p.z * 2.35) + drift;
    float w1 = fbm(qa * 0.78 + vec3(1.7, -2.3, 0.9), 2, 2.02, 0.5);
    float w2 = fbm(qa * 0.78 + vec3(-3.1, 1.4, 2.6), 2, 2.02, 0.5);
    vec3 qWarped = qa + 0.85 * vec3(w1, 0.6 * (w1 - w2), w2);
    float n = fbm(qWarped * 1.55, 3, 2.02, 0.5);
    float wisp = smoothstep(0.42, 0.72, 0.5 + 1.18 * n + 0.18 * (env - 0.5));
    return SIGMA_T_MAX * env * wisp;
}



// Conservative tight analytical majorant for a 0.30^3 brick around the animated curling strand envelopes.




// Radial beam profile around the sun shaft axis passing through SHAFT_ORIGIN along -SUN_DIR.
// Shared grid layout for the 64x32x32 discretized sparse-volume scene (65x33x33 sample lattice + 16x8x8 brick majorants).
const ivec3 GRID_CELLS = ivec3(64, 32, 32);
const ivec3 SAMPLE_DIMS = ivec3(65, 33, 33);
const int BRICK_SIZE = 4;
const int SAMPLE_SLICES_PER_ROW = 7; // 7 * 65 = 455 px wide, ceil(33/7) * 33 = 165 px tall
const int BRICK_SLICES_PER_ROW = 8;  // 8 * 16 = 128 px wide, ceil(8/8) * 8 = 8 px tall
const int BRICK_Y_OFFSET = 165;
const float VOL_REF_TIME = 1.2;

// Image lookup: samples the trilinearly reconstructed density lattice and +1-padded brick majorant table from Buffer A.
float sparseFogDensity(vec3 p) {
    if (any(lessThan(p, VOL_MIN)) || any(greaterThan(p, VOL_MAX))) return 0.0;
    return sampleTrilinearAtlas(iChannel0, p, VOL_MIN, VOL_MAX, GRID_CELLS, SAMPLE_SLICES_PER_ROW) * SIGMA_SCALE;
}

float sparseBrickMajorant(ivec3 brick) {
    return brickMajorantFetch(iChannel0, brick, BRICK_DIMS, BRICK_SLICES_PER_ROW, BRICK_Y_OFFSET) * SIGMA_SCALE;
}

float sparseBrickDensity(vec3 p, ivec3 brick) {
    if (any(lessThan(p, VOL_MIN)) || any(greaterThan(p, VOL_MAX))) return 0.0;
    ivec3 minCell = brick * BRICK_SIZE;
    ivec3 maxCell = min(minCell + BRICK_SIZE - 1, GRID_CELLS - 1);
    return sampleTrilinearAtlas(iChannel0, p, VOL_MIN, VOL_MAX, GRID_CELLS,
                                SAMPLE_SLICES_PER_ROW, minCell, maxCell) * SIGMA_SCALE;
}

float sunShaftProfile(vec3 p) {
    vec3 rel = p - SHAFT_ORIGIN;
    float axial = dot(rel, -SUN_DIR);
    vec3 perp = rel + axial * SUN_DIR;
    float r = length(perp);
    float radial = 1.0 - smoothstep(0.10 * SHAFT_RADIUS, SHAFT_RADIUS, r);
    float entryFade = smoothstep(-1.45, -0.35, axial);
    float exitFade = 1.0 - smoothstep(VOL_MAX.x - 0.20, VOL_MAX.x + 0.55, p.x);
    return radial * radial * entryFade * exitFade;
}

// Ray intersection against the infinite sun shaft cylinder around (SHAFT_ORIGIN, -SUN_DIR).
vec2 shaftCylinderBounds(vec3 ro, vec3 rd) {
    vec3 oc = ro - SHAFT_ORIGIN;
    vec3 dPerp = rd - dot(rd, SUN_DIR) * SUN_DIR;
    vec3 oPerp = oc - dot(oc, SUN_DIR) * SUN_DIR;
    float a = dot(dPerp, dPerp);
    if (a < 1e-8) return vec2(-1.0);
    float b = dot(oPerp, dPerp);
    float c = dot(oPerp, oPerp) - SHAFT_RADIUS * SHAFT_RADIUS;
    float disc = b * b - a * c;
    if (disc <= 0.0) return vec2(-1.0);
    float s = sqrt(disc);
    return vec2((-b - s) / a, (-b + s) / a);
}

// Blue-noise IGN stratified uniform random sample in [0,1) for low-grain stochastic tracking.
float stratifiedTrackSample(vec2 seed, int stepIdx) {
    float ign = interleavedGradientNoise(floor(seed), iFrame);
    float jitter = hash12(floor(seed * 0.25) + vec2(float(stepIdx), float(iFrame % 64)));
    return fract(ign + float(stepIdx) * 0.61803398875 + 0.35 * jitter);
}

// Deterministic fine-step quadrature reference for shadow or view transmittance.
float traceQuadrature(vec3 ro, vec3 rd, float tMax, int steps, out float opticalDepth, out int evals) {
    opticalDepth = 0.0;
    evals = 0;
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tMax);
    if (span.y <= span.x) return 1.0;
    int nSteps = clamp(steps, 1, 256);
    float ds = (span.y - span.x) / float(nSteps);
    float T = 1.0;
    int zero = min(iFrame, 0);
    for (int i = zero; i < 256; i++) {
        if (i >= nSteps) break;
        float t = span.x + (float(i) + 0.5) * ds;
        float sigma = sparseFogDensity(ro + rd * t);
        T = quadratureStep(opticalDepth, sigma, ds);
        evals += 1;
    }
    return T;
}

// Ratio tracking using a single global majorant (no empty-brick skipping).
float traceNaiveRatio(vec3 ro, vec3 rd, float tMax, int cap, vec2 seed,
                      out int evals, out int randomEvents, out int boundViolations, out int capExits) {
    evals = 0;
    randomEvents = 0;
    boundViolations = 0;
    capExits = 0;
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tMax);
    if (span.y <= span.x) return 1.0;
    float maj = max(SIGMA_T_MAX * SIGMA_SCALE, 1e-4);
    float t = span.x;
    float T = 1.0;
    int maxCap = clamp(cap, 1, 256);
    int zero = min(iFrame, 0);
    for (int i = zero; i < 256; i++) {
        if (i >= maxCap) {
            capExits += 1;
            break;
        }
        float u = stratifiedTrackSample(seed, i);
        t += deltaTrackFreeFlight(maj, u);
        if (t >= span.y) break;
        float sigma = sparseFogDensity(ro + rd * t);
        evals += 1;
        ratioTrackStep(T, sigma, maj, randomEvents, boundViolations);
        if (T < 0.002) {
            T = 0.0;
            break;
        }
    }
    return T;
}

// Ratio tracking accelerated with 3D DDA traversal and per-brick majorants.
float traceBrickRatio(vec3 ro, vec3 rd, float tMax, int cap, vec2 seed,
                      out int evals, out int randomEvents, out int boundViolations, out int capExits, out int skippedBricks) {
    evals = 0;
    randomEvents = 0;
    boundViolations = 0;
    capExits = 0;
    skippedBricks = 0;
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tMax);
    if (span.y <= span.x) return 1.0;

    ivec3 brick, stepDir;
    vec3 tNext, tDelta;
    brickDdaInit(ro, rd, span.x, VOL_MIN, VOL_MAX, BRICK_DIMS, brick, stepDir, tNext, tDelta);

    float t = span.x;
    float T = 1.0;
    int budget = clamp(cap, 1, 256);
    int zero = min(iFrame, 0);
    for (int iter = zero; iter < 32; iter++) {
        if (!brickInBounds(brick, BRICK_DIMS) || t >= span.y) break;
        float tExit = min(brickDdaNextT(tNext), span.y);
        float maj = sparseBrickMajorant(brick);
        if (maj <= 1e-6) {
            skippedBricks += 1;
            t = tExit;
        } else {
            for (int k = zero; k < 256; k++) {
                if (budget <= 0) {
                    capExits += 1;
                    return T;
                }
                budget -= 1;
                float u = stratifiedTrackSample(seed, iter * 48 + k);
                t += deltaTrackFreeFlight(maj, u);
                if (t >= tExit) {
                    t = tExit;
                    break;
                }
                float sigma = sparseBrickDensity(ro + rd * t, brick);
                evals += 1;
                ratioTrackStep(T, sigma, maj, randomEvents, boundViolations);
                if (T < 0.002) return 0.0;
            }
        }
        brickDdaStep(brick, stepDir, tNext, tDelta);
    }
    return T;
}

float estimateShadow(vec3 p, vec2 seed, int mode, int cap,
                     inout int evals, inout int randomEvents, inout int boundViolations, inout int capExits, inout int skippedBricks) {
    int e = 0, r = 0, b = 0, c = 0, s = 0;
    float T = 1.0;
    if (mode == 2) {
        float od = 0.0;
        T = traceQuadrature(p, SUN_DIR, 12.0, cap, od, e);
    } else if (mode == 1) {
        T = traceNaiveRatio(p, SUN_DIR, 12.0, cap, seed, e, r, b, c);
    } else {
        T = traceBrickRatio(p, SUN_DIR, 12.0, cap, seed, e, r, b, c, s);
    }
    evals += e;
    randomEvents += r;
    boundViolations += b;
    capExits += c;
    skippedBricks += s;
    return T;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(0.08, 0.52, 4.05);
    mat3 cam = cameraMatrix(ro, vec3(0.0, 0.22, 0.0), 0.0);
    vec3 rd = cameraRay(cam, uv, 1.82);

    int mode = int(floor(TRANSPORT_MODE + 0.5));
    int cap = clamp(int(floor(WORK_CAP + 0.5)), 8, 256);
    int zero = min(iFrame, 0);

    // Deep twilight background with subtle directional sun scatter.
    float bgGrad = saturate(0.5 + 0.5 * rd.y);
    float sunGlow = pow(max(dot(rd, SUN_DIR), 0.0), 6.0);
    vec3 col = mix(vec3(0.015, 0.022, 0.036), vec3(0.048, 0.068, 0.105), bgGrad)
             + vec3(0.12, 0.08, 0.04) * sunGlow;
    float tFloor = iPlane(ro, rd, vec3(0.0, 1.0, 0.0), -FLOOR_Y);
    float tSceneMax = 30.0;

    int evals = 0, randomEvents = 0, boundViolations = 0, capExits = 0, skippedBricks = 0;

    if (tFloor > 0.0) {
        tSceneMax = tFloor;
        vec3 fp = ro + rd * tFloor;
        float distFade = slabTransmittance(0.022, tFloor);
        vec2 fw = vec2(tFloor * 0.005 / max(abs(rd.y), 0.12));
        float checker = filteredChecker(fp.xz / 0.30, fw);
        float gridLine = filteredGrid(fp.xz / 0.30, fw * 1.2, 14.0);
        vec3 floorAlbedo = mix(vec3(0.045, 0.052, 0.064), vec3(0.075, 0.086, 0.102), checker);
        floorAlbedo = mix(floorAlbedo, vec3(0.12, 0.14, 0.17), 0.35 * gridLine);
        float beam = sunShaftProfile(fp) * SHAFT_GAIN;
        float shadowT = 1.0;
        #if DEBUG_MODE != 5 && DEBUG_MODE != 6
        if (beam > 0.002) {
            float sSum = 0.0;
            for (int k = 0; k < 2; k++) {
                sSum += estimateShadow(fp + vec3(0.0, 0.01, 0.0), fragCoord + vec2(37.0 + 19.0 * float(k), 91.0 + 23.0 * float(k)),
                                       mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
            }
            shadowT = 0.5 * sSum;
        }
        #endif
        vec3 floorDirect = SUN_COLOR * max(SUN_DIR.y, 0.0) * (0.06 + 3.2 * beam * shadowT);
        vec3 floorAmbient = vec3(0.10, 0.14, 0.21);
        col = mix(col, floorAlbedo * (floorDirect + floorAmbient), distFade);
    }

    vec2 boxSpan = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tSceneMax);
    vec3 radiance = vec3(0.0);
    vec3 transmittance = vec3(1.0);
    float viewOpticalDepth = 0.0;
    float tFogFirst = 1e9;
    float tFogLast = -1.0;

    if (boxSpan.y > boxSpan.x) {
        ivec3 brick, stepDir;
        vec3 tNext, tDelta;
        brickDdaInit(ro, rd, boxSpan.x, VOL_MIN, VOL_MAX, BRICK_DIMS, brick, stepDir, tNext, tDelta);

        float mu = dot(rd, SUN_DIR);
        float phase = 4.0 * PI * phaseDualHG(mu, 0.72, -0.20, 0.78);
        float jitter = interleavedGradientNoise(floor(fragCoord), iFrame);
        float t = boxSpan.x;
        const float DS = 0.05;

        for (int bIter = zero; bIter < 32; bIter++) {
            if (!brickInBounds(brick, BRICK_DIMS) || t >= boxSpan.y) break;
            float tExit = min(brickDdaNextT(tNext), boxSpan.y);
            float maj = sparseBrickMajorant(brick);
            if (maj <= 1e-6) {
                skippedBricks += 1;
                t = tExit;
            } else {
                float tCur = t + jitter * min(DS, 0.5 * (tExit - t));
                for (int sIter = zero; sIter < 12; sIter++) {
                    if (tCur >= tExit) break;
                    float stepLen = min(DS, tExit - tCur);
                    float tMid = tCur + 0.5 * stepLen;
                    vec3 p = ro + rd * tMid;
                    float sigma = sparseBrickDensity(p, brick);
                    evals += 1;
                    #if DEBUG_MODE == 5 || DEBUG_MODE == 6
                    viewOpticalDepth += sigma * stepLen;
                    #else
                    if (sigma > 0.001) {
                        tFogFirst = min(tFogFirst, tMid);
                        tFogLast = max(tFogLast, tMid);
                        viewOpticalDepth += sigma * stepLen;
                        float shaft = sunShaftProfile(p) * SHAFT_GAIN;
                        vec2 fSeed = fragCoord + vec2(float(bIter * 29 + sIter * 7), 19.0);
                        float shadowT = estimateShadow(p, fSeed, mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                        if (mode != 2 && shaft > 0.05) {
                            shadowT = 0.5 * (shadowT + estimateShadow(p, fSeed + vec2(17.0, 31.0),
                                                                      mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks));
                        }
                        vec3 sunTerm = SUN_COLOR * phase * (0.16 + 2.25 * shaft) * shadowT;
                        vec3 ambientTerm = mix(vec3(0.05, 0.08, 0.13), vec3(0.15, 0.21, 0.30),
                                               saturate((p.y - VOL_MIN.y) / (VOL_MAX.y - VOL_MIN.y)));
                        volumeStep(radiance, transmittance, vec3(sigma), sigma * (sunTerm + ambientTerm), stepLen);
                        if (transmittance.x < 0.015) break;
                    }
                    #endif
                    tCur += stepLen;
                }
                t = tExit;
                if (transmittance.x < 0.015) break;
            }
            brickDdaStep(brick, stepDir, tNext, tDelta);
        }
    }

#if DEBUG_MODE == 0
    // Decoupled smooth multi-substep crepuscular sun shaft across the beam cylinder (zero brick-grid lines).
    vec2 cylSpan = shaftCylinderBounds(ro, rd);
    if (cylSpan.y > cylSpan.x) {
        float tB0 = max(cylSpan.x, 0.0);
        float tB1 = min(cylSpan.y, tSceneMax);
        if (tB1 > tB0) {
            const int BEAM_STEPS = 8;
            float dsBeam = (tB1 - tB0) / float(BEAM_STEPS);
            float beamJitter = interleavedGradientNoise(floor(fragCoord) + vec2(11.0, 29.0), iFrame);
            float mu = dot(rd, SUN_DIR);
            float beamPhase = 4.0 * PI * phaseDualHG(mu, 0.72, -0.20, 0.78);
            int bE = 0, bR = 0, bB = 0, bC = 0, bS = 0;
            for (int k = zero; k < BEAM_STEPS; k++) {
                float tb = tB0 + (float(k) + 0.5 + 0.25 * (beamJitter - 0.5)) * dsBeam;
                vec3 pb = ro + rd * tb;
                float shaft = sunShaftProfile(pb) * SHAFT_GAIN;
                if (shaft > 0.004) {
                    vec2 bSeed = fragCoord + vec2(float(k) * 23.0 + 71.0, 13.0);
                    float s0 = estimateShadow(pb, bSeed, mode, cap, bE, bR, bB, bC, bS);
                    float s1 = (mode == 2) ? s0 : estimateShadow(pb, bSeed + vec2(17.0, 31.0), mode, cap, bE, bR, bB, bC, bS);
                    float beamShadow = 0.5 * (s0 + s1);
                    float viewT = (tFogLast > tFogFirst)
                        ? mix(1.0, transmittance.x, smoothstep(tFogFirst, tFogLast, tb))
                        : 1.0;
                    vec3 airScatter = SUN_COLOR * (0.044 * shaft * beamShadow * (0.4 + 0.6 * beamPhase));
                    radiance += viewT * airScatter * dsBeam;
                }
            }
        }
    }
#elif DEBUG_MODE == 4
    vec3 heat = debugHeat(float(evals) / 140.0);
    if (boundViolations > 0) heat = vec3(1.0, 0.0, 0.2);
    else if (capExits > 0) heat = mix(heat, vec3(0.2, 0.9, 1.0), 0.55);
    return heat;
#elif DEBUG_MODE == 5
    float opacity = 1.0 - exp(-viewOpticalDepth);
    float depthNorm = 1.0 - exp(-0.45 * viewOpticalDepth);
    vec3 backdrop = mix(vec3(0.03, 0.045, 0.07), vec3(0.05, 0.08, 0.12), saturate(0.5 + 0.5 * rd.y));
    if (boxSpan.y > boxSpan.x) backdrop += vec3(0.03, 0.04, 0.06);
    vec3 odColor = mix(vec3(0.08, 0.45, 0.78), vec3(1.0, 0.88, 0.55), depthNorm);
    return mix(backdrop, odColor, opacity);
#elif DEBUG_MODE == 6
    vec2 shaftHit = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, 30.0);
    if (shaftHit.y <= shaftHit.x) return vec3(0.04, 0.05, 0.08);
    float odRef = 0.0;
    int eRef = 0;
    float tRef = traceQuadrature(ro, rd, 30.0, 64, odRef, eRef);
    float tEst = exp(-viewOpticalDepth);
    if (mode != 2) {
        int eEst = 0, rEst = 0, bEst = 0, cEst = 0, sEst = 0;
        if (mode == 1) tEst = traceNaiveRatio(ro, rd, 30.0, cap, fragCoord + vec2(3.0, 11.0), eEst, rEst, bEst, cEst);
        else tEst = traceBrickRatio(ro, rd, 30.0, cap, fragCoord + vec2(3.0, 11.0), eEst, rEst, bEst, cEst, sEst);
        boundViolations += bEst;
        capExits += cEst;
    }
    float diff = abs(tEst - tRef);
    vec3 vis = mix(vec3(0.05, 0.07, 0.11), vec3(0.95, 0.72, 0.15), saturate(diff * 8.0));
    if (boundViolations > 0) vis = vec3(1.0, 0.05, 0.15);
    return vis;
#endif

    return col * transmittance + radiance;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = renderScene(fragCoord);
#if DEBUG_MODE == 0
    col = linearToSrgb(tonemapAgX(col * 1.15)) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
