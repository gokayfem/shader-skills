#define LEAF_TRANSFER_ATLAS 1
// Relightable transfer for a curled botanical leaf with rolled margins, 3-tier sculpted venation,
// self-shadowing, chlorophyll green crease bounce, and thin-leaf front/back translucent transmission.
// @render time=1.2
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=6
#define DEBUG_MODE 0 // 1 direct-only, 2 indirect-only, 3 reference, 4 coarse proxy, 5 order-3 SH, 6 error heatmap

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;
// Squared length.
float dot2(vec2 v) { return dot(v, v); }
float dot2(vec3 v) { return dot(v, v); }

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
// Exact distance to Voronoi cell borders, found in two passes: nearest point, then nearest bisector. Returns vec3(borderDistance, vectorToNearestPoint). Unlike F2-F1, the border distance is a true distance, so lines have constant width.
vec3 voronoiBorder(vec2 p, float jitter) {
    vec2 ip = floor(p), fp = fract(p);
    vec2 mg = vec2(0.0), mr = vec2(0.0);
    float md = 8.0;
    for (int j = -1; j <= 1; j++)
    for (int i = -1; i <= 1; i++) {
        vec2 g = vec2(float(i), float(j));
        vec2 r = g + jitter * hash22(ip + g) - fp;
        float d = dot(r, r);
        if (d < md) { md = d; mr = r; mg = g; }
    }
    md = 8.0;
    for (int j = -2; j <= 2; j++)
    for (int i = -2; i <= 2; i++) {
        vec2 g = mg + vec2(float(i), float(j));
        vec2 r = g + jitter * hash22(ip + g) - fp;
        if (dot2(mr - r) > 1e-5) {
            md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
        }
    }
    return vec3(md, mr);
}

// ---- shader-skills library: sdf3d ----
// Capsule: segment a-b swept by radius r.
float sdCapsule(vec3 p, vec3 a, vec3 b, float r) {
    vec3 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h) - r;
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

// ---- shader-skills library: transfer ----
// Real orthonormal Spherical Harmonics basis for bands L=0 and L=1 (4 coefficients).
vec4 shBasisL1(vec3 d) {
    return vec4(0.28209479, 0.48860251 * d.y, 0.48860251 * d.z, 0.48860251 * d.x);
}
// Real orthonormal Spherical Harmonics basis through order 2 (L=0..2, 9 coefficients packed as b0, b1, b2).
void shBasisL2(vec3 d, out vec4 b0, out vec4 b1, out float b2) {
    b0 = shBasisL1(d);
    b1 = vec4(
        1.09254843 * d.x * d.y,
        1.09254843 * d.y * d.z,
        0.31539157 * (3.0 * d.z * d.z - 1.0),
        1.09254843 * d.x * d.z
    );
    b2 = 0.54627422 * (d.x * d.x - d.y * d.y);
}
// Real orthonormal Spherical Harmonics band L=3 basis (7 extra coefficients packed as b3a, b3b). Pair with shBasisL2 for full order-3 (16-coefficient) directional transfer.
void shBasisL3(vec3 d, out vec4 b3a, out vec3 b3b) {
    float xx = d.x * d.x, yy = d.y * d.y, zz = d.z * d.z;
    float fz = 5.0 * zz - 1.0;
    b3a = vec4(
        0.59004359 * d.y * (3.0 * xx - yy),
        2.89061144 * d.x * d.y * d.z,
        0.45704580 * d.y * fz,
        0.37317633 * d.z * (5.0 * zz - 3.0)
    );
    b3b = vec3(
        0.45704580 * d.x * fz,
        1.44530572 * d.z * (xx - yy),
        0.59004359 * d.x * (xx - 3.0 * yy)
    );
}
// Evaluate a scalar order-2 SH signal with Hanning-style band damping (window in [0,1]; 1 = unwindowed). Lowering window suppresses Gibbs ringing and negative lobes under bright grazing lights at the cost of softness.
float shEvalL2Windowed(vec3 d, vec4 c0, vec4 c1, float c2, float window) {
    float w = clamp(window, 0.0, 1.0);
    float w1 = 0.5 + 0.5 * w;
    vec4 b0, b1;
    float b2;
    shBasisL2(d, b0, b1, b2);
    return c0.x * b0.x + w1 * dot(c0.yzw, b0.yzw) + w * (dot(c1, b1) + c2 * b2);
}
// Evaluate a scalar order-3 real Spherical Harmonics signal (16 coefficients) at unit direction d.
float shEvalL3(vec3 d, vec4 c0, vec4 c1, float c2, vec4 c3a, vec3 c3b) {
    vec4 b0, b1, b3a;
    float b2;
    vec3 b3b;
    shBasisL2(d, b0, b1, b2);
    shBasisL3(d, b3a, b3b);
    return dot(c0, b0) + dot(c1, b1) + c2 * b2 + dot(c3a, b3a) + dot(c3b, b3b);
}
// Analytic order-2 SH projection of an unoccluded clamped cosine lobe max(dot(n, w), 0) (artist units). Useful as an analytic diffuse reference and for validating SH reconstruction accuracy.
void shProjectLambertL2(vec3 n, out vec4 c0, out vec4 c1, out float c2) {
    vec4 b0, b1;
    float b2;
    shBasisL2(n, b0, b1, b2);
    // Zonal harmonic weights for max(cos(theta), 0): A0 = pi, A1 = 2*pi/3, A2 = pi/4.
    c0 = vec4(3.14159265 * b0.x, 2.09439510 * b0.yzw);
    c1 = 0.78539816 * b1;
    c2 = 0.78539816 * b2;
}
// Beer-Lambert thin-leaf chlorophyll transmittance attenuated by a normalized vein/thickness mask in [0,1].
vec3 leafBeerTransmittance(vec3 baseTrans, vec3 absorbRate, float thicknessMask) {
    float m = max(thicknessMask, 0.0);
    return max(baseTrans, vec3(0.0)) * exp(-m * max(absorbRate, vec3(0.0)));
}
// Select front or back transfer radiance for a thin two-sided surface and clamp optional negative ringing. Pass minValue = 0.0 for physical display, or a negative sentinel when inspecting raw SH negative lobes.
vec3 shThinLeafTransfer(vec3 frontTransfer, vec3 backTransfer, bool isFront, float minValue) {
    vec3 raw = isFront ? frontTransfer : backTransfer;
    return max(raw, vec3(minValue));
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
// Natural (cos^4) vignette for a pinhole camera: uv is the screen point, focal the camera focal length. Wider lenses vignette more. Multiply HDR color before tonemapping.
float vignette(vec2 uv, float focal) {
    float f2 = focal * focal;
    float k = f2 / (f2 + dot(uv, uv));
    return k * k;
}
// Triangular-PDF dither of +-1 LSB for 8-bit output. Add AFTER linearToSrgb, right before writing fragColor.
vec3 ditherTPDF(vec2 fragCoord, int frame) {
    vec2 r = hash22(vec2(floor(fragCoord) + 7919.0 * float(frame % 1024)));
    return vec3((r.x + r.y - 1.0) / 255.0);
}

// ---- shader ----
const float LAMP_ANGLE = 0.0;
const float LAMP_POWER = 2.2;
const float CAMERA_ARC = 0.72;
const float SH_WINDOW = 1.0;

// ---- Canonical curled-leaf geometry & optics (Detailing Loop 03 shared contract) ----

float leafXMid(float u) {
    return 0.035 * sin(u * PI * 1.25 - 0.25);
}

float leafYArch(float u) {
    float du = u - 0.42;
    return -0.20 * du * du + 0.045 * sin(u * PI * 1.4);
}

float leafHalfWidth(float u) {
    float uc = clamp(u, 0.0, 1.0);
    float s = max(sin(pow(max(uc, 1e-6), 0.78) * PI), 0.0);
    return 0.48 * pow(s, 0.80) * (1.0 + 0.03 * sin(uc * 12.0));
}

float leafCurlFactor(float u) {
    return 0.58 + 0.42 * sin(clamp(u, 0.0, 1.0) * PI);
}

float leafYFold(float lx, float u, float v) {
    const float rc = 0.048;
    float curl = leafCurlFactor(u);
    float ax = abs(lx);
    float q = abs(v);
    float roll = smoothstep(0.74, 1.0, q);
    float crease = 0.98 * (sqrt(lx * lx + rc * rc) - rc);
    float involute = 0.34 * pow(max(ax / 0.48, 1e-6), 2.7);
    float asym = 0.045 * (lx / 0.48) * smoothstep(0.0, 0.35, ax);
    float rimRoll = 0.042 * roll * roll * (1.0 - 0.35 * roll);
    float sgn = lx >= 0.0 ? 1.0 : -1.0;
    float wave = 0.018 * sin(u * 13.0 + 0.7 * sgn) * v * v;
    return curl * (crease + involute + asym + rimRoll) + wave;
}

float leafSheetY(vec2 xz, out float u, out float v, out bool inside) {
    u = clamp((xz.y + 0.80) / 1.60, 0.0, 1.0);
    float w = leafHalfWidth(u);
    float lx = xz.x - leafXMid(u);
    v = clamp(lx / max(w, 1e-4), -1.0, 1.0);
    inside = (xz.y >= -0.80) && (xz.y <= 0.80) && (abs(lx) <= w) && (w > 1e-4);
    return leafYArch(u) + leafYFold(lx, u, v);
}

vec3 leafPos(float u, float v) {
    float w = leafHalfWidth(u);
    float lx = v * w;
    return vec3(leafXMid(u) + lx, leafYArch(u) + leafYFold(lx, u, v), -0.80 + 1.60 * u);
}

vec3 leafNormal(float u, float v) {
    const float e = 1e-3;
    vec3 du = leafPos(min(u + e, 1.0), v) - leafPos(max(u - e, 0.0), v);
    vec3 dv = leafPos(u, min(v + e, 1.0)) - leafPos(u, max(v - e, -1.0));
    du *= inversesqrt(max(dot(du, du), 1e-12));
    dv *= inversesqrt(max(dot(dv, dv), 1e-12));
    vec3 n = cross(du, dv);
    return n * inversesqrt(max(dot(n, n), 1e-12));
}

// Fast venation & optics for indirect bounce rays and GPU baker (no Voronoi cell loops)
void leafOpticsBounce(float u, float v, out vec3 rhoFront, out vec3 rhoBack, out vec3 tau) {
    float w = leafHalfWidth(u);
    float lx = v * w;
    float q = abs(v);
    float sgnV = v >= 0.0 ? 1.0 : -1.0;
    float bladeEnv = smoothstep(0.02, 0.11, u) * (1.0 - smoothstep(0.89, 0.99, u));
    float midW = mix(0.032, 0.0065, pow(clamp(u, 0.0, 1.0), 0.85));
    float midrib = exp(-(lx * lx) / max(midW * midW, 1e-7)) * smoothstep(-0.01, 0.04, u) * (1.0 - smoothstep(0.94, 1.01, u));
    float archPhase = u * 11.0 - 0.92 * pow(max(q, 1e-5), 1.32) - 0.14 * sgnV;
    float secDist = abs(fract(archPhase) - 0.5);
    float secW = mix(0.056, 0.024, q);
    float secVein = exp(-(secDist * secDist) / max(secW * secW, 1e-7))
        * bladeEnv * smoothstep(0.03, 0.12, q) * (1.0 - smoothstep(0.84, 0.97, q));
    float rimBead = exp(-pow((1.0 - q) / 0.072, 2.0)) * smoothstep(0.01, 0.08, u) * (1.0 - smoothstep(0.94, 1.0, u));
    float veinMask = clamp(max(midrib, 0.68 * secVein), 0.0, 1.0);
    float veinOpt = clamp(midrib * 1.15 + secVein * 0.68 + rimBead * 0.32, 0.0, 1.45);
    float marginShade = 1.0 - 0.12 * smoothstep(0.62, 0.96, q);
    float mottle = 0.965 + 0.035 * sin(u * 23.0 + v * 17.0) * cos(u * 13.0 - v * 19.0);
    float tint = marginShade * mottle;
    vec3 fBase = mix(vec3(0.088, 0.39, 0.044), vec3(0.22, 0.45, 0.082), veinMask);
    rhoFront = mix(fBase, vec3(0.15, 0.41, 0.062), 0.32 * rimBead) * tint;
    vec3 bBase = mix(vec3(0.15, 0.39, 0.105), vec3(0.25, 0.46, 0.135), veinMask);
    rhoBack = mix(bBase, vec3(0.19, 0.41, 0.095), 0.28 * rimBead) * tint;
    tau = leafBeerTransmittance(vec3(0.17, 0.44, 0.042), vec3(2.1, 1.55, 2.7), veinOpt);
}

// Smooth macro/meso vein + C-infinity bullate pillow + rolled rim height (zero Voronoi; cheap to differentiate)
float leafMacroRelief(float u, float v, bool isFront, out float midrib, out float secVein, out float loopVein, out float rimBead) {
    float w = leafHalfWidth(u);
    float lx = v * w;
    float q = abs(v);
    float sgnV = v >= 0.0 ? 1.0 : -1.0;
    float bladeEnv = smoothstep(0.02, 0.11, u) * (1.0 - smoothstep(0.89, 0.99, u));

    float midW = mix(0.032, 0.0065, pow(clamp(u, 0.0, 1.0), 0.85));
    midrib = exp(-(lx * lx) / max(midW * midW, 1e-7)) * smoothstep(-0.01, 0.04, u) * (1.0 - smoothstep(0.94, 1.01, u));
    float dGroove = abs(lx) - midW * 1.18;
    float midGroove = exp(-(dGroove * dGroove) / max(0.30 * midW * midW, 1e-7)) * bladeEnv;

    float archPhase = u * 11.0 - 0.92 * pow(max(q, 1e-5), 1.32) - 0.14 * sgnV;
    float fPhase = fract(archPhase);
    float secDist = abs(fPhase - 0.5);
    float secW = mix(0.056, 0.024, q);
    float secEnv = bladeEnv * smoothstep(0.03, 0.12, q) * (1.0 - smoothstep(0.84, 0.97, q));
    secVein = exp(-(secDist * secDist) / max(secW * secW, 1e-7)) * secEnv;
    float loopDist = abs(q - 0.86 - 0.018 * sin(archPhase * TAU));
    loopVein = exp(-(loopDist * loopDist) / 0.00075) * bladeEnv * 0.24;
    float pillow = (0.5 + 0.5 * cos(fPhase * TAU)) * secEnv;

    rimBead = exp(-pow((1.0 - q) / 0.072, 2.0)) * smoothstep(0.01, 0.08, u) * (1.0 - smoothstep(0.94, 1.0, u));
    float rimTuck = exp(-pow((q - 0.885) / 0.042, 2.0)) * bladeEnv;

    float hFront = 0.013 * midrib - 0.0065 * midGroove + 0.0045 * pillow - 0.0040 * secVein - 0.0012 * loopVein
        + 0.0125 * rimBead - 0.0030 * rimTuck;
    float hBack = 0.022 * midrib + 0.0075 * secVein + 0.0020 * loopVein - 0.0020 * pillow + 0.010 * rimBead;
    return isFront ? hFront : hBack;
}

// Primary-hit 3-tier botanical optics + single-pass Voronoi tertiary/areole gradient (1 Voronoi call per tier)
void leafOpticsPrimary(
    float u, float v, bool isFront,
    out vec3 rhoFront, out vec3 rhoBack, out vec3 tau, out float veinMask, out float rimMask, out float hMacro, out vec2 areoleGrad
) {
    float midrib, secVein, loopVein, rimBead;
    hMacro = leafMacroRelief(u, v, isFront, midrib, secVein, loopVein, rimBead);
    float q = abs(v);
    float bladeEnv = smoothstep(0.02, 0.11, u) * (1.0 - smoothstep(0.89, 0.99, u));
    float tertEnv = bladeEnv * smoothstep(0.05, 0.16, q) * (1.0 - smoothstep(0.86, 0.98, q));

    // Single voronoiBorder call per tier returns both edge distance (.x) and cell center vector (.yz)
    vec3 c1 = voronoiBorder(vec2(u * 26.0, v * 15.0 + 0.35 * sin(u * 9.0)), 0.85);
    vec3 c2 = voronoiBorder(vec2(u * 52.0 + 3.7, v * 30.0 - 2.1), 0.80);
    float tertVein = (1.0 - smoothstep(0.0, 0.095, c1.x)) * tertEnv;
    float areoleVein = (1.0 - smoothstep(0.0, 0.085, c2.x)) * tertEnv * 0.38;
    // Analytic micro-dome tilt directly from cell vector c1.yz (zero extra Voronoi calls!)
    areoleGrad = c1.yz * (smoothstep(0.02, 0.25, c1.x) * (1.0 - smoothstep(0.30, 0.70, c1.x)) * tertEnv * (isFront ? 0.085 : -0.04));

    veinMask = clamp(max(midrib, max(0.68 * secVein, loopVein)), 0.0, 1.0);
    rimMask = rimBead;
    float veinOpt = clamp(midrib * 1.15 + secVein * 0.68 + loopVein * 0.38 + tertVein * 0.30 + areoleVein * 0.16 + rimBead * 0.32, 0.0, 1.45);

    float marginShade = 1.0 - 0.12 * smoothstep(0.62, 0.96, q);
    float mottle = 0.965 + 0.035 * sin(u * 23.0 + v * 17.0) * cos(u * 13.0 - v * 19.0);
    float micro = 0.975 + 0.025 * gradientNoise(vec2(u * 24.0, v * 16.0));
    float tint = marginShade * mottle * micro;

    vec3 fBase = mix(vec3(0.088, 0.39, 0.044), vec3(0.22, 0.45, 0.082), veinMask);
    fBase = mix(fBase, vec3(0.15, 0.41, 0.062), 0.32 * rimBead);
    rhoFront = fBase * tint;

    vec3 bBase = mix(vec3(0.15, 0.39, 0.105), vec3(0.25, 0.46, 0.135), veinMask);
    bBase = mix(bBase, vec3(0.19, 0.41, 0.095), 0.28 * rimBead);
    rhoBack = bBase * tint;

    tau = leafBeerTransmittance(vec3(0.17, 0.44, 0.042), vec3(2.1, 1.55, 2.7), veinOpt);
}

// ---- Exact AABB-bounded ray-sheet intersection + bisection ----

vec2 leafAABB(vec3 ro, vec3 rd) {
    vec3 inv = 1.0 / (rd + vec3(lessThan(abs(rd), vec3(1e-7))) * 1e-7);
    vec3 t0 = (vec3(-0.56, -0.18, -0.81) - ro) * inv;
    vec3 t1 = (vec3(0.59, 0.92, 0.81) - ro) * inv;
    vec3 tsm = min(t0, t1);
    vec3 tbg = max(t0, t1);
    return vec2(max(max(tsm.x, tsm.y), tsm.z), min(min(tbg.x, tbg.y), tbg.z));
}

bool intersectLeaf(vec3 ro, vec3 rd, float tMin, int steps, out float tHit, out float uHit, out float vHit, out bool isFront) {
    vec2 box = leafAABB(ro, rd);
    float tStart = max(box.x, tMin);
    if (box.y <= tStart + 1e-5) return false;
    float dt = (box.y - tStart) / float(steps);
    float u0, v0;
    bool ins0;
    vec3 pPrev = ro + rd * tStart;
    float gPrev = pPrev.y - leafSheetY(pPrev.xz, u0, v0, ins0);
    float tPrev = tStart;
    for (int i = 1; i <= 48; i++) {
        if (i > steps) break;
        float tCur = tStart + dt * float(i);
        vec3 pCur = ro + rd * tCur;
        float uc, vc;
        bool insc;
        float gCur = pCur.y - leafSheetY(pCur.xz, uc, vc, insc);
        if (gPrev * gCur <= 0.0 || abs(gCur) < 1e-5) {
            float a = tPrev, b = tCur, ga = gPrev;
            float um = uc, vm = vc;
            bool insm = insc;
            for (int k = 0; k < 6; k++) {
                float m = 0.5 * (a + b);
                vec3 pm = ro + rd * m;
                float gm = pm.y - leafSheetY(pm.xz, um, vm, insm);
                if (ga * gm <= 0.0) {
                    b = m;
                } else {
                    a = m;
                    ga = gm;
                }
            }
            float tm = 0.5 * (a + b);
            vec3 pm = ro + rd * tm;
            leafSheetY(pm.xz, um, vm, insm);
            if (insm) {
                tHit = tm;
                uHit = um;
                vHit = vm;
                isFront = dot(rd, leafNormal(um, vm)) < 0.0;
                return true;
            }
        }
        tPrev = tCur;
        gPrev = gCur;
    }
    return false;
}

float leafVisibility(vec3 p, vec3 n, vec3 lDir, int steps) {
    float th, uh, vh;
    bool fr;
    return intersectLeaf(p + n * 0.011, lDir, 0.008, steps, th, uh, vh, fr) ? 0.0 : 1.0;
}

// Graceful curved petiole stem joining the leaf base at z = -0.80
float sdPetiole(vec3 p) {
    vec3 a = vec3(leafXMid(0.0), leafYArch(0.0) - 0.004, -0.78);
    vec3 b = vec3(leafXMid(0.0) - 0.025, leafYArch(0.0) - 0.14, -1.10);
    float s = clamp((-0.78 - p.z) / 0.32, 0.0, 1.0);
    float rad = mix(0.020, 0.015, s) + 0.004 * smoothstep(0.75, 1.0, s);
    return sdCapsule(p, a, b, rad);
}

bool tracePetiole(vec3 ro, vec3 rd, float maxT, out float tHit, out vec3 nHit) {
    float t = 0.05;
    for (int i = 0; i < 36; i++) {
        vec3 p = ro + rd * t;
        float d = sdPetiole(p);
        if (d < 0.0012) {
            tHit = t;
            vec2 e = vec2(0.002, -0.002);
            nHit = normalize(
                e.xyy * sdPetiole(p + e.xyy) + e.yyx * sdPetiole(p + e.yyx) +
                e.yxy * sdPetiole(p + e.yxy) + e.xxx * sdPetiole(p + e.xxx)
            );
            return true;
        }
        t += d;
        if (t > maxT) break;
    }
    return false;
}

vec3 leafLampDir(float phi) {
    return normalize(vec3(sin(phi) * 0.92, 0.52 * cos(phi) + 0.18, 0.38 * cos(phi - 0.85)));
}

void leafTangentBasis(vec3 n, out vec3 t, out vec3 b) {
    vec3 up = abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    t = normalize(cross(up, n));
    b = cross(n, t);
}

// Compute surface tangents along leaf UV for physically oriented vein/rim bump mapping
void leafUVFrame(float u, float v, out vec3 tU, out vec3 tV, out vec3 nFront) {
    const float e = 1e-3;
    vec3 du = leafPos(min(u + e, 1.0), v) - leafPos(max(u - e, 0.0), v);
    vec3 dv = leafPos(u, min(v + e, 1.0)) - leafPos(u, max(v - e, -1.0));
    tU = normalize(du);
    nFront = normalize(cross(du, dv));
    tV = normalize(cross(nFront, tU));
}

// Stratified 24-ray cosine-hemisphere directly integrated physical transport
void leafReferenceTransport(
    vec3 p, vec3 nFront, vec3 rhoFront, vec3 rhoBack, vec3 tau, bool isFront, vec3 lDir, float seed,
    out vec3 directRefl, out vec3 indirectAndTrans
) {
    vec3 nBack = -nFront;
    float ndlF = max(dot(nFront, lDir), 0.0);
    float ndlB = max(dot(nBack, lDir), 0.0);
    float visF = ndlF > 1e-4 ? leafVisibility(p, nFront, lDir, 32) : 0.0;
    float visB = ndlB > 1e-4 ? leafVisibility(p, nBack, lDir, 32) : 0.0;
    float eF0 = ndlF * visF;
    float eB0 = ndlB * visB;

    vec3 dirF = rhoFront * eF0;
    vec3 dirB = rhoBack * eB0;
    vec3 transF = tau * eB0;
    vec3 transB = tau * eF0;

    // Stratified 24-ray cosine-weighted hemisphere integration across the fold
    vec3 tF, bF;
    leafTangentBasis(nFront, tF, bF);
    float ang = TAU * seed;
    float ca = cos(ang), sa = sin(ang);
    vec3 tr = tF * ca + bF * sa;
    vec3 br = -tF * sa + bF * ca;

    vec3 eBounceF = vec3(0.0);
    const int N_HEMI = 24;
    const float GOLDEN = 2.39996323;
    for (int i = 0; i < N_HEMI; i++) {
        float u1 = (float(i) + 0.5) / float(N_HEMI);
        float phiH = float(i) * GOLDEN;
        float r = sqrt(u1);
        vec3 rdH = tr * (r * cos(phiH)) + br * (r * sin(phiH)) + nFront * sqrt(max(1.0 - u1, 0.0));
        float th, uh, vh;
        bool hFront;
        if (intersectLeaf(p + nFront * 0.011, rdH, 0.012, 24, th, uh, vh, hFront)) {
            vec3 ph = p + nFront * 0.011 + rdH * th;
            vec3 nh = leafNormal(uh, vh);
            vec3 rfH, rbH, tauH;
            leafOpticsBounce(uh, vh, rfH, rbH, tauH);
            float hNdlF = max(dot(nh, lDir), 0.0);
            float hNdlB = max(dot(-nh, lDir), 0.0);
            float hVisF = hNdlF > 1e-4 ? leafVisibility(ph, nh, lDir, 20) : 0.0;
            float hVisB = hNdlB > 1e-4 ? leafVisibility(ph, -nh, lDir, 20) : 0.0;
            vec3 bOut = hFront
                ? (rfH * (hNdlF * hVisF) + tauH * (hNdlB * hVisB))
                : (rbH * (hNdlB * hVisB) + tauH * (hNdlF * hVisF));
            // 2nd+3rd bounce Neumann series in deep chlorophyll fold (~1.20)
            eBounceF += bOut * 1.20;
        }
    }
    eBounceF /= float(N_HEMI);

    directRefl = isFront ? dirF : dirB;
    indirectAndTrans = isFront
        ? (transF + rhoFront * eBounceF)
        : (transB + tau * eBounceF);
}

// Atlas layout for GPU-baked curled-leaf SH irradiance transfer in iChannel0:
//   Texture dimensions: (16 * 32) x (2 * 32) = 512 x 64 RGBA16F (linear filtering)
//   Horizontal tiles shIdx = 0..15: real SH basis L=0..2 (0..8) and L=3 (9..15)
//   Vertical tiles side = 0 (front/adaxial), side = 1 (back/abaxial)
//   Channels: .rgb = colored indirect crease-bounce irradiance, .a = scalar direct self-shadowed irradiance.

const float LEAF_TILE = 32.0;
const vec2 LEAF_ATLAS_RES = vec2(512.0, 64.0);

vec4 fetchLeafTile4(int shIdx, int side, float u, float v) {
    float vn = clamp(v * 0.5 + 0.5, 0.0, 1.0);
    float uc = clamp(u, 0.0, 1.0);
    vec2 localPx = vec2(mix(0.5, LEAF_TILE - 0.5, uc), mix(0.5, LEAF_TILE - 0.5, vn));
    vec2 origin = vec2(float(shIdx) * LEAF_TILE, float(side) * LEAF_TILE);
    return texture(iChannel0, (origin + localPx) / LEAF_ATLAS_RES);
}

vec4 fetchLeafTileCoarse8(int shIdx, int side, float u, float v) {
    // Mr.doob-style coarse 8x8 patch interpolation evaluated over the baked atlas
    float vn = clamp(v * 0.5 + 0.5, 0.0, 1.0);
    float uc = clamp(u, 0.0, 1.0);
    float fu = clamp(uc * 8.0 - 0.5, 0.0, 7.0);
    float fv = clamp(vn * 8.0 - 0.5, 0.0, 7.0);
    float u0 = floor(fu), v0 = floor(fv);
    float u1 = min(u0 + 1.0, 7.0), v1 = min(v0 + 1.0, 7.0);
    vec2 f = vec2(fu - u0, fv - v0);
    float su0 = (u0 + 0.5) / 8.0, su1 = (u1 + 0.5) / 8.0;
    float sv0 = (v0 + 0.5) / 8.0 * 2.0 - 1.0, sv1 = (v1 + 0.5) / 8.0 * 2.0 - 1.0;
    vec4 c00 = fetchLeafTile4(shIdx, side, su0, sv0);
    vec4 c10 = fetchLeafTile4(shIdx, side, su1, sv0);
    vec4 c01 = fetchLeafTile4(shIdx, side, su0, sv1);
    vec4 c11 = fetchLeafTile4(shIdx, side, su1, sv1);
    return mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
}

// Returns vec4(bounceIrradRGB, directIrradScalar) evaluated at L=0..2 with optional Hanning windowing
vec4 evalLeafAtlasSplitSH2(float u, float v, int side, vec3 lDir, float shWindow) {
    vec4 c0 = fetchLeafTile4(0, side, u, v);
    vec4 c1 = fetchLeafTile4(1, side, u, v);
    vec4 c2 = fetchLeafTile4(2, side, u, v);
    vec4 c3 = fetchLeafTile4(3, side, u, v);
    vec4 c4 = fetchLeafTile4(4, side, u, v);
    vec4 c5 = fetchLeafTile4(5, side, u, v);
    vec4 c6 = fetchLeafTile4(6, side, u, v);
    vec4 c7 = fetchLeafTile4(7, side, u, v);
    vec4 c8 = fetchLeafTile4(8, side, u, v);
    return vec4(
        shEvalL2Windowed(lDir, vec4(c0.r, c1.r, c2.r, c3.r), vec4(c4.r, c5.r, c6.r, c7.r), c8.r, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.g, c1.g, c2.g, c3.g), vec4(c4.g, c5.g, c6.g, c7.g), c8.g, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.b, c1.b, c2.b, c3.b), vec4(c4.b, c5.b, c6.b, c7.b), c8.b, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.a, c1.a, c2.a, c3.a), vec4(c4.a, c5.a, c6.a, c7.a), c8.a, shWindow)
    );
}

vec4 evalLeafAtlasSplitCoarse(float u, float v, int side, vec3 lDir, float shWindow) {
    vec4 c0 = fetchLeafTileCoarse8(0, side, u, v);
    vec4 c1 = fetchLeafTileCoarse8(1, side, u, v);
    vec4 c2 = fetchLeafTileCoarse8(2, side, u, v);
    vec4 c3 = fetchLeafTileCoarse8(3, side, u, v);
    vec4 c4 = fetchLeafTileCoarse8(4, side, u, v);
    vec4 c5 = fetchLeafTileCoarse8(5, side, u, v);
    vec4 c6 = fetchLeafTileCoarse8(6, side, u, v);
    vec4 c7 = fetchLeafTileCoarse8(7, side, u, v);
    vec4 c8 = fetchLeafTileCoarse8(8, side, u, v);
    return vec4(
        shEvalL2Windowed(lDir, vec4(c0.r, c1.r, c2.r, c3.r), vec4(c4.r, c5.r, c6.r, c7.r), c8.r, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.g, c1.g, c2.g, c3.g), vec4(c4.g, c5.g, c6.g, c7.g), c8.g, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.b, c1.b, c2.b, c3.b), vec4(c4.b, c5.b, c6.b, c7.b), c8.b, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.a, c1.a, c2.a, c3.a), vec4(c4.a, c5.a, c6.a, c7.a), c8.a, shWindow)
    );
}

vec4 evalLeafAtlasSplitSH3(float u, float v, int side, vec3 lDir) {
    vec4 c[16];
    for (int k = 0; k < 16; k++) {
        c[k] = fetchLeafTile4(k, side, u, v);
    }
    return vec4(
        shEvalL3(lDir, vec4(c[0].r, c[1].r, c[2].r, c[3].r), vec4(c[4].r, c[5].r, c[6].r, c[7].r), c[8].r,
                 vec4(c[9].r, c[10].r, c[11].r, c[12].r), vec3(c[13].r, c[14].r, c[15].r)),
        shEvalL3(lDir, vec4(c[0].g, c[1].g, c[2].g, c[3].g), vec4(c[4].g, c[5].g, c[6].g, c[7].g), c[8].g,
                 vec4(c[9].g, c[10].g, c[11].g, c[12].g), vec3(c[13].g, c[14].g, c[15].g)),
        shEvalL3(lDir, vec4(c[0].b, c[1].b, c[2].b, c[3].b), vec4(c[4].b, c[5].b, c[6].b, c[7].b), c[8].b,
                 vec4(c[9].b, c[10].b, c[11].b, c[12].b), vec3(c[13].b, c[14].b, c[15].b)),
        shEvalL3(lDir, vec4(c[0].a, c[1].a, c[2].a, c[3].a), vec4(c[4].a, c[5].a, c[6].a, c[7].a), c[8].a,
                 vec4(c[9].a, c[10].a, c[11].a, c[12].a), vec3(c[13].a, c[14].a, c[15].a))
    );
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;

    // Camera orbit: slider CAMERA_ARC + pointer drag
    float az = CAMERA_ARC;
    float elev = 0.60;
    if (iMouse.z > 0.0) {
        vec2 m = iMouse.xy / max(iResolution.xy, vec2(1.0));
        az = (m.x - 0.5) * TAU + CAMERA_ARC;
        elev = mix(-0.42, 1.15, clamp(m.y, 0.0, 1.0));
    }
    float dist = 1.62;
    vec3 target = vec3(-0.02, 0.21, -0.02);
    vec3 ro = target + dist * vec3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az));
    vec3 rd = cameraRay(cameraMatrix(ro, target, 0.0), uv, 1.72);

    // Rotating lamp across the fold: 3.0s seamless loop, hero oblique pose at t = 1.2
    float phi = (iTime - 1.2) * (TAU / 3.0) + 0.82 + LAMP_ANGLE;
    vec3 lDir = leafLampDir(phi);
    vec3 lampCol = vec3(1.05, 0.99, 0.89) * LAMP_POWER;
    vec3 skyFill = vec3(0.024, 0.034, 0.032);

    // Clean botanical studio gradient with subtle directional lamp glow
    float vig = vignette(uv, 1.85);
    float lampGlow = pow(max(dot(rd, lDir), 0.0), 18.0);
    vec3 bg = mix(vec3(0.015, 0.021, 0.019), vec3(0.030, 0.042, 0.036), clamp(rd.y * 0.5 + 0.5, 0.0, 1.0)) * (0.55 + 0.45 * vig);
    bg += vec3(0.14, 0.12, 0.09) * lampGlow * (0.20 + 0.08 * LAMP_POWER);

    // Subtle dark slate studio surface below the leaf with soft projected shadow
    float tFloor = (-0.42 - ro.y) / (abs(rd.y) > 1e-5 ? rd.y : 1e-5);
    if (rd.y < -1e-4 && tFloor > 0.0 && tFloor < 10.0) {
        vec3 pf = ro + rd * tFloor;
        float r2 = dot(pf.xz, pf.xz);
        float sh = leafVisibility(pf, vec3(0.0, 1.0, 0.0), lDir, 22);
        vec3 floorCol = vec3(0.019, 0.024, 0.022) * (0.58 + 0.42 * sh);
        bg = mix(bg, floorCol, exp(-r2 * 0.55));
    }

    float tLeaf = 1e9, uHit = 0.0, vHit = 0.0;
    bool isFront = true;
    bool hitLeaf = intersectLeaf(ro, rd, 0.05, 44, tLeaf, uHit, vHit, isFront);

    float tStem = 1e9;
    vec3 nStem = vec3(0.0, 1.0, 0.0);
    bool hitStem = tracePetiole(ro, rd, hitLeaf ? tLeaf : 6.0, tStem, nStem);

    vec3 col = bg;

    if (hitStem && (!hitLeaf || tStem < tLeaf)) {
        vec3 p = ro + rd * tStem;
        float vis = leafVisibility(p, nStem, lDir, 24);
        vec3 stemAlb = vec3(0.14, 0.22, 0.058);
        float ndl = max(dot(nStem, lDir), 0.0) * vis;
        vec3 spec = specularGGX(nStem, -rd, lDir, 0.50, vec3(0.03)) * vis;
        col = stemAlb * (skyFill + lampCol * ndl) + lampCol * spec;
#if DEBUG_MODE == 2
        col = stemAlb * skyFill;
#elif DEBUG_MODE == 6
        col = vec3(0.0);
#endif
    } else if (hitLeaf) {
        vec3 p = ro + rd * tLeaf;
        vec3 tU, tV, nFront;
        leafUVFrame(uHit, vHit, tU, tV, nFront);
        vec3 rhoFront, rhoBack, tau;
        float veinMask, rimMask, hC;
        vec2 areoleGrad;
        leafOpticsPrimary(uHit, vHit, isFront, rhoFront, rhoBack, tau, veinMask, rimMask, hC, areoleGrad);

        // Sculpted macro/meso vein + C-infinity pillow + rolled rim bevel + analytic single-pass Voronoi micro-relief
        float du = 0.0026;
        float dv = 0.0044;
        float d1, d2, d3, d4;
        float hU = leafMacroRelief(min(uHit + du, 1.0), vHit, isFront, d1, d2, d3, d4);
        float hV = leafMacroRelief(uHit, min(vHit + dv, 1.0), isFront, d1, d2, d3, d4);
        float gradU = (hU - hC) / (du * 1.60);
        float gradV = (hV - hC) / max(dv * leafHalfWidth(uHit), 0.0025);

        // Involute rolled-margin bead cylindrical normal bevel near q -> 1.0
        float q = abs(vHit);
        float sgnV = vHit >= 0.0 ? 1.0 : -1.0;
        float rimRoll = smoothstep(0.80, 1.0, q);
        float rimTilt = sgnV * rimRoll * rimRoll * (isFront ? 0.56 : -0.46);

        // Fine cellular cuticle micro-undulation
        float cellMicroU = (gradientNoise(vec2(uHit * 34.0, vHit * 22.0)) - 0.5) * 0.014;
        float cellMicroV = (gradientNoise(vec2(uHit * 34.0 + 7.3, vHit * 22.0 - 5.1)) - 0.5) * 0.014;

        vec2 bumpG = vec2(gradU * 0.85 + areoleGrad.x + cellMicroU, gradV * 0.85 + areoleGrad.y + cellMicroV);
        vec3 nBase = isFront ? nFront : -nFront;
        vec3 nSide = normalize(nBase - tU * bumpG.x - tV * (bumpG.y + rimTilt));
        vec3 vDir = -rd;

        // Silky waxy botanical cuticle roughness contrast with Toksvig-style gradient broadening
        float baseRough = isFront
            ? mix(mix(0.32, 0.48, veinMask), 0.23, 0.74 * rimMask)
            : mix(0.56, 0.44, rimMask);
        float roughness = sqrt(baseRough * baseRough + clamp(dot(bumpG, bumpG) * 0.16, 0.0, 0.15));
        vec3 f0 = isFront ? vec3(mix(0.030, 0.046, rimMask)) : vec3(0.020);
        float visSpec = max(dot(isFront ? nFront : -nFront, lDir), 0.0) > 1e-4
            ? leafVisibility(p, isFront ? nFront : -nFront, lDir, 28)
            : 0.0;
        vec3 spec = specularGGX(nSide, vDir, lDir, roughness, f0) * visSpec * lampCol;
        // Grazing rolled-margin cuticle catchlight (energy-conservative Fresnel grazing highlight)
        float rimFres = fresnelSchlick(max(dot(nSide, vDir), 0.0), f0).x;
        vec3 rim = vec3(rimFres) * (skyFill * 1.2 + lampCol * 0.095 * rimMask * visSpec * max(dot(nSide, lDir) + 0.45, 0.0));

        // Low-discrepancy R2 per-pixel phase avoids IGN diagonal striping in 24-ray reference close-ups
        float seed = fract(dot(floor(fragCoord), vec2(0.75487767, 0.56984029)));
        vec3 directRefl = vec3(0.0);
        vec3 indirectAndTrans = vec3(0.0);
        vec3 leafCol = bg;

#ifdef LEAF_TRANSFER_ATLAS
        // Split direct-shadow (.a) and colored indirect bounce (.rgb) SH reconstruction:
        // Clamping direct-shadow ringing separately prevents negative direct lobes from erasing
        // chlorophyll-green indirect bounce deep inside the shadowed fold under bright grazing light.
        vec4 spF2 = evalLeafAtlasSplitSH2(uHit, vHit, 0, lDir, SH_WINDOW);
        vec4 spB2 = evalLeafAtlasSplitSH2(uHit, vHit, 1, lDir, SH_WINDOW);
        vec3 iFront2 = vec3(max(spF2.a, 0.0)) + max(spF2.rgb, vec3(0.0));
        vec3 iBack2 = vec3(max(spB2.a, 0.0)) + max(spB2.rgb, vec3(0.0));
        vec3 sh2Transfer = shThinLeafTransfer(
            rhoFront * iFront2 + tau * iBack2,
            rhoBack * iBack2 + tau * iFront2,
            isFront, 0.0
        );
        // Track raw direct+bounce before clamping for Mode 6 negative-lobe ringing inspection
        vec3 sh2RawFront = rhoFront * (vec3(spF2.a) + spF2.rgb) + tau * (vec3(spB2.a) + spB2.rgb);
        vec3 sh2RawBack = rhoBack * (vec3(spB2.a) + spB2.rgb) + tau * (vec3(spF2.a) + spF2.rgb);
        vec3 sh2Raw = isFront ? sh2RawFront : sh2RawBack;
#if DEBUG_MODE == 0
        leafCol = sh2Transfer * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 1
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        leafCol = directRefl * lampCol + spec;
#elif DEBUG_MODE == 2
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        leafCol = indirectAndTrans * lampCol;
#elif DEBUG_MODE == 3
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        leafCol = (directRefl + indirectAndTrans) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 4
        vec4 spFC = evalLeafAtlasSplitCoarse(uHit, vHit, 0, lDir, SH_WINDOW);
        vec4 spBC = evalLeafAtlasSplitCoarse(uHit, vHit, 1, lDir, SH_WINDOW);
        vec3 iFrontC = vec3(max(spFC.a, 0.0)) + max(spFC.rgb, vec3(0.0));
        vec3 iBackC = vec3(max(spBC.a, 0.0)) + max(spBC.rgb, vec3(0.0));
        vec3 coarseTransfer = shThinLeafTransfer(rhoFront * iFrontC + tau * iBackC, rhoBack * iBackC + tau * iFrontC, isFront, 0.0);
        leafCol = coarseTransfer * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 5
        vec4 spF3 = evalLeafAtlasSplitSH3(uHit, vHit, 0, lDir);
        vec4 spB3 = evalLeafAtlasSplitSH3(uHit, vHit, 1, lDir);
        vec3 iFront3 = vec3(max(spF3.a, 0.0)) + max(spF3.rgb, vec3(0.0));
        vec3 iBack3 = vec3(max(spB3.a, 0.0)) + max(spB3.rgb, vec3(0.0));
        vec3 sh3Transfer = shThinLeafTransfer(rhoFront * iFront3 + tau * iBack3, rhoBack * iBack3 + tau * iFront3, isFront, 0.0);
        leafCol = sh3Transfer * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 6
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        vec3 refTotal = directRefl + indirectAndTrans;
        vec3 diff = abs(sh2Transfer - refTotal) * LAMP_POWER;
        float errMag = length(diff) * 4.5;
        float negLobe = max(-min(min(sh2Raw.r, sh2Raw.g), sh2Raw.b), 0.0) * LAMP_POWER * 12.0;
        leafCol = mix(vec3(0.02, 0.08, 0.16), vec3(1.0, 0.72, 0.12), clamp(errMag, 0.0, 1.0));
        leafCol = mix(leafCol, vec3(1.0, 0.12, 0.65), clamp(negLobe, 0.0, 1.0));
#endif
#else
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        vec4 c0F, c1F, c0B, c1B;
        float c2F, c2B;
        shProjectLambertL2(nFront, c0F, c1F, c2F);
        shProjectLambertL2(-nFront, c0B, c1B, c2B);
        float shF = max(shEvalL2Windowed(lDir, c0F, c1F, c2F, SH_WINDOW), 0.0) * (0.18 + 0.82 * visSpec);
        float shB = max(shEvalL2Windowed(lDir, c0B, c1B, c2B, SH_WINDOW), 0.0);
        vec3 frontResp = rhoFront * shF + tau * shB + indirectAndTrans;
        vec3 backResp = rhoBack * shB + tau * shF + indirectAndTrans;
        vec3 transferEst = shThinLeafTransfer(frontResp, backResp, isFront, 0.0);
#if DEBUG_MODE == 0
        leafCol = (directRefl + indirectAndTrans) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 1
        leafCol = directRefl * lampCol + spec;
#elif DEBUG_MODE == 2
        leafCol = indirectAndTrans * lampCol;
#elif DEBUG_MODE == 3
        leafCol = (directRefl + indirectAndTrans) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 4
        leafCol = transferEst * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 5
        leafCol = vec3(0.5 + 0.5 * nSide.x, 0.5 + 0.5 * nSide.y, 0.25 + 0.75 * veinMask);
#elif DEBUG_MODE == 6
        vec3 diff = abs(transferEst - (directRefl + indirectAndTrans)) * LAMP_POWER * 5.0;
        leafCol = vec3(diff.r + diff.g * 0.5, length(indirectAndTrans) * LAMP_POWER * 2.2, diff.b + 0.15 * veinMask);
#endif
#endif
        // Subtle smooth silhouette antialiasing along the rolled leaf perimeter
        float edgeDist = min(1.0 - q, min(uHit, 1.0 - uHit));
        float edgeAA = smoothstep(0.0, 0.012, edgeDist);
        col = mix(bg, leafCol, 0.25 + 0.75 * edgeAA);
    }

    vec3 outCol = linearToSrgb(tonemapAgX(col * 0.96)) + ditherTPDF(fragCoord, 0);
    fragColor = vec4(clamp(outCol, 0.0, 1.0), 1.0);
}
