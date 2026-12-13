// Single-pass approximation: procedural height instead of retained atlas, closed camera path.
// Alpine valley: designed lowland corridor, multiscale ridges, snow accumulation, strata and aerial depth.
// A heightfield cannot make overhangs. The controlled valley is not a drainage/erosion simulation.
// @render time=0.0
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=4
#define DEBUG_MODE 0 // 0 beauty | 1 elevation | 2 normal | 3 grass/rock/snow | 4 steps

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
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
// Terrain fBm where each octave is damped by the accumulated slope, so detail settles in valleys and steep slopes stay smooth. This gives an eroded look without simulation.
float erodedFbm(vec2 p, int octaves) {
    const mat2 octaveRotation = mat2(0.8, 0.6, -0.6, 0.8);
    float h = 0.0, amp = 0.5;
    vec2 slope = vec2(0.0);
    for (int i = 0; i < FBM_MAX_OCTAVES; i++) {
        if (i >= octaves) break;
        vec3 n = gradientNoiseD(p);
        slope += n.yz;
        h += amp * n.x / (1.0 + dot(slope, slope));
        amp *= 0.5;
        p = 2.0 * (octaveRotation * p);
    }
    return 2.0 * h;
}
// Ridged multifractal: inverted |noise| creates sharp crests; each octave is weighted by the previous one, so detail gathers along ridges.
float ridgedFbm(vec2 p, int octaves) {
    const mat2 octaveRotation = mat2(0.8, 0.6, -0.6, 0.8);
    float sum = 0.0, amp = 0.5, weight = 1.0, norm = 0.0;
    for (int i = 0; i < FBM_MAX_OCTAVES; i++) {
        if (i >= octaves) break;
        float n = 1.0 - abs(gradientNoise(p) * 1.4);
        n *= n;
        sum += amp * n * weight;
        norm += amp;
        weight = clamp(n * 2.0, 0.0, 1.0);
        amp *= 0.5;
        p = 2.01 * (octaveRotation * p) + vec2(17.13, -3.71);
    }
    return sum / max(norm, 1e-8);
}

// ---- shader-skills library: raymarch ----
#define ZERO (min(iFrame, 0))
vec2 map(vec3 p);
// Surface normal from 4 tetrahedral samples (cheaper than 6 central differences, and still centered). eps should scale with distance, e.g. 0.0005 * t: that filters distant detail and avoids sparkling.
vec3 calcNormal(vec3 p, float eps) {
    vec3 n = vec3(0.0);
    for (int i = ZERO; i < 4; i++) {
        vec3 e = 0.5773 * (2.0 * vec3((((i + 3) >> 1) & 1), ((i >> 1) & 1), (i & 1)) - 1.0);
        n += e * map(p + e * eps).x;
    }
    return normalize(n);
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
// Hemisphere light: sky color from above blended to ground color from below.
vec3 hemisphereLight(vec3 n, vec3 skyColor, vec3 groundColor) {
    return mix(groundColor, skyColor, 0.5 + 0.5 * n.y);
}

// ---- shader-skills library: color ----
// Exact sRGB encode (OETF): linear -> display [0,1]. Apply exactly once, after tonemapping. pow(c, 1/2.2) is visibly wrong near black (0.001 encodes to 0.013 here vs 0.043 with 2.2).
vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

// ---- shader-skills library: tonemap ----
// AgX with the "punchy" look (more contrast and saturation) for stylized art.
vec3 tonemapAgXPunchy(vec3 c) {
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
    c = pow(max(c, 0.0), vec3(1.35));
    float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = luma + 1.4 * (c - luma);
    c = outset * c;
    return pow(max(c, 0.0), vec3(2.2));
}

// ---- shader-skills library: volume ----
// Analytic height fog for density a * exp(-b * y) along the ray segment [0, t]. Thick near the ground, thin above. Returns the fog amount in [0,1].
float heightFog(vec3 ro, vec3 rd, float t, float a, float b) {
    if (a <= 0.0 || t <= 0.0) return 0.0;
    // Integrate from the denser end so the exponential in the ratio never grows.
    float rise = t * rd.y * b;
    float x = abs(rise);
    float mean = x < 0.01 ? 1.0 - x * (0.5 - x / 6.0) : (1.0 - exp(-x)) / x;
    float peak = a * exp(-ro.y * b - min(rise, 0.0));
    return 1.0 - exp(-peak * t * mean);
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
const vec3 ALPINE_SUN=normalize(vec3(-0.43,0.302,-1.0));
const float SNOW_ALTITUDE=1.72;
const float FAR_DISTANCE=70.0;
const int ALPINE_TRACE_STEPS=320;

float alpineValleyMask(float x) { return 1.0-exp(-0.085*x*x); }

// For each axis, quintic corner weights give mean squared offset <= f*(1-f) <= 1/4.
// Unit gradients thus bound |gradientNoise| by sqrt(1/2). Six eroded octaves sum to
// at most 1.393, while |fbm| and ridgedFbm stay below 1. Round bounds outward.
float alpineCeiling(float x) { return 0.25 + 13.2 * alpineValleyMask(x); }

bool alpineMayHit(vec3 p) {
#ifdef ALPINE_CACHE
    // A bilinear height lookup is cheap and can span either side of the procedural bound.
    return true;
#else
    if (p.y > alpineCeiling(p.x)) return false;
    // The last four eroded octaves contribute at most sqrt(1/2) * (1/4 + ... + 1/32).
    // Reject air after two bands, before computing the 17-band terrain.
    float low = erodedFbm(p.xz * vec2(0.30, 0.25) + vec2(2.0, 7.0), 2);
    return p.y <= 0.25 + (7.3 + 5.58 * low) * alpineValleyMask(p.x);
#endif
}

float alpineHeight(vec2 p) {
    float valley=alpineValleyMask(p.x);
    float peaks=0.65+1.8*erodedFbm(p*vec2(0.30,0.25)+vec2(2.0,7.0),6)
                +0.35*ridgedFbm(p*0.2,4);
    float broad=0.5+0.5*fbm(p*0.12,4);
    float detail=0.06*fbm(p*1.8,3);
    return 0.18+(1.3+3.1*peaks+1.0*broad)*valley+detail;
}

vec2 map(vec3 p) {return vec2((p.y-alpineHeight(p.xz))*0.12,1.0);}

// Coarse-to-fine heightfield intersection. Distance-proportional sampling avoids the asymptotic
// slowdown of a small globally scaled gap near the horizon; crossings are refined by bisection.
vec3 traceAlpine(vec3 ro,vec3 rd) {
    float t=0.02,previous=0.0;
    for(int i=0;i<ALPINE_TRACE_STEPS;i++) {
        vec3 p=ro+rd*t;
        if (rd.y >= 0.0 && p.y > 13.45) break;
        if (alpineMayHit(p) && p.y < alpineHeight(p.xz)) {
            float lo=previous,hi=t;
            for(int j=0;j<10;j++) {
                float mid=0.5*(lo+hi);
                vec3 q=ro+rd*mid;
                if(q.y>alpineHeight(q.xz))lo=mid;else hi=mid;
            }
            return vec3(0.5*(lo+hi),1.0,float(i));
        }
        previous=t;
        t+=0.04+0.015*t;
        if(t>FAR_DISTANCE)break;
    }
    return vec3(-1.0,0.0,float(ALPINE_TRACE_STEPS));
}

// A high cloud deck and forward scattering around the setting sun.
vec3 alpineSky(vec3 rd) {
    float d=length(rd-ALPINE_SUN);
    vec2 q=rd.xz/max(0.055,rd.y+0.055);
    float drift=iTime*2.09439510239;
    q+=vec2(0.034*sin(drift),0.012*cos(drift));
    q*=vec2(1.3,1.9);
    q+=0.43*fbm(q,4);
    float cirrus=fbm(q,6)+0.13*fbm(q*5.7,3);
    float cloud=smoothstep(-0.11,0.34,cirrus)*smoothstep(0.01,0.17,rd.y);
    vec3 sky=mix(vec3(2.45,1.26,0.65),vec3(0.075,0.19,0.42),smoothstep(0.0,0.53,rd.y));
    vec3 vapor=mix(vec3(2.6,1.06,0.5),vec3(0.32,0.28,0.37),smoothstep(-0.05,0.33,cirrus));
    vec3 sun=vec3(1.0,0.51,0.19)*(0.084/(0.008+d*d)+24.0*exp(-45.0*d));
    return mix(sky,vapor,cloud)+sun*(1.0-cloud*0.6);
}

// Approximate skylight visibility from four opposing horizon pairs.
float alpineOpen(vec3 p) {
    float shade=0.0;
    for(int i=0;i<8;i++) {
        float a=float(i)*0.78539816;
        float r=(i%2==0)?0.26:1.3;
        float h=alpineHeight(p.xz+r*vec2(cos(a),sin(a)))-p.y;
        shade+=max(h,0.0)*inversesqrt(h*h+r*r);
    }
    return clamp(1.0-0.22*shade,0.14,1.0);
}

// Fresnel reflection of a second terrain ray. Use a low-frequency
// shading model in the reflection to avoid subpixel glints on the water.
vec3 alpineLake(vec3 p,vec3 rd,float footprint) {
    float a=iTime*2.09439510239;
    vec2 wind=vec2(cos(a),sin(a));
    vec3 ripples=gradientNoiseD(p.xz*vec2(5.0,22.0)+wind*0.61);
    vec3 capillary=gradientNoiseD(p.xz*vec2(19.0,59.0)-wind.yx*0.85);
    vec2 slope=ripples.yz*vec2(0.004,0.016)+capillary.yz*vec2(0.003,0.009)*
               (1.0-smoothstep(0.006,0.023,footprint));
    vec3 normal=normalize(vec3(slope.x,1.0,slope.y));
    vec3 r=reflect(rd,normal);
    vec3 origin=p+vec3(0,0.004,0);
    vec3 hit=traceAlpine(origin,r);
    vec3 reflected=alpineSky(r);
    if(hit.x>0.0) {
        vec3 q=origin+r*hit.x;
        vec3 n=calcNormal(q,0.054);
        float ice=smoothstep(1.8,2.1,q.y)*smoothstep(0.48,0.8,n.y);
        reflected=mix(vec3(0.033,0.048,0.065),vec3(0.23,0.35,0.5),ice);
        reflected+=vec3(1.0,0.48,0.18)*max(dot(n,ALPINE_SUN),0.0)*smoothstep(1.3,4.0,q.y)*(0.35+ice);
        reflected=mix(reflected,vec3(1.24,0.84,0.56),heightFog(p,r,hit.x,0.028,0.29));
    }
    float depth=max(0.0,p.y-alpineHeight(p.xz));
    vec3 body=mix(vec3(0.064,0.06,0.034),vec3(0.008,0.051,0.058),1.0-exp(-depth*26.0));
    float F=0.02+0.98*pow(1.0-clamp(dot(-rd,normal),0.0,1.0),5.0);
    return mix(body,reflected,F);
}

// March directly toward the light, measuring the minimum tangent
// clearance. The penumbra grows with blocker distance.
float alpineSunlight(vec3 p,vec3 n) {
    float t=0.052;
    float visibility=1.0;
    vec3 origin=p+0.035*n;
    for(int i=0;i<60;i++) {
        vec3 q=origin+t*ALPINE_SUN;
        float gap=q.y-alpineHeight(q.xz);
        visibility=min(visibility,smoothstep(-0.026,0.046,gap/t));
        if(visibility<0.001 || t>26.0)break;
        t+=0.029+0.081*t;
    }
    return visibility;
}

vec3 alpineRender(vec2 coord) {
    vec2 uv=(2.0*coord-iResolution.xy)/iResolution.y;
    float phase=2.09439510239*iTime;
    vec3 ro=vec3(0.15+0.32*sin(phase),2.1+0.08*sin(phase),9.25+0.75*cos(phase));
    ro.y=max(ro.y,alpineHeight(ro.xz)+0.7);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(0.0,1.9,-15.0),0.0),uv,1.8);
    vec3 hit=traceAlpine(ro,rd);
#if DEBUG_MODE == 4
    return debugHeat(hit.z/float(ALPINE_TRACE_STEPS));
#endif
    if(hit.x<0.0)return alpineSky(rd);
    vec3 p=ro+rd*hit.x;
    float footprint=hit.x*2.0/(iResolution.y*1.8);
    // A sub-texel stencil tracks the linear sampler's individual facets.
    // Span at least two atlas intervals for the shared macro normal.
#if DEBUG_MODE == 2
    vec3 n=calcNormal(p,max(0.002,footprint*0.5));
#else
    float stepSize=max(0.059,footprint*0.7);
    vec2 dx=vec2(stepSize,0.0);
    vec3 n=normalize(vec3(alpineHeight(p.xz-dx)-alpineHeight(p.xz+dx),
                          2.0*stepSize,
                          alpineHeight(p.xz-dx.yx)-alpineHeight(p.xz+dx.yx)));
#endif
    // Folded bedding in world space, with analytic noise gradients projected
    // onto the tangent plane so the cliff faces retain detail at any slope.
    vec3 q=p*vec3(4.0,7.0,4.0);
    float keep=1.0-smoothstep(0.008,0.045,footprint);
    float patchiness=fbm(p.xz*1.9,4);
    vec4 fold=gradientNoiseD(q);
    vec4 chip=gradientNoiseD(3.7*q+fold.x*1.4);
    vec4 grit=gradientNoiseD(12.4*q);
    float bed=dot(p,vec3(-1.7,6.1,1.1))+0.54*patchiness+0.21*fold.x;
    vec3 lamina=gradientNoiseD(vec2(bed,0.65*p.z));
    float grain=chip.x+0.6*grit.x*keep;
    float seam=smoothstep(0.05,0.24,lamina.x+0.19*grain);
    float snow=smoothstep(-0.09,0.095,min(p.y-SNOW_ALTITUDE+0.85*patchiness,
                 n.y-0.55+0.085*(p.y-2.0))+0.21*fold.x+0.21*grain);
    float grass=smoothstep(0.59,0.82,n.y+0.22*grain+0.18*fold.x)*
                (1.0-smoothstep(1.25,2.0,p.y+patchiness*0.42));
    vec3 bump=fold.yzw*0.16+chip.yzw*0.17+keep*grit.yzw*0.17+lamina.y*vec3(-0.05,0.24,0.05);
    vec3 m=normalize(n-(bump-n*dot(n,bump))*mix(1.0,0.13,snow));
    vec3 rock=mix(vec3(0.055,0.052,0.051),vec3(0.24,0.216,0.182),seam);
    vec3 turf=mix(vec3(0.021,0.035,0.015),vec3(0.2,0.157,0.048),
                  smoothstep(-0.28,0.4,patchiness+0.36*grain));
    // Dark conifer cover broken by sunlit clearings below the tree line.
    float grove=1.0-smoothstep(0.79,1.66,p.y+patchiness*0.85+0.22*grain);
    float crown=ridgedFbm(p.xz*10.0,3);
    turf=mix(turf,vec3(0.013,0.052,0.029)*(0.37+1.45*crown*crown),grove);
    vec3 albedo=mix(rock,turf,grass)*exp2(1.35*grain+0.65*fold.x);
    albedo=mix(albedo,vec3(0.81,0.89,0.99),snow);
#ifdef ALPINE_CACHE
    float weight;
    float openSky=alpineAtlas(p.xz,weight).y;
    if(weight<1.0) openSky=mix(alpineOpen(p),openSky,weight);
#else
    float openSky=alpineOpen(p);
#endif
    float shadow=alpineSunlight(p,n);
    vec3 col=shadePBR(m,-rd,ALPINE_SUN,albedo,0.78,0.0)*vec3(5.7,2.6,1.09)*shadow;
    col+=albedo*openSky*hemisphereLight(m,vec3(0.29,0.46,0.74),vec3(0.082,0.071,0.065));
#if DEBUG_MODE == 1
    return vec3(p.y/6.0);
#elif DEBUG_MODE == 2
    return n*0.5+0.5;
#elif DEBUG_MODE == 3
    return vec3(grass,1.0-grass,snow);
#endif
    // Clip the water plane to the first solid hit. Diagnostics retain the bare DEM.
    if(rd.y < -0.0001) {
        float t=(0.208-ro.y)/rd.y;
        if(t>0.0 && t<hit.x) {
            p=ro+t*rd;
            hit.x=t;
            col=alpineLake(p,rd,t*2.0/(iResolution.y*1.8));
        }
    }
    float d=length(rd-ALPINE_SUN);
    vec3 haze=vec3(0.39,0.54,0.76)+vec3(1.0,0.53,0.21)*0.076/(0.024+d*d);
    float fog=heightFog(ro,rd,hit.x,0.024,0.37);
    return mix(col,haze,fog)+vec3(1.0,0.4,0.13)*0.32*exp(-d*9.0);
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
#if DEBUG_MODE != 0
    vec3 col=alpineRender(fragCoord);
#else
    vec3 col=vec3(0);
    for(int i=0;i<4;i++) {
        vec2 offset=vec2(i%2,i/2)-0.5;
        col+=0.25*tonemapAgXPunchy(alpineRender(fragCoord+mat2(0.5,0.25,-0.25,0.5)*offset)*1.1);
    }
    col=linearToSrgb(col)+ditherTPDF(fragCoord,0);
#endif
    fragColor=vec4(col,1.0);
}
