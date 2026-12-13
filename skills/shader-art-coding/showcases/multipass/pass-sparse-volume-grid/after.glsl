// Channel-free review: evaluate the frozen field analytically in place of the baked lattice. Loop camera shared with after.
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

float sparseFogDensity(vec3 p) {
    return sparseFogDensityExact(p, 1.2) * SIGMA_SCALE;
}

// Conservative tight analytical majorant for a 0.30^3 brick around the animated curling strand envelopes.
float sparseBrickMajorant(ivec3 brick) {
    vec3 brickSize = (VOL_MAX - VOL_MIN) / vec3(BRICK_DIMS);
    vec3 bMin = VOL_MIN + vec3(brick) * brickSize;
    vec3 bMax = bMin + brickSize;
    if (bMax.y < -0.65 || bMin.y > 1.45) return 0.0;
    if (bMin.x >= -0.82 && bMax.x <= 0.82) return 0.0;
    float ang = TAU * fract(1.2 / 3.0);
    vec3 c = 0.5 * (bMin + bMax);

    vec2 dBox1 = max(abs(c.xz - strandCenter1(c.y, ang)) - 0.5 * brickSize.xz - vec2(0.052, 0.035), vec2(0.0));
    float yMax1 = smoothstep(-0.60, -0.25, bMax.y) * (1.0 - smoothstep(1.05, 1.45, bMin.y));
    float envMax1 = (1.0 - smoothstep(0.03, 0.36, length(dBox1))) * yMax1;

    vec2 dBox2 = max(abs(c.xz - strandCenter2(c.y, ang)) - 0.5 * brickSize.xz - vec2(0.052, 0.035), vec2(0.0));
    float yMax2 = smoothstep(-0.65, -0.30, bMax.y) * (1.0 - smoothstep(0.95, 1.35, bMin.y));
    float envMax2 = (1.0 - smoothstep(0.03, 0.36, length(dBox2))) * yMax2;

    float envMax = max(envMax1, envMax2);
    if (envMax <= 1e-6) return 0.0;
    return SIGMA_T_MAX * SIGMA_SCALE * envMax;
}

float sparseBrickDensity(vec3 p, ivec3 brick) {
    return sparseFogDensity(p);
}

// Radial beam profile around the sun shaft axis passing through SHAFT_ORIGIN along -SUN_DIR.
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
    float ign = interleavedGradientNoise(floor(seed), iFrame % 180);
    float jitter = hash12(floor(seed * 0.25) + vec2(float(stepIdx), float((iFrame % 180) % 64)));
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

// An aperture measured in the plane normal to the shaft. All rays parallel
// to SUN_DIR see the same slit pattern. The moving shutter rotates about that axis.
float aperture(vec3 p, float cycle) {
    vec3 across = normalize(vec3(SUN_DIR.y,-SUN_DIR.x,0.0));
    float roll = 0.06*sin(cycle);
    float h = dot(p-SHAFT_ORIGIN, across*cos(roll)+cross(SUN_DIR,across)*sin(roll));
    float broad = exp(-95.0*(h+0.046)*(h+0.046));
    float slits = exp(-1850.0*(h-0.113)*(h-0.113))
                + 0.58*exp(-8400.0*(h-0.163)*(h-0.163))
                + 0.70*exp(-2850.0*(h+0.205)*(h+0.205));
    return sunShaftProfile(p)*(0.12 + 1.7*broad + 2.2*slits);
}

// Periodic material coordinates: a rising helix, distorted at three scales.
// Only scattering changes. Both shadow and camera extinction use unmodified sigma.
float veil(vec3 p, float cycle) {
    vec2 c = strandCenter1(p.y,TAU*0.4);
    if (p.x>0.0) c = strandCenter2(p.y,TAU*0.4);
    float z = p.z-c.y;
    float x = p.x-c.x + sign(p.x)*0.32*z;
    float y = p.y+0.09*z;
    float a = 5.2*y-cycle + 2.4*x + sign(p.x);
    vec3 q = vec3(x*3.1 + 0.17*sin(3.6*y-cycle), 0.57*cos(a), 0.57*sin(a));
    q += vec3(6.1*sign(p.x),0.43*y,0.35*z);
    float curl = gradientNoise(q*1.55);
    vec3 v = q + vec3(0.52,-0.29,0.42)*curl;
    float roll = gradientNoise(v*3.2);
    v += vec3(0.16,0.15,-0.06)*roll;
    float ridge = gradientNoise(v*2.1) + 0.26*gradientNoise(v*6.4) + 0.10*gradientNoise(v*14.0);
    return 0.015 + 0.24*smoothstep(-0.08,0.18,ridge) + 0.745*exp(-23.0*abs(ridge));
}

// Thin layers of drifting particles. Intersect in world space before projecting
// into cells. Centre offset + orbit + kernel support fit within each cell.
vec3 dust(vec3 ro, vec3 rd, float cycle, float stopT, float firstT, float lastT, float T) {
    vec3 sum = vec3(0.0);
    for (int i=0; i<6; ++i) {
        float layer = float(i);
        float t = (ro.z + 0.38 - 0.16*layer)/max(0.001,-rd.z);
        if (t >= stopT) continue;
        vec3 p = ro + rd*t;
        float size = 0.059 + layer*0.006;
        vec2 pos = p.xy/size;
        vec2 id = floor(pos);
        vec3 r = hash33(vec3(id, layer+29.0));
        float a = cycle + 6.283185*r.z + 2.2*p.z;
        vec2 center = 0.5 + (r.xy-0.5)*0.52 + vec2(0.09*cos(a),0.10*sin(a));
        vec2 delta = (fract(pos)-center)*size;
        float radius = 0.0013 + 0.0019*r.z*r.z;
        float variance = radius*radius + pow(t/(2.93*iResolution.y),2.0);
        float energy = radius*radius/variance*exp(-dot(delta,delta)/variance);
        energy *= 1.0-smoothstep(0.095,0.135,length(delta)/size);
        float visibility = lastT>firstT ? mix(1.0,T,smoothstep(firstT,lastT,t)) : 1.0;
        float lit = aperture(p,cycle)*SHAFT_GAIN;
        sum += energy*visibility*(vec3(0.010,0.023,0.037)*exp(-2.2*abs(p.y))
                           + vec3(2.1,1.15,0.35)*lit)*smoothstep(0.38,0.96,r.x);
    }
    return sum;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float orbit = TAU * fract(iTime / 3.0);
    vec3 ro = vec3(0.46*sin(orbit), 0.63 + 0.09*cos(orbit), 4.05);
    mat3 cam = cameraMatrix(ro, vec3(0.0, 0.22, 0.0), 0.0);
    vec3 rd = cameraRay(cam, uv, 2.93);

    int mode = int(floor(TRANSPORT_MODE + 0.5));
    int cap = clamp(int(floor(WORK_CAP + 0.5)), 8, 256);
    int zero = min(iFrame, 0);

    float haze = exp(-5.0*abs(rd.y+0.08));
    vec3 col = vec3(0.0009,0.0022,0.005) + vec3(0.004,0.014,0.024)*haze;
    col += vec3(0.046,0.014,0.002)*exp(-4.7*length(rd.xy-vec2(-0.60,0.12)));
    float tFloor = iPlane(ro, rd, vec3(0.0,1.0,0.0), -FLOOR_Y);
    float tSceneMax = tFloor > 0.0 ? tFloor : 30.0;
    int evals = 0, randomEvents = 0, boundViolations = 0, capExits = 0, skippedBricks = 0;
    if (tFloor > 0.0) {
        vec3 fp = ro + rd*tFloor;
        vec2 fw = vec2(2.0*tFloor/(2.93*iResolution.y*max(abs(rd.y),0.03)));
        float seam = filteredGrid(fp.xz/0.30,fw/0.30,22.0);
        float tile = mix(hash12(floor(fp.xz/0.30)),0.5,smoothstep(0.025,0.095,fw.y));
        float rough = fbm(fp.xz*vec2(6.0,38.0),4,2.1,0.55);
        float polish = smoothstep(-0.36,0.4,fbm(fp.xz*vec2(3.0,9.0),3,2.2,0.6));
        vec3 stone = vec3(0.006,0.013,0.02)*(0.40+0.46*tile+0.32*rough);
        // Broad rough-surface lobes under the two suspended columns.
        vec3 mirrorDir = reflect(rd,vec3(0.0,1.0,0.0));
        vec3 hit = fp + mirrorDir*(fp.z/max(0.001,-mirrorDir.z));
        float m = abs(hit.x)-1.39+0.14*rough;
        float lobe = exp(-m*m*9.0-2.9*abs(hit.y+0.12))*smoothstep(-0.2,0.3,fp.z);
        vec3 spill = mix(vec3(0.10,0.44,0.74),vec3(1.6,0.54,0.11),smoothstep(0.2,1.8,fp.x));
        stone += spill*lobe*polish*exp(2.4*rough);
        stone += vec3(0.14,0.06,0.018)*exp(-1.6*length(fp.xz-vec2(2.2,0.0)))*SHAFT_GAIN;
        stone *= 1.0-0.80*seam;
        col = mix(col,stone,exp(-0.009*tFloor*tFloor));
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
        float jitter = interleavedGradientNoise(floor(fragCoord), 0);
        float t = boxSpan.x;


        for (int bIter = zero; bIter < 32; bIter++) {
            if (!brickInBounds(brick, BRICK_DIMS) || t >= boxSpan.y) break;
            float tExit = min(brickDdaNextT(tNext), boxSpan.y);
            float maj = sparseBrickMajorant(brick);
            if (maj <= 1e-6) {
                skippedBricks += 1;
                t = tExit;
            } else {
                // Stratify inside each segment without losing its prefix at a brick boundary.
                float tCur = t;
                const float pitch = 0.017;
                for (int sIter = zero; sIter < 32; sIter++) {
                    if (tCur >= tExit) break;
                    float stepLen = min(pitch, tExit - tCur);
                    float tMid = tCur + (0.45 + 0.10*jitter)*stepLen;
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
                        float shaft = aperture(p,orbit) * SHAFT_GAIN;
                        vec2 fSeed = fragCoord + vec2(float(bIter * 29 + sIter * 7), 19.0);
                        float shadowT = estimateShadow(p, fSeed, mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                        if (mode != 2 && shaft > 0.05) {
                            shadowT = 0.5 * (shadowT + estimateShadow(p, fSeed + vec2(17.0, 31.0),
                                                                      mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks));
                        }
                        float fold = veil(p,orbit);
                        vec3 sunTerm = vec3(14.5,5.2,0.98)*phase*(0.042+2.7*shaft)*shadowT;
                        float flank = p.x < 0.0 ? -1.37-p.x : p.x-1.40;
                        vec3 ambientTerm = vec3(0.27,1.27,2.48)*(0.63+0.48*p.y)*exp(2.4*flank);
                        sunTerm *= fold;
                        ambientTerm *= fold;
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
            const int BEAM_STEPS = 24;
            float dsBeam = (tB1 - tB0) / float(BEAM_STEPS);
            float beamJitter = interleavedGradientNoise(floor(fragCoord) + vec2(11.0, 29.0), 0);
            float mu = dot(rd, SUN_DIR);
            float beamPhase = 4.0 * PI * phaseDualHG(mu, 0.72, -0.20, 0.78);
            int bE = 0, bR = 0, bB = 0, bC = 0, bS = 0;
            for (int k = zero; k < BEAM_STEPS; k++) {
                float tb = tB0 + (float(k) + 0.5 + 0.25 * (beamJitter - 0.5)) * dsBeam;
                vec3 pb = ro + rd * tb;
                float shaft = aperture(pb,orbit) * SHAFT_GAIN;
                if (shaft > 0.004) {
                    vec2 bSeed = fragCoord + vec2(float(k) * 23.0 + 71.0, 13.0);
                    float s0 = estimateShadow(pb, bSeed, mode, cap, bE, bR, bB, bC, bS);
                    float s1 = (mode == 2) ? s0 : estimateShadow(pb, bSeed + vec2(17.0, 31.0), mode, cap, bE, bR, bB, bC, bS);
                    float beamShadow = 0.5 * (s0 + s1);
                    // Low-order indirect fill in the air behind a strand.
                    beamShadow = 0.12 + 0.88*beamShadow;
                    float viewT = (tFogLast > tFogFirst)
                        ? mix(1.0, transmittance.x, smoothstep(tFogFirst, tFogLast, tb))
                        : 1.0;
                    vec3 airScatter = vec3(9.2,3.1,0.57) * (0.069 * shaft * beamShadow * (0.4 + 0.6 * beamPhase));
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

    radiance += dust(ro,rd,orbit,tSceneMax,tFogFirst,tFogLast,transmittance.x);
    return col * transmittance + radiance;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = renderScene(fragCoord);
#if DEBUG_MODE == 0
    col = linearToSrgb(tonemapAgX(col * 1.15)) + ditherTPDF(fragCoord, iFrame % 180);
#endif
    fragColor = vec4(col, 1.0);
}
