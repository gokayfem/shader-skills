// Channel-free approximation: trace the original reference integral in place of the SH cache.
// Relightable transfer for a curled botanical leaf with rolled margins, 3-tier sculpted venation,
// self-shadowing, chlorophyll green crease bounce, and thin-leaf front/back translucent transmission.
// @render time=1.2
#define DEBUG_MODE 0 // Beauty adaptation. Diagnostic modes belong to the native viewer.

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
// Beer-Lambert thin-leaf chlorophyll transmittance attenuated by a normalized vein/thickness mask in [0,1].
vec3 leafBeerTransmittance(vec3 baseTrans, vec3 absorbRate, float thicknessMask) {
    float m = max(thicknessMask, 0.0);
    return max(baseTrans, vec3(0.0)) * exp(-m * max(absorbRate, vec3(0.0)));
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
    float midW = mix(0.012, 0.0019, pow(clamp(u, 0.0, 1.0), 0.85));
    float midrib = exp(-(lx * lx) / max(midW * midW, 1e-7)) * smoothstep(-0.01, 0.04, u) * (1.0 - smoothstep(0.94, 1.01, u));
    float archPhase = u * 10.0 + 0.30 * sin(13.0*u + sgnV) - 1.45 * pow(max(q, 1e-5), 1.52) - 0.18 * sgnV + 0.097 * gradientNoise(vec2(u*18.0,v*8.0));
    float secDist = abs(fract(archPhase) - 0.5);
    float secW = mix(0.028, 0.009, q);
    float secVein = exp(-(secDist * secDist) / max(secW * secW, 1e-7))
        * bladeEnv * smoothstep(0.0, 0.015, q) * (1.0 - smoothstep(0.84, 0.97, q));
    float rimBead = exp(-pow((1.0 - q) / 0.072, 2.0)) * smoothstep(0.01, 0.08, u) * (1.0 - smoothstep(0.94, 1.0, u));
    float veinMask = clamp(max(midrib, 0.68 * secVein), 0.0, 1.0);
    float veinOpt = clamp(midrib * 1.15 + secVein * 0.68 + rimBead * 0.32, 0.0, 1.45);
    float marginShade = 1.0 - 0.12 * smoothstep(0.62, 0.96, q);
    float mottle = 0.965 + 0.035 * sin(u * 23.0 + v * 17.0) * cos(u * 13.0 - v * 19.0);
    float tint = marginShade * mottle;
    vec3 fBase = mix(vec3(0.023,0.18,0.034), vec3(0.40,0.51,0.13), veinMask);
    rhoFront = mix(fBase, vec3(0.15, 0.41, 0.062), 0.32 * rimBead) * tint;
    vec3 bBase = mix(vec3(0.086,0.30,0.078), vec3(0.25, 0.46, 0.135), veinMask);
    rhoBack = mix(bBase, vec3(0.19, 0.41, 0.095), 0.28 * rimBead) * tint;
    tau = leafBeerTransmittance(vec3(0.225,0.46,0.028), vec3(2.1, 1.55, 2.7), veinOpt);
}

// Smooth macro/meso vein + C-infinity bullate pillow + rolled rim height (zero Voronoi; cheap to differentiate)
float leafMacroRelief(float u, float v, bool isFront, out float midrib, out float secVein, out float loopVein, out float rimBead) {
    float w = leafHalfWidth(u);
    float lx = v * w;
    float q = abs(v);
    float sgnV = v >= 0.0 ? 1.0 : -1.0;
    float bladeEnv = smoothstep(0.02, 0.11, u) * (1.0 - smoothstep(0.89, 0.99, u));

    float midW = mix(0.012, 0.0019, pow(clamp(u, 0.0, 1.0), 0.85));
    midrib = exp(-(lx * lx) / max(midW * midW, 1e-7)) * smoothstep(-0.01, 0.04, u) * (1.0 - smoothstep(0.94, 1.01, u));
    float dGroove = abs(lx) - midW * 1.18;
    float midGroove = exp(-(dGroove * dGroove) / max(0.30 * midW * midW, 1e-7)) * bladeEnv;

    float archPhase = u * 10.0 + 0.30 * sin(13.0*u + sgnV) - 1.45 * pow(max(q, 1e-5), 1.52) - 0.18 * sgnV + 0.097 * gradientNoise(vec2(u*18.0,v*8.0));
    float fPhase = fract(archPhase);
    float secDist = abs(fPhase - 0.5);
    float secW = mix(0.028, 0.009, q);
    float secEnv = bladeEnv * smoothstep(0.0, 0.015, q) * (1.0 - smoothstep(0.84, 0.97, q));
    secVein = exp(-(secDist * secDist) / max(secW * secW, 1e-7)) * secEnv;
    float loopDist = abs(q - 0.86 - 0.018 * sin(archPhase * TAU));
    loopVein = exp(-(loopDist * loopDist) / 0.00075) * bladeEnv * 0.24;
    float pillow = (0.5 + 0.5 * cos(fPhase * TAU)) * secEnv;

    rimBead = exp(-pow((1.0 - q) / 0.072, 2.0)) * smoothstep(0.01, 0.08, u) * (1.0 - smoothstep(0.94, 1.0, u));
    float rimTuck = exp(-pow(abs(q - 0.885) / 0.042, 2.0)) * bladeEnv;

    float hFront = 0.005 * midrib - 0.0015 * midGroove + 0.0045 * pillow - 0.0018 * secVein - 0.0012 * loopVein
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
    vec2 st = vec2(1.6*u, v * (0.17+0.85*leafHalfWidth(u)));
    float fleck = gradientNoise(st * 115.0);
    float pulp = gradientNoise(st*34.0) + 0.45 * fleck;
    float cloud = gradientNoise(st*6.0) + 0.55 * gradientNoise(st*14.0) + 0.31 * pulp;
    vec2 tissue = vec2(st.x-0.29*abs(st.y), st.y) + 0.009*vec2(pulp,cloud);
    vec3 c1 = voronoiBorder(tissue*vec2(29.0,18.0), 0.85);
    vec3 c2 = voronoiBorder(tissue*vec2(68.0,44.0), 0.80);
    float tertVein = (1.0 - smoothstep(0.0, 0.075, c1.x)) * tertEnv;
    float areoleVein = (1.0 - smoothstep(0.0, 0.085, c2.x)) * tertEnv * 0.38;
    // Analytic micro-dome tilt directly from cell vector c1.yz (zero extra Voronoi calls!)
    areoleGrad = c1.yz * (smoothstep(0.02, 0.25, c1.x) * (1.0 - smoothstep(0.30, 0.70, c1.x)) * tertEnv * (isFront ? 0.16 : -0.075));

    veinMask = clamp(max(midrib, max(0.68 * secVein, loopVein)), 0.0, 1.0);
    rimMask = rimBead;
    float veinOpt = clamp(midrib * 1.15 + secVein * 0.68 + loopVein * 0.38 + tertVein * 0.30 + areoleVein * 0.16 + rimBead * 0.32, 0.0, 1.45);

    // Loss of chlorophyll progresses inward from the exposed margin.
    float age = smoothstep(0.37,1.26,0.63*q + 0.48*cloud + 0.19*pulp + 0.15*u);
    float edge = smoothstep(0.965,1.0,q+0.016*pulp);
    float strand = clamp(veinMask + 0.09*tertVein + 0.125*areoleVein,0.0,1.0);
    float grain = clamp(0.91 + 0.38*pulp + 0.19*fleck + 0.38*cloud,0.34,1.5);
    vec3 blade = mix(vec3(0.012,0.138,0.035),vec3(0.36,0.45,0.032),age);
    blade = mix(blade,vec3(0.58,0.29,0.052),edge);
    vec3 spots = voronoiBorder(st*24.0+cloud*0.5,0.97);
    float radius = length(spots.yz);
    float rust = smoothstep(0.32,0.61,cloud+0.22*fleck+0.1*q);
    blade = mix(blade,vec3(0.21,0.126,0.011),rust*(1.0-smoothstep(0.09,0.19,radius)));
    blade = mix(blade,vec3(0.08,0.023,0.009),rust*(1.0-smoothstep(0.05,0.10,radius)));
    rhoFront = mix(blade,vec3(0.51,0.56,0.15),strand)*grain;
    rhoBack = mix(blade*1.19+vec3(0.047,0.059,0.03),vec3(0.6,0.57,0.2),strand)*grain;
    tau = leafBeerTransmittance(mix(vec3(0.084,0.36,0.022),vec3(0.57,0.45,0.035),age),
        vec3(2.1,1.55,2.7),veinOpt+0.6*rust*(1.0-smoothstep(0.05,0.13,radius)))*grain;
    tau = min(tau, max(vec3(0.0),vec3(0.96)-max(rhoFront,rhoBack)));
    areoleGrad += vec2(fleck,gradientNoise(110.0*st+7.0))*0.075;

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
            for (int k = 0; k < 10; k++) {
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

// Disk lamp around the rotating key. Only the beauty pass integrates its
// penumbra. Keep the atlas comparison and reference modes directional.
vec3 leafKey(vec3 p, vec3 n, vec3 bump, vec3 albedo, vec3 trans, vec3 light, float seed) {
    vec3 x,y;
    leafTangentBasis(light,x,y);
    vec3 sum = vec3(0.0);
    for(int k=0;k<12;k++){
        float r = 0.089*sqrt((float(k)+0.5)/12.0);
        float a = 2.39996323*float(k)+seed*TAU;
        vec3 d = normalize(light+r*(x*cos(a)+y*sin(a)));
        float c = dot(d,n);
        float vis = leafVisibility(p,c>0.0?n:-n,d,28);
        float cosine = max(0.0,mix(c,dot(bump,d),0.44));
        sum += vis*(c>0.0 ? albedo*cosine : trans*(-c));
    }
    return sum/12.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;

    // Camera orbit with a default azimuth offset and a three-second sway. Drag for manual view.
    float az = CAMERA_ARC + 0.50 + 0.105 * sin(TAU * (iTime - 1.2) / 3.0);
    float elev = 1.258 + 0.065 * sin(TAU * (iTime - 1.2) / 3.0 + 0.6);
    if (iMouse.z > 0.0) {
        vec2 m = iMouse.xy / max(iResolution.xy, vec2(1.0));
        az = (m.x - 0.5) * TAU + CAMERA_ARC;
        elev = mix(-0.42, 1.15, clamp(m.y, 0.0, 1.0));
    }
    float dist = 3.85;
    vec3 target = vec3(-0.043, 0.22, -0.097);
    vec3 ro = target + dist * vec3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az));
    vec3 rd = cameraRay(cameraMatrix(ro, target, 0.0), uv, 4.92);

    // Rotating lamp across the fold: 3.0s seamless loop, hero oblique pose at t = 1.2
    float phi = (iTime - 1.2) * (TAU / 3.0) + 0.485 + LAMP_ANGLE;
    vec3 lDir = leafLampDir(phi);
    vec3 lampCol = vec3(1.30, 1.09, 0.76) * LAMP_POWER;
    vec3 skyFill = vec3(0.082,0.112,0.145);

    // Clean botanical studio gradient with subtle directional lamp glow
    float vig = vignette(uv, 1.85);
    float lampGlow = pow(max(dot(rd, lDir), 0.0), 18.0);
    vec3 bg = mix(vec3(0.015, 0.021, 0.019), vec3(0.030, 0.042, 0.036), clamp(rd.y * 0.5 + 0.5, 0.0, 1.0)) * (0.55 + 0.45 * vig);
    bg += vec3(0.14, 0.12, 0.09) * lampGlow * (0.20 + 0.08 * LAMP_POWER);

    // Dark honed slate. Soft ambient footprint plus offset broad lamp shadow.
    if (rd.y < -0.0001) {
        vec3 pf = ro + rd*((-0.23-ro.y)/rd.y);
        vec2 f = pf.xz;
        float stone = gradientNoise(f*3.0)+0.6*gradientNoise(f*12.0)+0.45*gradientNoise(f*46.0)
                    +0.35*gradientNoise(f*vec2(240.0,95.0));
        vec2 foot = (f-vec2(0.0,-0.04))*vec2(2.3,1.35);
        float ao = 1.0-0.93*exp(-dot(foot,foot)*0.74);
        vec2 projected = (f+0.47*lDir.xz/max(lDir.y,0.12))*vec2(1.95,1.27);
        float shade = smoothstep(0.56,1.35,length(projected));
        vec2 stalk = f-vec2(-0.028,-1.01);
        stalk.y = max(abs(stalk.y)-0.088,0.0);
        ao *= 1.0-0.68*exp(-dot(stalk,stalk)*130.0);
        bg = vec3(0.012,0.021,0.031)*max(0.2,0.84+0.3*stone)*ao*(0.46+0.54*vig)
           * (0.62 + lampCol*max(lDir.y,0.0)*0.54*shade);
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
        float fiber = gradientNoise(vec2(nStem.x*14.0,p.z*9.0));
        vec3 stemAlb = mix(vec3(0.31,0.36,0.072), vec3(0.17,0.077,0.018),smoothstep(1.02,1.11,-p.z))*(0.85+0.42*fiber);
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
        vec3 rim = vec3(rimFres) * (skyFill * 0.36 + lampCol * 0.095 * rimMask * visSpec * max(dot(nSide, lDir) + 0.45, 0.0));

        // Broad cool strip reflected in the uneven wax cuticle.
        vec3 refl = reflect(rd,nSide);
        float strip = pow(max(0.0,dot(refl,normalize(vec3(-0.92,0.29,0.13)))),9.0);
        rim += vec3(0.64,0.82,1.0)*strip*min(rimFres,0.28)*(1.0-roughness)*1.9;

        // Low-discrepancy R2 per-pixel phase avoids IGN diagonal striping in 24-ray reference close-ups
        float seed = fract(dot(floor(fragCoord), vec2(0.75487767, 0.56984029)));
        vec3 directRefl = vec3(0.0);
        vec3 indirectAndTrans = vec3(0.0);
        vec3 leafCol = bg;

        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        // Replace the directional reference key (including transmission)
        // with the same disk as the native beauty pass. Retain traced bounce.
        float back = max(-dot(nBase,lDir),0.0);
        vec3 transmitted = tau * back * leafVisibility(p,-nBase,lDir,32);
        vec3 key = leafKey(p,nBase,nSide,isFront ? rhoFront : rhoBack,tau,lDir,seed);
        leafCol = (key + max(indirectAndTrans-transmitted,vec3(0.0))) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#if DEBUG_MODE == 0
        // Caps sit in object space. Ray depth against the curled sheet clips their bases.
        const vec3 beads[9] = vec3[9](
            vec3(0.428,-0.395,0.053), vec3(0.385,-0.435,0.014),
            vec3(0.463,-0.305,0.007), vec3(0.68,0.225,0.022),
            vec3(0.697,0.31,0.009), vec3(0.522,-0.69,0.011),
            vec3(0.296,0.373,0.013), vec3(0.278,0.462,0.005),
            vec3(0.185,-0.596,0.008));
        for(int k=0;k<9;k++){
            vec3 b = beads[k];
            vec3 axis = leafNormal(b.x,b.y);
            vec3 center = leafPos(b.x,b.y)+axis*b.z*0.19;
            vec3 rel = center-p;
            float along = dot(rel,lDir);
            float shadowR = length(rel-lDir*along)/b.z;
            if(along>0.0) leafCol *= 1.0-0.46*(1.0-smoothstep(0.52,1.4,shadowR));
            vec3 lateral = rel-rd*dot(rd,rel);
            float r2 = dot(lateral,lateral)/(b.z*b.z);
            if(r2>=1.0) continue;
            float height = b.z*sqrt(1.0-r2);
            if(dot(rd,rel)>=height) continue;
            vec3 normal = (-lateral-rd*height)/b.z;
            vec3 reflected = reflect(rd,normal);
            vec3 through = refract(rd,normal,0.7519);
            float fres = fresnelSchlick(clamp(dot(-rd,normal),0.0,1.0),vec3(0.0204)).x;
            float glint = pow(max(dot(reflected,lDir),0.0),90.0);
            float pin = pow(max(dot(reflected,normalize(vec3(-0.31,0.79,-0.43))),0.0),78.0);
            float windowLight = pow(max(dot(reflected,normalize(vec3(-0.6,1.0,0.28))),0.0),18.0);
            vec3 environment = vec3(0.52,0.8,1.0)*max(reflected.y,0.0)+vec3(7.0,9.0,10.0)*windowLight;
            float focus = pow(max(dot(normal,normalize(-rd-0.94*lDir+0.01*axis)),0.0),10.0);
            vec3 water = leafCol*(0.28+0.54*max(dot(-through,axis),0.0)+focus*2.8);
            leafCol = mix(water,environment,fres)+vec3(2.8,3.1,3.3)*pin+lampCol*glint*3.8+vec3(0.72,0.9,1.0)*windowLight;
        }
#endif
        // Subtle smooth silhouette antialiasing along the rolled leaf perimeter
        float edgeDist = min(1.0 - q, min(uHit, 1.0 - uHit));
        float wear = 0.007 + 0.01*gradientNoise(vec2(uHit*53.0,sgnV)) + 0.005*gradientNoise(vec2(uHit*139.0,sgnV));
        float edgeAA = smoothstep(0.0, 0.005, edgeDist-wear);
        col = mix(bg, leafCol, 0.04 + 0.96 * edgeAA);
    }

    vec3 outCol = linearToSrgb(tonemapAgX(col * 0.96)) + ditherTPDF(fragCoord, 0);
    fragColor = vec4(clamp(outCol, 0.0, 1.0), 1.0);
}
