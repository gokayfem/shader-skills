

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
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

// ---- shader ----
const vec3  VOL_MIN = vec3(-2.4, -0.8, -1.2);
const vec3  VOL_MAX = vec3(2.4, 1.6, 1.2);
const ivec3 BRICK_DIMS = ivec3(16, 8, 8);
const float SIGMA_T_MAX = 6.5;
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
// Shared grid layout for the 64x32x32 discretized sparse-volume scene (65x33x33 sample lattice + 16x8x8 brick majorants).
const ivec3 GRID_CELLS = ivec3(64, 32, 32);
const ivec3 SAMPLE_DIMS = ivec3(65, 33, 33);
const int BRICK_SIZE = 4;
const int SAMPLE_SLICES_PER_ROW = 7; // 7 * 65 = 455 px wide, ceil(33/7) * 33 = 165 px tall
const int BRICK_SLICES_PER_ROW = 8;  // 8 * 16 = 128 px wide, ceil(8/8) * 8 = 8 px tall
const int BRICK_Y_OFFSET = 165;
const float VOL_REF_TIME = 1.2;

// Buffer A: bakes the 65x33x33 density lattice (y < 165) and +1-padded 16x8x8 brick majorants (165 <= y < 173).
// Bind Buffer A to its own channel 0 (RGBA32F, NEAREST, CLAMP_TO_EDGE) so it bakes once and caches across frames.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 size = ivec2(iResolution.xy);
    ivec2 px = ivec2(fragCoord);
    ivec2 marker = max(size - 1, ivec2(0));
    if (iFrame > 0 && all(equal(texelFetch(iChannel0, marker, 0).rg, vec2(size)))) {
        fragColor = texelFetch(iChannel0, px, 0);
        return;
    }
    if (all(equal(px, marker))) {
        fragColor = vec4(vec2(size), 0.0, 1.0);
        return;
    }
    if (px.x < SAMPLE_SLICES_PER_ROW * SAMPLE_DIMS.x && px.y < BRICK_Y_OFFSET) {
        int sx = px.x / SAMPLE_DIMS.x;
        int sy = px.y / SAMPLE_DIMS.y;
        int z = sy * SAMPLE_SLICES_PER_ROW + sx;
        if (z < SAMPLE_DIMS.z) {
            ivec3 node = ivec3(px.x % SAMPLE_DIMS.x, px.y % SAMPLE_DIMS.y, z);
            vec3 wp = mix(VOL_MIN, VOL_MAX, vec3(node) / vec3(GRID_CELLS));
            fragColor = vec4(sparseFogDensityExact(wp, VOL_REF_TIME), 0.0, 0.0, 1.0);
            return;
        }
    }
    if (px.x < BRICK_SLICES_PER_ROW * BRICK_DIMS.x && px.y >= BRICK_Y_OFFSET && px.y < BRICK_Y_OFFSET + BRICK_DIMS.y) {
        int bx = px.x % BRICK_DIMS.x;
        int by = px.y - BRICK_Y_OFFSET;
        int bz = px.x / BRICK_DIMS.x;
        if (bz < BRICK_DIMS.z) {
            ivec3 baseNode = ivec3(bx, by, bz) * BRICK_SIZE;
            float bMax = 0.0;
            float bMin = 1e9;
            // Rigorous majorant over all (BRICK_SIZE + 1)^3 = 125 corners of trilinear cells overlapping this brick.
            for (int dz = 0; dz <= BRICK_SIZE; dz++)
            for (int dy = 0; dy <= BRICK_SIZE; dy++)
            for (int dx = 0; dx <= BRICK_SIZE; dx++) {
                ivec3 node = clamp(baseNode + ivec3(dx, dy, dz), ivec3(0), GRID_CELLS);
                vec3 wp = mix(VOL_MIN, VOL_MAX, vec3(node) / vec3(GRID_CELLS));
                float d = sparseFogDensityExact(wp, VOL_REF_TIME);
                bMax = max(bMax, d);
                bMin = min(bMin, d);
            }
            fragColor = vec4(bMax, bMin, bMax > 1e-6 ? 1.0 : 0.0, 1.0);
            return;
        }
    }
    fragColor = vec4(0.0, 0.0, 0.0, 1.0);
}
