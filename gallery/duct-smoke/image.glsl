// Shared canonical 90-degree elbow-duct geometry, grid transforms, and inflow profile.
// Canonical geometry shared with glsl-studies (vfx_realistic/11_bent_duct_smoke.glsl):
//   Bend center C = (-0.15, 0.15), channel width W = 0.60 (half-width 0.30),
//   extruded Z-depth D = 0.60 (|z| <= 0.30), glass wall thickness t_wall = 0.045,
//   bend centerline R_bend = 0.70 (R_in = 0.40, R_out = 1.00), theta in [-PI/2, 0],
//   inlet leg x in [-0.85, -0.15] at y = -0.55, outlet leg y in [0.15, 0.85] at x = 0.55.
//   Interior baffle at theta = -PI/4 from r = 1.00 inward by BAFFLE_LEN (default 0.30), thickness 0.05.
//   2D [0,1]^2 simulation mapping: x = -0.85 + 1.80 * u, y = -0.95 + 1.80 * v.

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;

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
float interleavedGradientNoise(vec2 pixel) {
    return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}
float interleavedGradientNoise(vec2 pixel, int frame) {
    return interleavedGradientNoise(pixel + 5.588238 * float(frame % 64));
}

// ---- shader-skills library: sdf3d ----
float sdRoundBox(vec3 p, vec3 b, float r) {
    vec3 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}

// ---- shader-skills library: sdf2d ----
float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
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
vec3 envBRDFApprox(vec3 f0, float NoV, float roughness) {
    vec4 r = roughness * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
    float a = min(r.x * r.x, exp2(-9.28 * NoV)) * r.x + r.y;
    vec2 ab = vec2(-1.04, 1.04) * a + r.zw;
    return f0 * ab.x + ab.y;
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
float phaseHG(float mu, float g) {
    float g2 = g * g;
    return (1.0 - g2) / (4.0 * PI * pow(max(1.0 + g2 - 2.0 * g * mu, 1e-6), 1.5));
}
float phaseDualHG(float mu, float gF, float gB, float w) {
    return mix(phaseHG(mu, gB), phaseHG(mu, gF), w);
}
float beerPowder(float d) { return 2.0 * exp(-d) * (1.0 - exp(-2.0 * d)); }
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

// ---- shader-skills library: post ----
vec3 ditherTPDF(vec2 fragCoord, int frame) {
    vec2 r = hash22(vec2(floor(fragCoord) + 7919.0 * float(frame % 1024)));
    return vec3((r.x + r.y - 1.0) / 255.0);
}

// ---- shader ----
const float BAFFLE_LEN = 0.30;
const float INLET_SPEED = 1.15;
const float SOLVER_DT = 0.012;

const vec2 DUCT_BEND_CENTER = vec2(-0.15, 0.15);
const float DUCT_HALF_WIDTH = 0.30;
const float DUCT_BEND_R = 0.70;
const float DUCT_WALL_T = 0.045;
const float DUCT_HALF_DEPTH = 0.30;
const float DUCT_DOMAIN_SIZE = 1.80;
const vec2 DUCT_DOMAIN_ORIGIN = vec2(-0.85, -0.95);

vec2 uvToDuct(vec2 uv) {
    return DUCT_DOMAIN_ORIGIN + DUCT_DOMAIN_SIZE * uv;
}

vec2 ductToUv(vec2 p) {
    return (p - DUCT_DOMAIN_ORIGIN) / DUCT_DOMAIN_SIZE;
}

float ductChannelSDF(vec2 p) {
    float dIn = sdSegment(p, vec2(-2.0, -0.55), vec2(-0.15, -0.55));
    float dOut = sdSegment(p, vec2(0.55, 0.15), vec2(0.55, 2.0));
    vec2 q = p - DUCT_BEND_CENTER;
    float dArc = (q.x >= 0.0 && q.y <= 0.0)
        ? abs(length(q) - DUCT_BEND_R)
        : min(length(q - vec2(0.0, -DUCT_BEND_R)), length(q - vec2(DUCT_BEND_R, 0.0)));
    return min(min(dIn, dOut), dArc) - DUCT_HALF_WIDTH;
}

float ductBaffleSDF(vec2 p) {
    if (BAFFLE_LEN <= 0.005) return 1e5;
    const vec2 dir = vec2(0.70710678, -0.70710678);
    float rTip = clamp(1.0 - BAFFLE_LEN, 0.44, 0.99);
    vec2 a = DUCT_BEND_CENTER + rTip * dir;
    vec2 b = DUCT_BEND_CENTER + 1.02 * dir;
    return sdSegment(p, a, b) - 0.025;
}

// Negative inside open fluid domain, positive inside solid duct walls or baffle.
float ductFluidSDF(vec2 p) {
    return max(ductChannelSDF(p), -ductBaffleSDF(p));
}

float ductInletVelocity(vec2 uv, float time) {
    vec2 p = uvToDuct(uv);
    float s = (p.y + 0.55) / DUCT_HALF_WIDTH;
    float prof = max(0.0, 1.0 - s * s * s * s);
    float pulse = 1.0 + 0.12 * sin(5.4 * time + 3.4 * s);
    return (INLET_SPEED / DUCT_DOMAIN_SIZE) * prof * pulse;
}

// Display pass for 2D MAC fluid & multigrid smoke in a 90-degree bent elbow duct.
// Extrudes the 2D simulated smoke slice into a 3D transparent glass elbow duct with interior baffle,
// Beer-Lambert volumetric self-shadowing, Henyey-Greenstein scattering, and Fresnel glass reflections.
//
// iChannel0 = dye (RGBA32F: .r = density, .g = tracer, .b = vorticity)
// iChannel1 = vel (RGBA32F: .r = u, .g = v)
// iChannel2 = diag (RGBA32F: .r = p, .g = residual, .b = preDiv, .a = postDiv)
// iChannel3 = mask (RGBA32F: .r = wE, .g = wN, .b = wD, .a = cellType)

#define DEBUG_MODE 0 // 0 3D duct smoke | 2 2D density slice | 3 2D velocity field | 5 pressure & divergence

const float CAM_ANGLE = 0.46;
const float CAM_PITCH = 0.36;
const float CAM_ZOOM = 1.0;
const float LIGHT_ANGLE = 2.35;
const float LIGHT_ELEV = 0.78;
const float SOLVER_MODE = 1.0;
const float GRID_SIZE = 128.0;

// Fluid-masked bilinear interpolation: never bleeds solid wall/baffle texels into fluid.
vec3 sampleDyeSmooth(vec2 uv) {
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec3(0.0);
    ivec2 sz = textureSize(iChannel0, 0);
    vec2 res = vec2(sz);
    vec2 c = clamp(uv * res - 0.5, vec2(0.0), res - 1.0);
    ivec2 i0 = ivec2(floor(c));
    ivec2 i1 = min(i0 + 1, sz - 1);
    vec2 f = c - vec2(i0);

    ivec2 p00 = i0;
    ivec2 p10 = ivec2(i1.x, i0.y);
    ivec2 p01 = ivec2(i0.x, i1.y);
    ivec2 p11 = i1;

    float w00 = (1.0 - f.x) * (1.0 - f.y) * step(0.5, texelFetch(iChannel3, p00, 0).a);
    float w10 = f.x * (1.0 - f.y) * step(0.5, texelFetch(iChannel3, p10, 0).a);
    float w01 = (1.0 - f.x) * f.y * step(0.5, texelFetch(iChannel3, p01, 0).a);
    float w11 = f.x * f.y * step(0.5, texelFetch(iChannel3, p11, 0).a);
    float wSum = w00 + w10 + w01 + w11;
    if (wSum < 1e-5) return vec3(0.0);

    vec3 acc = w00 * texelFetch(iChannel0, p00, 0).rgb
             + w10 * texelFetch(iChannel0, p10, 0).rgb
             + w01 * texelFetch(iChannel0, p01, 0).rgb
             + w11 * texelFetch(iChannel0, p11, 0).rgb;
    return acc / wSum;
}

vec2 sampleVelCenter(vec2 uv) {
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec2(0.0);
    ivec2 sz = textureSize(iChannel1, 0);
    vec2 res = vec2(sz);
    vec2 cu = clamp(uv * res - vec2(0.0, 0.5), vec2(0.0), res - 1.0);
    ivec2 iu0 = ivec2(floor(cu));
    ivec2 iu1 = min(iu0 + 1, sz - 1);
    vec2 fu = cu - vec2(iu0);
    float u = mix(
        mix(texelFetch(iChannel1, iu0, 0).r, texelFetch(iChannel1, ivec2(iu1.x, iu0.y), 0).r, fu.x),
        mix(texelFetch(iChannel1, ivec2(iu0.x, iu1.y), 0).r, texelFetch(iChannel1, iu1, 0).r, fu.x),
        fu.y
    );

    vec2 cv = clamp(uv * res - vec2(0.5, 0.0), vec2(0.0), res - 1.0);
    ivec2 iv0 = ivec2(floor(cv));
    ivec2 iv1 = min(iv0 + 1, sz - 1);
    vec2 fv = cv - vec2(iv0);
    float v = mix(
        mix(texelFetch(iChannel1, iv0, 0).g, texelFetch(iChannel1, ivec2(iv1.x, iv0.y), 0).g, fv.x),
        mix(texelFetch(iChannel1, ivec2(iv0.x, iv1.y), 0).g, texelFetch(iChannel1, iv1, 0).g, fv.x),
        fv.y
    );
    return vec2(u, v);
}

vec4 sampleDiagNearest(vec2 uv) {
    ivec2 sz = textureSize(iChannel2, 0);
    ivec2 ij = clamp(ivec2(uv * vec2(sz)), ivec2(0), sz - 1);
    return texelFetch(iChannel2, ij, 0);
}

// --------------------------------------------------------------------------- 3D Duct Geometry

float ductCross3D(vec3 p) {
    float dxy = ductChannelSDF(p.xy);
    vec2 q = vec2(dxy + 0.05, abs(p.z) - DUCT_HALF_DEPTH + 0.05);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.05;
}

float ductInterior3D(vec3 p) {
    float dClip = max(-0.85 - p.x, p.y - 0.85);
    return max(ductCross3D(p), dClip);
}

float ductGlass3D(vec3 p) {
    float dShell = abs(ductCross3D(p) - 0.5 * DUCT_WALL_T) - 0.5 * DUCT_WALL_T;
    float dClip = max(-0.85 - p.x, p.y - 0.85);
    return max(dShell, dClip);
}

float ductBaffle3D(vec3 p) {
    float db = ductBaffleSDF(p.xy);
    vec2 q = vec2(db + 0.008, abs(p.z) - (DUCT_HALF_DEPTH - 0.004) + 0.008);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.008;
}

float ductFlange3D(vec3 p) {
    float hollow = -ductCross3D(p) - 0.003;
    // Sleek open flange collars at inlet x = -0.82 and outlet y = 0.82
    float fIn = sdRoundBox(p - vec3(-0.82, -0.55, 0.0), vec3(0.026, 0.368, 0.368), 0.010);
    fIn = max(fIn, hollow);

    float fOut = sdRoundBox(p - vec3(0.55, 0.82, 0.0), vec3(0.368, 0.026, 0.368), 0.010);
    fOut = max(fOut, hollow);

    return min(fIn, fOut);
}

float ductStand3D(vec3 p) {
    // Low-profile dark anodized support brackets under the inlet collar & elbow base
    float footIn = sdRoundBox(p - vec3(-0.82, -0.975, 0.0), vec3(0.045, 0.060, 0.30), 0.010);
    footIn = max(footIn, -ductCross3D(p) - DUCT_WALL_T);
    float footBend = sdRoundBox(p - vec3(-0.15, -0.965, 0.0), vec3(0.075, 0.070, 0.24), 0.012);
    footBend = max(footBend, -ductCross3D(p) - DUCT_WALL_T);
    return min(footIn, footBend);
}

// Returns vec2(dist, matId): 1 = baffle, 2 = metal flange, 4 = matte charcoal stand
vec2 mapOpaque(vec3 p) {
    float db = ductBaffle3D(p);
    float df = ductFlange3D(p);
    float ds = ductStand3D(p);
    vec2 res = vec2(db, 1.0);
    if (df < res.x) res = vec2(df, 2.0);
    if (ds < res.x) res = vec2(ds, 4.0);
    return res;
}

vec3 calcOpaqueNormal(vec3 p) {
    const float e = 0.0015;
    vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * mapOpaque(p + k.xyy * e).x +
        k.yyx * mapOpaque(p + k.yyx * e).x +
        k.yxy * mapOpaque(p + k.yxy * e).x +
        k.xxx * mapOpaque(p + k.xxx * e).x
    );
}

vec3 calcGlassNormal(vec3 p) {
    const float e = 0.0015;
    vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * ductGlass3D(p + k.xyy * e) +
        k.yyx * ductGlass3D(p + k.yyx * e) +
        k.yxy * ductGlass3D(p + k.yxy * e) +
        k.xxx * ductGlass3D(p + k.xxx * e)
    );
}

vec3 studioEnv(vec3 rd, vec3 lightDir) {
    float up = clamp(0.5 + 0.5 * rd.y, 0.0, 1.0);
    vec3 sky = mix(vec3(0.035, 0.042, 0.055), vec3(0.11, 0.145, 0.19), pow(up, 1.4));
    // Soft overhead studio softbox strips for readable glass reflections
    float strip1 = smoothstep(0.75, 0.96, dot(rd, normalize(vec3(-0.35, 0.85, 0.38))));
    float strip2 = smoothstep(0.82, 0.98, dot(rd, normalize(vec3(0.75, 0.45, 0.45))));
    float sun = pow(max(dot(rd, lightDir), 0.0), 48.0);
    return sky + vec3(0.85, 0.90, 0.96) * strip1 * 1.15
               + vec3(0.60, 0.72, 0.88) * strip2 * 0.75
               + vec3(1.2, 1.12, 0.98) * sun * 0.65;
}

float smokeDensity3D(vec3 p) {
    if (abs(p.z) > DUCT_HALF_DEPTH) return 0.0;
    float sdf = ductFluidSDF(p.xy);
    if (sdf >= 0.0) return 0.0;
    float wallClear = 1.0 - smoothstep(-0.036, 0.0, sdf);
    vec2 uv = ductToUv(p.xy);
    vec3 dye = sampleDyeSmooth(uv);
    float rho = max(dye.r, 0.0);
    if (rho < 0.002) return 0.0;
    float zNorm = abs(p.z) / DUCT_HALF_DEPTH;
    float zProf = 1.0 - smoothstep(0.54, 1.0, zNorm);
    float gridAmp = 0.22 + 0.04 * clamp((GRID_SIZE - 128.0) / 128.0, 0.0, 1.0);
    float billow = (1.0 - gridAmp) + gridAmp * sin(11.0 * p.z + 4.5 * dye.g + 0.32 * dye.b);
    return rho * wallClear * zProf * billow * 7.6;
}

float lightOpticalDepth(vec3 p, vec3 lightDir) {
    float depth = 0.0;
    float ds = 0.13;
    for (int i = 1; i <= 6; i++) {
        vec3 q = p + lightDir * (float(i) * ds);
        if (ductBaffle3D(q) < 0.01) {
            depth += 7.5;
            break;
        }
        depth += smokeDensity3D(q) * ds;
    }
    return depth;
}

vec3 shadeBackdropAndBench(vec3 ro, vec3 rd, vec3 lightDir, vec3 lightCol, out float tFloor) {
    tFloor = iPlane(ro, rd, vec3(0.0, 1.0, 0.0), 1.035);
    vec3 env = studioEnv(rd, lightDir);
    if (tFloor <= 0.0 || tFloor > 34.0) {
        tFloor = 34.0;
        return env;
    }
    vec3 pf = ro + rd * tFloor;
    // Brushed slate lab bench with subtle metric grid
    vec2 g = abs(fract(pf.xz * 2.0 - 0.5) - 0.5) / max(fwidth(pf.xz * 2.0), vec2(0.002));
    float gridLine = 1.0 - min(min(g.x, g.y), 1.0);
    vec3 albedo = mix(vec3(0.042, 0.048, 0.058), vec3(0.075, 0.088, 0.105), 0.35 * gridLine);

    // Approximate shadow from duct walls, baffle, and smoke onto bench
    float shadow = 1.0;
    if (lightDir.y > 0.05) {
        vec3 pDuct = pf + lightDir * ((0.0 - pf.y) / lightDir.y);
        float dShadow = ductChannelSDF(pDuct.xy);
        float zMask = 1.0 - smoothstep(0.28, 0.45, abs(pDuct.z));
        float ductOcc = (1.0 - smoothstep(-0.06, 0.18, dShadow)) * zMask;
        float smokeShadow = 0.5 * (sampleDyeSmooth(ductToUv(pDuct.xy)).r
                                 + sampleDyeSmooth(ductToUv(pDuct.xy + vec2(0.0, 0.08))).r) * zMask;
        shadow = clamp(1.0 - 0.34 * ductOcc - 0.32 * smokeShadow, 0.22, 1.0);
    }

    vec3 n = vec3(0.0, 1.0, 0.0);
    float NoL = max(dot(n, lightDir), 0.0);
    vec3 col = albedo * (vec3(0.15, 0.18, 0.23) + lightCol * NoL * shadow);
    vec3 spec = specularGGX(n, -rd, lightDir, 0.48, vec3(0.04)) * lightCol * shadow;
    float distFade = exp(-0.14 * max(tFloor - 2.0, 0.0)) * (1.0 - smoothstep(10.0, 30.0, tFloor));
    return mix(env, col + spec, distFade);
}

vec3 render3D(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float zoom = clamp(CAM_ZOOM, 0.5, 2.5);
    float zoomFocus = clamp(zoom - 1.0, 0.0, 1.0);
    vec3 target = mix(vec3(-0.02, -0.04, 0.0), vec3(0.32, -0.22, 0.0), zoomFocus);
    float dist = 2.65 / zoom;
    vec3 ro = target + dist * vec3(
        cos(CAM_PITCH) * sin(CAM_ANGLE),
        sin(CAM_PITCH),
        cos(CAM_PITCH) * cos(CAM_ANGLE)
    );
    mat3 cam = cameraMatrix(ro, target, 0.0);
    vec3 rd = cameraRay(cam, uv, 1.85);

    vec3 lightDir = normalize(vec3(
        cos(LIGHT_ELEV) * cos(LIGHT_ANGLE),
        sin(LIGHT_ELEV),
        cos(LIGHT_ELEV) * sin(LIGHT_ANGLE)
    ));
    vec3 lightCol = vec3(3.65, 3.30, 2.75);

    float tFloor;
    vec3 bg = shadeBackdropAndBench(ro, rd, lightDir, lightCol, tFloor);

    // Bound duct volume & solids tightly to maximize volumetric sampling resolution
    vec3 boxCenter = vec3(0.0, -0.06, 0.0);
    vec2 tBox = iBox(ro - boxCenter, rd, vec3(0.94, 0.99, 0.42));
    if (tBox.y < 0.0) return bg;

    float tStart = max(tBox.x, 0.0);
    float tEnd = min(tBox.y, tFloor);
    if (tEnd <= tStart) return bg;

    // 1. Trace opaque solids (interior baffle, metal flanges, dark stand)
    float tOpaque = tEnd;
    float hitMat = 0.0;
    float t = tStart;
    for (int i = 0; i < 64; i++) {
        vec2 h = mapOpaque(ro + rd * t);
        if (h.x < 0.0012) {
            tOpaque = t;
            hitMat = h.y;
            break;
        }
        t += max(h.x * 0.85, 0.004);
        if (t >= tEnd) break;
    }

    vec3 backCol = bg;
    if (hitMat > 0.5) {
        vec3 pHit = ro + rd * tOpaque;
        vec3 n = calcOpaqueNormal(pHit);
        float NoL = max(dot(n, lightDir), 0.0);
        float NoV = max(dot(n, -rd), 0.0);
        vec3 v = -rd;
        if (hitMat < 1.5) {
            // Brushed dark gunmetal-steel interior baffle shaded by local smoke optical depth
            float bafShadow = exp(-0.75 * lightOpticalDepth(pHit, lightDir));
            float grain = 0.88 + 0.12 * valueNoise(vec2(pHit.x + pHit.y, pHit.z) * 28.0);
            vec3 alb = vec3(0.048, 0.054, 0.064) * grain;
            vec3 f0Baf = vec3(0.52, 0.55, 0.60);
            vec3 envR = studioEnv(reflect(rd, n), lightDir) * envBRDFApprox(f0Baf, NoV, 0.26);
            backCol = alb * (vec3(0.14, 0.17, 0.22) + lightCol * NoL * bafShadow)
                    + specularGGX(n, v, lightDir, 0.24, f0Baf) * lightCol * bafShadow
                    + 0.45 * envR;
        } else if (hitMat < 2.5) {
            // Brushed dark anodized aluminum flanges
            vec3 alb = vec3(0.12, 0.135, 0.155);
            backCol = alb * (vec3(0.22, 0.25, 0.30) + lightCol * NoL)
                    + specularGGX(n, v, lightDir, 0.28, vec3(0.45)) * lightCol;
        } else {
            // Dark matte anodized charcoal lab stand
            vec3 alb = vec3(0.028, 0.032, 0.038);
            backCol = alb * (vec3(0.15, 0.18, 0.22) + lightCol * NoL)
                    + specularGGX(n, v, lightDir, 0.56, vec3(0.06)) * lightCol;
        }
    }

    // 2. Find front & back glass crossings before tOpaque
    bool hitFrontGlass = false;
    float tGlassFront = tOpaque;
    t = tStart;
    for (int i = 0; i < 56; i++) {
        float dg = ductGlass3D(ro + rd * t);
        if (dg < 0.0012) {
            hitFrontGlass = true;
            tGlassFront = t;
            break;
        }
        t += max(dg * 0.85, 0.004);
        if (t >= tOpaque) break;
    }

    bool hitBackGlass = false;
    float tGlassBack = tOpaque;
    if (hitMat < 0.5 && hitFrontGlass) {
        t = tOpaque - 0.002;
        for (int i = 0; i < 48; i++) {
            float dg = ductGlass3D(ro + rd * t);
            if (dg < 0.0015) {
                hitBackGlass = true;
                tGlassBack = t;
                break;
            }
            t -= max(dg * 0.85, 0.006);
            if (t <= tGlassFront + 0.05) break;
        }
    }

    if (hitBackGlass) {
        vec3 pB = ro + rd * tGlassBack;
        vec3 nB = calcGlassNormal(pB);
        if (dot(nB, -rd) < 0.0) nB = -nB;
        float Fb = fresnelSchlick(max(dot(nB, -rd), 0.0), vec3(0.045)).x;
        vec3 reflB = studioEnv(reflect(rd, nB), lightDir);
        vec3 specB = specularGGX(nB, -rd, lightDir, 0.07, vec3(0.045)) * lightCol;
        backCol = backCol * mix(vec3(1.0), vec3(0.84, 0.94, 0.93), 0.25) * (1.0 - 0.55 * Fb)
                + reflB * (0.45 * Fb) + specB * 0.55;
    }

    // 3. Volumetric smoke march inside the duct cavity
    vec3 smokeRad = vec3(0.0);
    vec3 smokeT = vec3(1.0);
    float tVol0 = hitFrontGlass ? max(tStart, tGlassFront) : tStart;
    float tVol1 = hitBackGlass ? min(tOpaque, tGlassBack) : tOpaque;
    if (tVol1 > tVol0 + 0.005) {
        const int VSTEPS = 56;
        float ds = (tVol1 - tVol0) / float(VSTEPS);
        float jitter = interleavedGradientNoise(floor(fragCoord), iFrame);
        float tv = tVol0 + ds * jitter;
        float mu = dot(rd, lightDir);
        float phase = 4.0 * PI * phaseDualHG(mu, 0.72, -0.22, 0.84);

        for (int i = 0; i < VSTEPS; i++) {
            vec3 pv = ro + rd * tv;
            float rho = smokeDensity3D(pv);
            if (rho > 0.003) {
                float depth = lightOpticalDepth(pv, lightDir);
                float beer = exp(-depth * 2.55);
                float powder = beerPowder(depth * 2.55);
                float thinEdge = exp(-rho * 0.22);
                float rimScat = mix(0.42, 1.18, thinEdge);
                vec3 direct = lightCol * phase * rimScat * mix(beer, powder, 0.45 - 0.35 * mu);
                vec3 ambient = vec3(0.055, 0.082, 0.128) * (0.35 + 0.65 * clamp(pv.y + 0.5, 0.0, 1.0));
                vec3 albedo = mix(vec3(0.68, 0.75, 0.83), vec3(0.97, 0.93, 0.87), 0.38);
                vec3 sigmaT = vec3(rho * 1.48);
                volumeStep(smokeRad, smokeT, sigmaT, rho * albedo * (direct + ambient), ds);
                if (smokeT.x < 0.02) break;
            }
            tv += ds;
        }
    }

    vec3 col = backCol * smokeT + smokeRad;

    // 4. Front glass interface Fresnel & crisp studio speculars
    if (hitFrontGlass) {
        vec3 pF = ro + rd * tGlassFront;
        vec3 nF = calcGlassNormal(pF);
        float NoV = max(dot(nF, -rd), 0.0);
        float Ff = fresnelSchlick(NoV, vec3(0.048)).x;
        vec3 reflF = studioEnv(reflect(rd, nF), lightDir);
        vec3 specF = specularGGX(nF, -rd, lightDir, 0.05, vec3(0.05)) * lightCol;
        float edgeRim = pow(1.0 - NoV, 3.0);
        vec3 glassTint = mix(vec3(0.95, 0.99, 0.98), vec3(0.68, 0.88, 0.87), edgeRim * 0.72);
        col = col * glassTint * (1.0 - 0.85 * Ff) + reflF * (0.95 * Ff) + specF;
    }

    return col;
}

// --------------------------------------------------------------------------- 2D Diagnostic Modes

vec2 fitSquareUv(vec2 fragCoord, out bool inside) {
    vec2 res = iResolution.xy;
    float side = min(res.x, res.y) * 0.92;
    vec2 origin = 0.5 * (res - vec2(side));
    vec2 uv = (fragCoord - origin) / side;
    inside = all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)));
    return uv;
}

vec3 shadeSolidMask(vec2 uv, float sdf) {
    float wall = 1.0 - smoothstep(-0.02, 0.0, sdf);
    float rim = 1.0 - smoothstep(0.0, 0.015, abs(sdf));
    vec3 solidCol = mix(vec3(0.08, 0.095, 0.115), vec3(0.18, 0.21, 0.25), rim);
    return mix(solidCol, vec3(0.02), wall);
}

vec3 renderDensity2D(vec2 fragCoord) {
    bool inside;
    vec2 uv = fitSquareUv(fragCoord, inside);
    if (!inside) return vec3(0.03, 0.036, 0.045);

    vec2 p = uvToDuct(uv);
    float sdf = ductFluidSDF(p);
    if (sdf >= 0.0) return shadeSolidMask(uv, sdf);

    vec3 dye = sampleDyeSmooth(uv);
    float rho = clamp(dye.r, 0.0, 1.3);
    vec3 smokeCol = mix(vec3(0.025, 0.035, 0.05), vec3(0.18, 0.52, 0.68), smoothstep(0.0, 0.45, rho));
    smokeCol = mix(smokeCol, vec3(0.96, 0.92, 0.84), smoothstep(0.42, 1.05, rho));
    return smokeCol;
}

vec3 renderVelocity2D(vec2 fragCoord) {
    bool inside;
    vec2 uv = fitSquareUv(fragCoord, inside);
    if (!inside) return vec3(0.03, 0.036, 0.045);

    vec2 p = uvToDuct(uv);
    float sdf = ductFluidSDF(p);
    if (sdf >= 0.0) return shadeSolidMask(uv, sdf);

    vec2 v = sampleVelCenter(uv);
    float speed = length(v);
    float ang = atan(v.y, v.x);
    vec3 dirHue = 0.5 + 0.5 * cos(ang + vec3(0.0, 2.094, 4.188));
    vec3 col = mix(vec3(0.04, 0.05, 0.07), dirHue * (0.35 + 0.85 * clamp(speed * 1.1, 0.0, 1.2)), smoothstep(0.01, 0.25, speed));

    // Overlay clean directional velocity arrows on a 24x24 lattice
    vec2 cell = uv * 24.0;
    vec2 cellCenterUv = (floor(cell) + 0.5) / 24.0;
    if (ductFluidSDF(uvToDuct(cellCenterUv)) < -0.02) {
        vec2 vc = sampleVelCenter(cellCenterUv);
        float sp = length(vc);
        if (sp > 0.02) {
            vec2 dir = vc / sp;
            vec2 local = fract(cell) - 0.5;
            float len = clamp(sp * 0.32, 0.12, 0.38);
            float dArrow = sdSegment(local, -dir * len, dir * len) - 0.035;
            float tip = length(local - dir * len) - 0.07;
            float mask = 1.0 - smoothstep(0.0, 0.04, min(dArrow, tip));
            col = mix(col, vec3(0.98, 0.97, 0.92), 0.75 * mask);
        }
    }
    return col;
}

vec3 divergingMap(float val, float scale) {
    float t = clamp(val / scale, -1.0, 1.0);
    return t >= 0.0
        ? mix(vec3(0.04, 0.05, 0.065), vec3(0.96, 0.34, 0.14), t)
        : mix(vec3(0.04, 0.05, 0.065), vec3(0.14, 0.62, 0.96), -t);
}

vec3 renderDiagnostics2D(vec2 fragCoord) {
    // 2x2 aspect-preserving diagnostic grid:
    //   Top-Left: Pre-projection divergence   | Top-Right: Post-projection divergence
    //   Bottom-Left: Pressure field p         | Bottom-Right: Pressure residual |r|
    vec2 res = iResolution.xy;
    vec2 halfRes = 0.5 * res;
    int qx = fragCoord.x < halfRes.x ? 0 : 1;
    int qy = fragCoord.y < halfRes.y ? 0 : 1;
    vec2 qLocal = fragCoord - vec2(float(qx), float(qy)) * halfRes;
    float side = min(halfRes.x, halfRes.y) * 0.90;
    vec2 qOrigin = 0.5 * (halfRes - vec2(side));
    vec2 uv = (qLocal - qOrigin) / side;

    if (min(qLocal.x, halfRes.x - qLocal.x) < 1.5 || min(qLocal.y, halfRes.y - qLocal.y) < 1.5) {
        return vec3(0.20, 0.24, 0.28);
    }
    if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
        return vec3(0.025, 0.03, 0.04);
    }

    vec2 p = uvToDuct(uv);
    float sdf = ductFluidSDF(p);
    if (sdf >= 0.0) return vec3(0.09, 0.105, 0.125);

    vec4 diag = sampleDiagNearest(uv);
    // Subtle cell grid cue tied to GRID_SIZE and SOLVER_MODE indicator bar
    vec2 cellEdge = abs(fract(uv * max(GRID_SIZE, 64.0)) - 0.5);
    float gridCue = smoothstep(0.46, 0.5, max(cellEdge.x, cellEdge.y)) * 0.06;

    if (qx == 0 && qy == 1) {
        return divergingMap(diag.b, 3.5) + gridCue;
    } else if (qx == 1 && qy == 1) {
        return divergingMap(diag.a, 3.5) + gridCue;
    } else if (qx == 0 && qy == 0) {
        float contour = 0.85 + 0.15 * cos(diag.r * 90.0);
        return divergingMap(diag.r, 0.14) * contour + gridCue;
    } else {
        float logRes = clamp((log2(max(abs(diag.g), 1e-6)) + 10.5) / 11.5, 0.0, 1.0);
        vec3 resCol = mix(vec3(0.03, 0.16, 0.18), vec3(0.98, 0.68, 0.14), logRes);
        return mix(resCol, vec3(0.95, 0.95, 0.95), 0.03 * SOLVER_MODE) + gridCue;
    }
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
#if DEBUG_MODE == 2
    vec3 col = linearToSrgb(renderDensity2D(fragCoord));
#elif DEBUG_MODE == 3
    vec3 col = linearToSrgb(renderVelocity2D(fragCoord));
#elif DEBUG_MODE == 5
    vec3 col = linearToSrgb(renderDiagnostics2D(fragCoord));
#else
    vec3 col = render3D(fragCoord);
    float exposure = 1.15 + 0.001 * clamp(SOLVER_MODE, 0.0, 1.0);
    col = linearToSrgb(tonemapAgX(col * exposure)) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
