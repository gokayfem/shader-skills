// Salt-marsh channels with connected topology: WFC hex-socket drainage network, glossy intertidal mudbanks,
// Spartina cordgrass & glasswort sward, raised dry earthen levees, shoreline WavesMask ripples and tidal animation.
// Reads solved topology/WavesMask textures from iChannel0/iChannel1 in the viewer, with an analytic standalone fallback.
// @render time=2.5
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6
#define DEBUG_MODE 0 // 0 final | 1 sockets & levels | 2 normals | 3 drainage reachability | 4 WavesMask | 5 levee clearance | 6 failure diagnostics

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;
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
// Random float in [0,1) for an integer-valued 3D input.
float hash13(vec3 p) {
    uvec3 q = uvec3(ivec3(floor(p)));
    return uintToUnit(pcgHash(q.x + pcgHash(q.y + pcgHash(q.z))));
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
// 2D value noise with analytic derivatives. Returns vec3(value, d/dx, d/dy).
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
// 2D value noise.
float valueNoise(vec2 p) { return valueNoiseD(p).x; }
// 3D value noise.
float valueNoise(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = quinticFade(f);
    return mix(mix(mix(hash13(i + vec3(0, 0, 0)), hash13(i + vec3(1, 0, 0)), u.x),
                   mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x), u.y),
               mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x),
                   mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x), u.y), u.z);
}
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

// ---- shader-skills library: pattern ----
// Hexagonal tiling with unit spacing between neighboring centers. Neighbors sit left/right, so hexes are pointy-top. Returns vec4(local offset from the hex center, integer-valued hex id).
vec4 hexGrid(vec2 p) {
    const vec2 s = vec2(1.0, 1.7320508);
    vec2 a = mod(p, s) - 0.5 * s;
    vec2 b = mod(p - 0.5 * s, s) - 0.5 * s;
    vec2 local = (dot(a, a) < dot(b, b)) ? a : b;
    vec2 center = p - local;
    vec2 id = floor(vec2(center.x * 2.0, center.y * 1.1547005) + 0.5);
    return vec4(local, id);
}
// Distance from a hexGrid local coordinate to its hexagon's edge (0.5 at the center, 0 on the edge).
float hexEdgeDistance(vec2 local) {
    vec2 a = abs(local);
    return 0.5 - max(a.x, dot(a, vec2(0.5, 0.8660254)));
}
// C2-smooth interior mask on a hexGrid cell: 0 with zero slope at the hex boundary, 1 inside margin from edges. Multiply procedural breakup noise by this window to keep socket profiles continuous across tile joins.
float hexInteriorWindow(vec2 local, float margin) {
    float t = clamp(hexEdgeDistance(local) / max(margin, 1e-4), 0.0, 1.0);
    return clamp(t * t * t * (t * (t * 6.0 - 15.0) + 10.0), 0.0, 1.0);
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
// Hemisphere light: sky color from above blended to ground color from below.
vec3 hemisphereLight(vec3 n, vec3 skyColor, vec3 groundColor) {
    return mix(groundColor, skyColor, 0.5 + 0.5 * n.y);
}

// ---- shader-skills library: water ----
// Angular frequency sqrt(g*k*tanh(k*depth)) for finite-depth gravity waves. Nonpositive inputs are clamped.
float waterDispersion(float k, float depth, float gravity) {
    k = max(k,0.0);
    float e = exp(-2.0*k*max(depth,0.0));
    return sqrt(max(gravity,0.0)*k*(1.0-e)/(1.0+e));
}
// Exact unpolarized dielectric Fresnel for a positive incident cosine and positive refractive indices. Returns 1 for total internal reflection. Caller chooses etaIncident/etaTransmitted for the ray's side.
float fresnelDielectric(float cosIncident, float etaIncident, float etaTransmitted) {
    float ci = clamp(abs(cosIncident),0.0,1.0);
    float ei = max(etaIncident,0.000001), et = max(etaTransmitted,0.000001);
    if (abs(ei-et)<0.0000001) return 0.0;
    float sinT2 = (ei*ei)/(et*et)*max(0.0,1.0-ci*ci);
    if (sinT2>=1.0) return 1.0;
    float ct = sqrt(max(0.0,1.0-sinT2));
    float rs = (ei*ci-et*ct)/max(ei*ci+et*ct,0.000001);
    float rp = (et*ci-ei*ct)/max(et*ci+ei*ct,0.000001);
    return clamp(0.5*(rs*rs+rp*rp),0.0,1.0);
}
// Beer-Lambert RGB transmittance exp(-extinction*pathLength). Negative extinction/path is clamped to zero. Use the refracted optical path, not vertical water depth. Attenuation alone does not add scattered light.
vec3 beerTransmittance(vec3 extinction, float pathLength) {
    return exp(-max(extinction,vec3(0.0))*max(pathLength,0.0));
}
// Analytic C2-smooth tidal channel cross-section: returns vec2(elevation, dh/ddist) for unsigned distance dist from the channel centerline. Flat at bedDepth inside floorWidth and bankHeight beyond halfWidth, with zero first and second derivatives at both endpoints for seam-free tile joins.
vec2 channelCrossSection(float dist, float floorWidth, float halfWidth, float bedDepth, float bankHeight) {
    float fw = max(floorWidth, 0.0);
    float span = max(halfWidth - fw, 1e-4);
    float d = abs(dist);
    if (d <= fw) return vec2(bedDepth, 0.0);
    if (d >= fw + span) return vec2(bankHeight, 0.0);
    float t = (d - fw) / span;
    float s = t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
    float ds = 30.0 * t * t * (t - 1.0) * (t - 1.0);
    return vec2(mix(bedDepth, bankHeight, s), (bankHeight - bedDepth) * ds / span);
}
// Shoreline-hugging wave ripples and foam mask from top-down shore distance (>= 0 in water) and water depth. Returns vec2(rippleOffset, foamMask). Vanishes on dry land (waterDepth <= 0) and attenuates subpixel bands.
vec2 shorelineWaveMask(float shoreDist, float waterDepth, float time, float wavelength, float footprint) {
    if (waterDepth <= 0.0) return vec2(0.0);
    float wl = max(wavelength, 0.05);
    float dist = max(shoreDist, 0.0);
    float keep = smoothstep(2.0, 6.0, wl / max(footprint, 1e-5));
    float shoreBand = exp(-dist / (2.5 * wl)) * smoothstep(0.0, 0.06, waterDepth);
    float phase = TAU * dist / wl + time * waterDispersion(TAU / wl, max(waterDepth, 0.05), 9.81);
    float ripple = 0.018 * shoreBand * keep * sin(phase);
    float crest = smoothstep(0.25, 0.92, 0.5 + 0.5 * sin(phase));
    float shallow = 1.0 - smoothstep(0.02, 0.34, waterDepth);
    float foam = clamp(shoreBand * (0.45 * shallow + 0.55 * crest * keep * exp(-dist / (1.4 * wl))), 0.0, 1.0);
    return vec2(ripple, foam);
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

// ---- shader-skills library: atmosphere ----
// Sun disk with antialiased edge and limb darkening (Neckel 1996). angularRadius in radians (the real sun is 0.00476; art often uses 3-10x). pixelAngle is the angular size of a pixel (about 2 / (iResolution.y * focal)). Returns a 0..1 shape tinted by limb darkening; multiply by a bright sun color (10-50).
vec3 sunDisk(vec3 rd, vec3 sunDir, float angularRadius, float pixelAngle) {
    float ang = acos(clamp(dot(rd, sunDir), -1.0, 1.0));
    float edge = 1.0 - smoothstep(angularRadius - pixelAngle, angularRadius + pixelAngle, ang);
    float r = clamp(ang / angularRadius, 0.0, 1.0);
    float muLimb = sqrt(max(1.0 - r * r, 0.0));
    vec3 limb = pow(vec3(muLimb), vec3(0.397, 0.503, 0.652));
    return edge * limb;
}

// ---- shader-skills library: post ----
// Triangular-PDF dither of +-1 LSB for 8-bit output. Add AFTER linearToSrgb, right before writing fragColor.
vec3 ditherTPDF(vec2 fragCoord, int frame) {
    vec2 r = hash22(vec2(floor(fragCoord) + 7919.0 * float(frame % 1024)));
    return vec3((r.x + r.y - 1.0) / 255.0);
}

// ---- shader ----
const float SEED = 40.0;
const float TIDE = 0.10;
const float FAILED_SEED = 0.0;
const float SUN_ANGLE = 0.35;
const float CAMERA_YAW = 0.0;
const float FLOOD_WAVE = 1.0;

const float SM_HEX_SPACING = 12.0;
const float SM_HEX_ROW_STEP = 10.3923048; // 12 * sqrt(3) / 2
const vec2 SM_GRID = vec2(9.0, 7.0);
const vec2 SM_ORIGIN = vec2(51.0, 31.1769145);
const vec2 SM_WORLD_MIN = vec2(-60.0, -42.0);
const vec2 SM_WORLD_SPAN = vec2(120.0, 84.0);

// Shared vertical datum (m, +Y up), aligned with salt_marsh_solver and glsl-studies fixtures
const float SM_BED_L0 = -0.86;
const float SM_BED_L1 = -0.68;
const float SM_OPEN = -0.62;
const float SM_BANK = 0.86;
const float SM_LEVEE = 1.48;
const float SM_TEST_TIDE = 0.18;
const float SM_FAR = 180.0;
const int SM_STEPS = 110;

const vec3 SM_EXTINCTION = vec3(1.18, 0.86, 1.38); // warm amber-olive estuarine silt attenuation (1/m)
const vec3 SM_WATER_BODY = vec3(0.026, 0.064, 0.056);

bool smHasBakedMap() {
    return iChannelResolution[0].x > 16.0;
}

vec2 smFieldUV(vec2 xz) {
    return clamp((xz - SM_WORLD_MIN) / SM_WORLD_SPAN, vec2(0.002), vec2(0.998));
}

// O(1) exact pointy-top odd-r hex lookup matching salt_marsh_solver.js (zero loops)
vec4 smWorldToHex(vec2 xz) {
    vec2 p = (xz + SM_ORIGIN) / SM_HEX_SPACING;
    vec4 hg = hexGrid(p);
    vec2 local = hg.xy * SM_HEX_SPACING;
    vec2 centerP = p - hg.xy;
    float r = floor(centerP.y / 0.8660254 + 0.5);
    float odd = mod(abs(r), 2.0);
    float c = floor(centerP.x - 0.5 * odd + 0.5);
    return vec4(local, c, r);
}

bool smInHexGrid(vec2 cr) {
    return cr.x >= -0.5 && cr.x <= SM_GRID.x - 0.5 && cr.y >= -0.5 && cr.y <= SM_GRID.y - 0.5;
}

// Standalone analytic salt-marsh fallback (used when no solver textures are bound, e.g. Shadertoy / gallery PNG)
vec4 smFallbackField(vec2 p) {
    float seedPhase = SEED * 1.37;
    float estuary = 1.0 - smoothstep(-28.0, -14.0, p.y + 3.2 * sin(p.x * 0.08 + seedPhase));
    float h = mix(SM_BANK, SM_OPEN, estuary);
    float wOff = mix(0.0, 0.14, smoothstep(-16.0, -4.0, p.y));

    float trunkAxis = 3.6 * sin(p.y * 0.075 + 0.4) - 1.5;
    float dTrunk = abs(p.x - trunkAxis);
    float forkY = -2.0;
    float branchSpan = max(p.y - forkY, 0.0);
    float leftAxis = trunkAxis - 0.62 * branchSpan - 2.2 * sin(branchSpan * 0.14);
    float rightAxis = trunkAxis + 0.58 * branchSpan + 1.8 * sin(branchSpan * 0.12 + 1.1);
    float dLeft = p.y > forkY ? abs(p.x - leftAxis) : length(p - vec2(trunkAxis, forkY));
    float dRight = p.y > forkY ? abs(p.x - rightAxis) : length(p - vec2(trunkAxis, forkY));
    float dTributary = abs(p.x - (rightAxis + 14.0 + 2.5 * sin(p.y * 0.09))) + max(-p.y - 6.0, 0.0) * 0.8;

    float mainD = p.y <= forkY ? dTrunk : min(dLeft, dRight);
    float lvl = smoothstep(-6.0, 6.0, p.y);
    float chH = channelCrossSection(mainD, mix(0.65, 0.45, lvl), mix(3.2, 2.45, lvl), mix(SM_BED_L0, SM_BED_L1, lvl), SM_BANK).x;
    float tribH = channelCrossSection(dTributary, 0.35, 2.0, SM_BED_L1, SM_BANK).x;
    h = min(h, min(chH, tribH));

    // Raised dry earthen levee ridge flanking the eastern side of the fork (strictly SM_LEVEE = 1.48 m)
    float leveeAxis = 13.5 + 2.0 * sin(p.y * 0.08);
    float dLevee = length(vec2(p.x - leveeAxis, max(abs(p.y - 3.0) - 14.0, 0.0)));
    float lvH = channelCrossSection(dLevee, 0.70, 3.10, SM_LEVEE, SM_BANK).x;
    float lvMask = clamp((lvH - SM_BANK) / (SM_LEVEE - SM_BANK), 0.0, 1.0);
    h = max(h, lvH);

    float waterRef = SM_TEST_TIDE + wOff;
    float shoreDist = clamp((waterRef - h) * 4.5, -12.0, 12.0);
    float feat = lvMask > 0.01 ? lvMask : -clamp((SM_BANK - h) / (SM_BANK - SM_BED_L0), 0.0, 1.0);
    return vec4(h, wOff, shoreDist, feat);
}

// Synthetic per-cell topology metadata for standalone fallback
vec4 smFallbackCell(vec2 cr) {
    float c = cr.x, r = cr.y;
    float kindBits = 0.0;
    float levelBits = 1365.0;
    float status = 0.0;
    float meta = 0.0;
    if (r < 0.5) {
        kindBits = 149796.0;
        levelBits = 0.0;
        status = 2.0;
    } else if (abs(c - 4.0) < 0.5 && r < 2.5) {
        kindBits = 64.0 + 65536.0;
        levelBits = 1365.0 - 16.0 - 1024.0;
        status = r < 1.5 ? 2.0 : 1.0;
        meta = r;
    } else if ((abs(c - 3.0) < 0.5 || abs(c - 5.0) < 0.5) && r >= 2.5 && r <= 5.5) {
        kindBits = 64.0 + 65536.0;
        status = 1.0;
        meta = r + 1.0;
    } else if (abs(c - 6.0) < 0.5 && r >= 2.5 && r <= 4.5) {
        kindBits = 3.0 + 1536.0;
        levelBits = 2.0 + 128.0 + 1365.0;
        status = 3.0;
    }
    if (FAILED_SEED > 0.5) {
        if (abs(c - 4.0) < 0.5 && abs(r - 2.0) < 0.5) {
            status = -1.0;
            meta = 45.0;
        } else if ((abs(c - 3.0) < 0.5 && abs(r - 2.0) < 0.5) ||
                   (abs(c - 5.0) < 0.5 && abs(r - 2.0) < 0.5) ||
                   (abs(c - 3.0) < 0.5 && abs(r - 3.0) < 0.5) ||
                   (abs(c - 4.0) < 0.5 && abs(r - 1.0) < 0.5)) {
            status = -2.0;
            meta = 63.0;
        }
    }
    return vec4(kindBits, levelBits, status, meta);
}

vec4 smSampleFieldRaw(vec2 xz) {
    if (smHasBakedMap()) {
        // C1-smooth cubic sub-texel UV interpolation (Inigo Quilez 1-tap trick): eliminates bilinear diamond faceting
        vec2 ts = iChannelResolution[0].xy;
        vec2 uv = smFieldUV(xz);
        vec2 q = uv * ts - 0.5;
        vec2 iq = floor(q);
        vec2 fq = fract(q);
        fq = fq * fq * (3.0 - 2.0 * fq);
        return texture(iChannel0, (iq + fq + 0.5) / ts);
    }
    return smFallbackField(xz);
}

// Interior-windowed organic bank warp: strictly zero at every hex edge (preserving exact socket continuity),
// gently meandering creek banks and estuary shorelines inside each cell in beauty mode.
vec2 smOrganicWarp(vec2 xz, vec2 hexLocal) {
    float win = hexInteriorWindow(hexLocal / SM_HEX_SPACING, 0.32);
    if (win <= 0.001) return vec2(0.0);
    vec2 seedOff = vec2(SEED * 2.31, SEED * 1.17);
    vec2 w = vec2(valueNoise(xz * 0.16 + seedOff) - 0.5,
                  valueNoise(xz * 0.16 - seedOff + vec2(11.3, 5.7)) - 0.5);
    return w * (1.75 * win);
}

vec4 smSampleField(vec2 xz, vec2 hexLocal) {
#if DEBUG_MODE == 0
    vec2 q = xz + smOrganicWarp(xz, hexLocal);
    vec4 f0 = smSampleFieldRaw(q);
    // Broaden steep intertidal bank corners & creek confluences with a gentle 4-tap fillet
    // while keeping raised dry levees (f0.a > 0.04) and deep open water untouched.
    if (f0.a < 0.04 && f0.r > -0.78 && f0.r < 0.855) {
        const float r = 0.95;
        vec4 fx1 = smSampleFieldRaw(q + vec2(r, 0.0));
        vec4 fx2 = smSampleFieldRaw(q - vec2(r, 0.0));
        vec4 fz1 = smSampleFieldRaw(q + vec2(0.0, r));
        vec4 fz2 = smSampleFieldRaw(q - vec2(0.0, r));
        float smoothH = 0.44 * f0.r + 0.14 * (fx1.r + fx2.r + fz1.r + fz2.r);
        float smoothB = 0.44 * f0.b + 0.14 * (fx1.b + fx2.b + fz1.b + fz2.b);
        float filletW = smoothstep(-0.78, -0.20, f0.r) * (1.0 - smoothstep(0.68, 0.855, f0.r));
        f0.r = mix(f0.r, smoothH, filletW * 0.85);
        f0.b = mix(f0.b, smoothB, filletW * 0.70);
    }
    return f0;
#else
    return smSampleFieldRaw(xz);
#endif
}

vec4 smSampleCell(vec2 cr) {
    if (smHasBakedMap()) {
        ivec2 ic = ivec2(clamp(cr, vec2(0.0), SM_GRID - 1.0));
        return texelFetch(iChannel1, ic, 0);
    }
    return smFallbackCell(cr);
}

// Fast terrain height used inside coarse raymarch steps (single field fetch + cheap 1-octave relief)
float smTerrainCoarse(vec2 xz, vec4 field, vec2 hexLocal) {
    float h = field.r;
    float win = hexInteriorWindow(hexLocal / SM_HEX_SPACING, 0.24);
    float bankMask = smoothstep(0.18, 0.78, h);
    float leveeMask = max(field.a, 0.0);
    float n0 = valueNoise(xz * 0.24 + vec2(SEED * 1.7, SEED * 0.9)) - 0.5;
    float bankZone = smoothstep(-0.35, 0.20, h) * (1.0 - smoothstep(0.56, 0.90, h));
    float asym = (valueNoise(xz * 0.13 + vec2(SEED * 0.71, -SEED * 0.43)) - 0.5) * 0.30;
    return h + win * (0.16 * n0 * bankMask * (1.0 - 0.72 * leveeMask)) + asym * bankZone * (1.0 - leveeMask);
}

// Lean C1-continuous macro terrain height for bisection & macro normals (world-space seamless across hex joins;
// fine micro-relief is applied analytically once at the hit point for sharper detail & higher GPU speed).
float smTerrainHeight(vec2 xz, vec4 field, vec2 hexLocal) {
    float h = field.r;
    float win = hexInteriorWindow(hexLocal / SM_HEX_SPACING, 0.24);
    float leveeMask = max(field.a, 0.0);
    float bankMask = smoothstep(0.18, 0.78, h);
    vec2 seedOff = vec2(SEED * 1.7, SEED * 0.9);
    float n0 = valueNoise(xz * 0.24 + seedOff) - 0.5;
    float n1 = valueNoise(xz * 0.62 - seedOff * 0.5) - 0.5;

    // Seamless world-space creek bank sculpting: inner point-bar mud deposition shelf vs terraced outer scarp
    float bankZone = smoothstep(-0.35, 0.20, h) * (1.0 - smoothstep(0.56, 0.90, h)) * (1.0 - leveeMask);
    float asym = valueNoise(xz * 0.13 + vec2(SEED * 0.71, -SEED * 0.43)) - 0.5;
    float pointBar = 0.30 * asym * bankZone;
    // Wave-cut micro-terracing & slumped mud shelves along steeper outer banks
    float slumpPhase = (h - 0.08) * 14.0 + 2.4 * n1;
    float terrace = 0.036 * sin(slumpPhase) * bankZone * (1.0 - smoothstep(-0.32, 0.16, asym));

    // Marsh plain broad undulation + world-space tussock hummocks
    float plainBroad = 0.16 * n0 * win;
    float plainMicro = 0.085 * n1 * bankMask * (1.0 - 0.80 * leveeMask);

    // Sculpted dry levee: compacted crown micro-relief (>= 0 so dry crest never drops below SM_LEVEE = 1.48 m)
    float crownMask = smoothstep(0.52, 0.92, leveeMask);
    float shoulderMask = smoothstep(0.08, 0.45, leveeMask) * (1.0 - crownMask);
    float leveeCrown = (0.060 * (1.0 - abs(2.0 * valueNoise(xz * 0.55 + seedOff) - 1.0)) + 0.024 * abs(n1)) * crownMask;
    float leveeShoulder = 0.055 * n1 * shoulderMask;

    return h + plainBroad * bankMask * (1.0 - 0.72 * leveeMask) + plainMicro + pointBar + terrace + leveeCrown + leveeShoulder;
}

float smWaterLevel(vec4 field) {
    float surge = 0.035 * FLOOD_WAVE * sin(iTime * 0.55);
    return TIDE + field.g + surge;
}

vec3 smSunDir() {
    float a = -0.88 + SUN_ANGLE;
    return normalize(vec3(sin(a) * 0.95, 0.24 + 0.08 * cos(SUN_ANGLE), cos(a) * 0.95));
}

// Warm coastal late-afternoon estuary sky (rich linear cobalt zenith -> golden-apricot sunlit horizon)
vec3 smSky(vec3 rd, vec3 sun) {
    float y = max(rd.y, 0.002);
    float s = max(dot(rd, sun), 0.0);
    vec3 zenith = vec3(0.022, 0.095, 0.32);
    vec3 horizon = mix(vec3(0.24, 0.38, 0.52), vec3(0.98, 0.52, 0.20), pow(s, 1.8));
    vec3 col = mix(horizon, zenith, pow(clamp(y, 0.0, 1.0), 0.42));
    col += vec3(0.75, 0.34, 0.10) * pow(s, 5.5) * (1.0 - 0.50 * clamp(y, 0.0, 1.0));
    vec2 q = rd.xz / (y + 0.075);
    q = rot2(0.55) * q * vec2(0.65, 1.35) + vec2(8.0 + iTime * 0.015, 3.0);
    float cl = 0.65 * (0.5 + 0.5 * fbm(q * 0.65, 3)) + 0.35 * (0.5 + 0.5 * valueNoise(q * 2.4));
    float vapor = smoothstep(0.47, 0.74, cl) * smoothstep(0.015, 0.18, y);
    vec3 cDark = mix(vec3(0.16, 0.22, 0.34), vec3(0.52, 0.34, 0.22), pow(s, 2.2));
    vec3 cLit = vec3(1.52, 1.04, 0.62);
    col = mix(col, mix(cDark, cLit, smoothstep(0.45, 0.72, cl) * (0.50 + 0.50 * pow(s, 2.0))), vapor * 0.85);
    col += vec3(5.8, 3.8, 1.8) * sunDisk(rd, sun, 0.014, 0.005);
    return col;
}

// Fast heightfield raymarch against max(terrain, water) + 6-step full-detail bisection
vec3 smTrace(vec3 ro, vec3 rd) {
    float t = 0.05, prevT = 0.0;
    float ceiling = SM_LEVEE + 0.30;
    if (ro.y > ceiling) {
        if (rd.y >= -0.0001) return vec3(-1.0, 0.0, 0.0);
        t = max(t, (ro.y - ceiling) / (-rd.y));
        prevT = t;
    }
    float closing = max(0.22, max(-rd.y, 0.0) + 1.50 * length(rd.xz));
    for (int i = 0; i < SM_STEPS; i++) {
        vec3 p = ro + rd * t;
        if (p.y > ceiling + 0.1 && rd.y >= 0.0) return vec3(-1.0, 0.0, float(i));
        vec4 hx = smWorldToHex(p.xz);
        vec4 f = smSampleField(p.xz, hx.xy);
        float surf = max(smTerrainCoarse(p.xz, f, hx.xy), smWaterLevel(f));
        float gap = p.y - surf;
        if (gap <= 0.0) {
            float lo = prevT, hi = t;
            for (int j = 0; j < 6; j++) {
                float mid = 0.5 * (lo + hi);
                vec3 q = ro + rd * mid;
                vec4 hxq = smWorldToHex(q.xz);
                vec4 fq = smSampleField(q.xz, hxq.xy);
                float sq = max(smTerrainHeight(q.xz, fq, hxq.xy), smWaterLevel(fq));
                if (q.y > sq) lo = mid; else hi = mid;
            }
            return vec3(0.5 * (lo + hi), 1.0, float(i));
        }
        prevT = t;
        t += max(0.10 + 0.011 * t, min(gap / closing, 3.0));
        if (t > SM_FAR) break;
    }
    return vec3(-1.0, 0.0, float(SM_STEPS));
}

float smShadow(vec3 p, vec3 sun) {
    float vis = 1.0;
    float t = 0.30;
    for (int i = 0; i < 18; i++) {
        vec3 q = p + sun * t;
        if (q.y > SM_LEVEE + 0.25) break;
        vec4 hxq = smWorldToHex(q.xz);
        vec4 fq = smSampleField(q.xz, hxq.xy);
        float g = q.y - smTerrainCoarse(q.xz, fq, hxq.xy);
        vis = min(vis, clamp(0.5 + g / (0.08 + 0.07 * t), 0.0, 1.0));
        if (vis < 0.01) break;
        t += clamp(g * 0.72, 0.30 + 0.11 * t, 2.8);
    }
    return vis;
}

vec3 smTerrainNormal(vec2 xz, float eps) {
    vec2 e = vec2(eps, 0.0);
    vec4 hpx = smWorldToHex(xz + e.xy), hmx = smWorldToHex(xz - e.xy);
    vec4 hpz = smWorldToHex(xz + e.yx), hmz = smWorldToHex(xz - e.yx);
    float hx = smTerrainHeight(xz + e.xy, smSampleField(xz + e.xy, hpx.xy), hpx.xy) -
               smTerrainHeight(xz - e.xy, smSampleField(xz - e.xy, hmx.xy), hmx.xy);
    float hz = smTerrainHeight(xz + e.yx, smSampleField(xz + e.yx, hpz.xy), hpz.xy) -
               smTerrainHeight(xz - e.yx, smSampleField(xz - e.yx, hmz.xy), hmz.xy);
    return normalize(vec3(-hx, 2.0 * eps, -hz));
}

vec3 smSocketColor(int kind) {
    if (kind == 1) return vec3(0.08, 0.85, 0.95); // inlet: cyan
    if (kind == 2) return vec3(0.98, 0.52, 0.10); // outlet: orange
    if (kind == 3) return vec3(0.96, 0.84, 0.22); // levee: gold
    if (kind == 4) return vec3(0.10, 0.36, 0.86); // open-water: blue
    return vec3(0.32, 0.42, 0.24);                // mudbank: olive
}

int smNearestEdgeDir(vec2 local) {
    float ang = atan(local.y, local.x);
    if (ang < 0.0) ang += TAU;
    return int(mod(floor(ang / (TAU / 6.0) + 0.5), 6.0));
}

vec3 smDebugOverlay(vec3 p, vec3 n, vec4 field, vec4 hx, vec4 cellData, float ground, float waterLvl, float footprint) {
    bool inGrid = smInHexGrid(hx.zw);
    float relief = 0.38 + 0.62 * max(dot(n, normalize(vec3(-0.4, 0.85, 0.3))), 0.0);
    vec2 localUnit = hx.xy / SM_HEX_SPACING;
    float edgeDist = hexEdgeDistance(localUnit);
    float hexLine = inGrid ? (1.0 - smoothstep(0.012, 0.032, edgeDist)) : 0.0;
    int kindBits = int(cellData.r + 0.5);
    int levelBits = int(cellData.g + 0.5);
    float status = inGrid ? cellData.b : -4.0;
    float meta = cellData.a;
    int dir = smNearestEdgeDir(hx.xy);
    int edgeKind = (kindBits >> (dir * 3)) & 7;
    int edgeLevel = (levelBits >> (dir * 2)) & 3;

#if DEBUG_MODE == 1
    if (!inGrid) return vec3(0.10, 0.12, 0.13) * relief;
    vec3 base = status < -0.5 ? vec3(0.18, 0.16, 0.22)
              : status > 2.5 ? vec3(0.54, 0.44, 0.22)
              : status > 1.5 ? vec3(0.10, 0.24, 0.42)
              : status > 0.5 ? vec3(0.10, 0.36, 0.38)
              : vec3(0.24, 0.30, 0.18);
    vec3 col = base * relief;
    float edgeBand = 1.0 - smoothstep(0.025, 0.12, edgeDist);
    float lvlRing = smoothstep(0.12, 0.145, edgeDist) * (1.0 - smoothstep(0.165, 0.195, edgeDist));
    vec3 lvlCol = edgeLevel == 0 ? vec3(0.15, 0.55, 0.95) : (edgeLevel == 1 ? vec3(0.45, 0.95, 0.55) : vec3(1.0, 0.92, 0.45));
    col = mix(col, smSocketColor(edgeKind), edgeBand * 0.88);
    col = mix(col, lvlCol, lvlRing * 0.85);
    col = mix(col, vec3(0.05), hexLine * 0.75);
    return col;
#elif DEBUG_MODE == 2
    return n * 0.5 + 0.5;
#elif DEBUG_MODE == 3
    if (!inGrid) return vec3(0.10, 0.12, 0.13) * relief;
    vec3 col = vec3(0.16, 0.18, 0.15) * relief;
    if (status > 1.5 && status < 2.5) {
        col = vec3(0.08, 0.52, 0.95) * (0.55 + 0.45 * relief);
    } else if (status > 0.5 && status < 1.5) {
        float normDist = clamp(meta / 10.0, 0.0, 1.0);
        vec3 drainCol = mix(vec3(0.05, 0.88, 0.78), vec3(0.65, 0.95, 0.22), normDist);
        float pulse = 0.5 + 0.5 * sin(length(hx.xy) * 1.1 - iTime * 3.5 + meta * 1.4);
        col = drainCol * (0.55 + 0.45 * relief) + vec3(0.12, 0.22, 0.18) * pulse * smoothstep(0.0, 0.2, waterLvl - ground);
    } else if (status > 2.5) {
        col = vec3(0.72, 0.58, 0.24) * relief;
    } else if (status < -0.5 && status > -1.5) {
        col = vec3(1.0, 0.10, 0.14) * (0.65 + 0.35 * sin(iTime * 5.0));
    } else if (status < -1.5 && status > -2.5) {
        col = vec3(0.95, 0.48, 0.08) * (0.65 + 0.35 * relief);
    }
    col = mix(col, vec3(0.04), hexLine * 0.65);
    return col;
#elif DEBUG_MODE == 4
    float shoreDist = field.b;
    float depth = max(waterLvl - ground, 0.0);
    vec2 wm = shorelineWaveMask(max(shoreDist, 0.0), depth, iTime * FLOOD_WAVE, 1.45, footprint);
    vec3 dryCol = mix(vec3(0.28, 0.24, 0.18), vec3(0.12, 0.14, 0.11), clamp(-shoreDist / 5.0, 0.0, 1.0));
    vec3 wetCol = mix(vec3(0.06, 0.72, 0.82), vec3(0.04, 0.14, 0.36), clamp(shoreDist / 6.0, 0.0, 1.0));
    vec3 col = shoreDist >= 0.0 ? wetCol : dryCol;
    col = mix(col, vec3(0.96, 0.98, 1.0), wm.y * 0.90);
    float shoreLine = 1.0 - smoothstep(0.0, 0.28, abs(shoreDist));
    col = mix(col, vec3(1.0, 0.88, 0.35), shoreLine * 0.85);
    return col;
#elif DEBUG_MODE == 5
    float clearance = ground - (SM_TEST_TIDE + field.g);
    vec3 col;
    if (clearance < 0.0) {
        col = mix(vec3(0.04, 0.16, 0.44), vec3(0.14, 0.56, 0.78), clamp(1.0 + clearance / 1.1, 0.0, 1.0));
    } else if (clearance < 0.75) {
        col = mix(vec3(0.68, 0.50, 0.24), vec3(0.42, 0.66, 0.28), clearance / 0.75);
    } else {
        col = mix(vec3(0.20, 0.86, 0.42), vec3(0.96, 0.99, 0.86), clamp((clearance - 0.75) / 0.55, 0.0, 1.0));
    }
    col *= (0.45 + 0.55 * relief);
    float testLine = 1.0 - smoothstep(0.0, 0.045, abs(clearance));
    float leveeLine = 1.0 - smoothstep(0.0, 0.055, abs(ground - 1.15));
    col = mix(col, vec3(1.0, 0.28, 0.15), testLine);
    col = mix(col, vec3(1.0, 1.0, 1.0), leveeLine * 0.85);
    return col;
#elif DEBUG_MODE == 6
    if (!inGrid) return vec3(0.09, 0.10, 0.12) * relief;
    vec3 col = vec3(0.32, 0.34, 0.33) * relief;
    if (status < -2.5) {
        col = vec3(0.14, 0.16, 0.19) * relief;
    } else if (status < -1.5) {
        int cMask = int(meta + 0.5);
        bool onConflictEdge = ((cMask >> dir) & 1) == 1;
        col = mix(vec3(0.92, 0.46, 0.08), smSocketColor(edgeKind), 0.32) * (0.55 + 0.45 * relief);
        if (onConflictEdge && edgeDist < 0.11) {
            col = mix(vec3(1.0, 0.92, 0.25), vec3(1.0, 0.18, 0.08), 0.5 + 0.5 * sin(iTime * 6.0));
        }
    } else if (status < -0.5) {
        int fMask = int(meta + 0.5);
        bool onConflictEdge = ((fMask >> dir) & 1) == 1;
        float hatch = smoothstep(0.35, 0.65, sin((hx.x + hx.y) * 2.4) * sin((hx.x - hx.y) * 2.4));
        float pulse = 0.72 + 0.28 * sin(iTime * 5.0);
        col = mix(vec3(0.95, 0.06, 0.12), vec3(1.0, 0.92, 0.88), hatch * 0.35) * pulse;
        if (onConflictEdge && edgeDist < 0.13) {
            col = vec3(1.0, 1.0, 0.25);
        }
    } else if (status > 2.5) {
        col = vec3(0.56, 0.48, 0.32) * relief;
    } else if (status > 0.5) {
        col = vec3(0.20, 0.42, 0.48) * relief;
    }
    col = mix(col, vec3(0.03), hexLine * 0.75);
    return col;
#else
    return vec3(0.0);
#endif
}

vec3 renderSaltMarsh(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float yaw = CAMERA_YAW * 0.85;
    vec3 target = vec3(0.5, 0.35, 3.0);
    vec2 orbit = rot2(yaw) * vec2(-16.0, -37.0);
    vec3 ro = vec3(orbit.x, 12.2, orbit.y);
    vec3 rd = cameraRay(cameraMatrix(ro, target, 0.0), uv, 1.65);
    vec3 sun = smSunDir();
    vec3 skyCol = smSky(rd, sun);

    vec3 hit = smTrace(ro, rd);
    if (hit.x < 0.0) {
#if DEBUG_MODE != 0
        return linearToSrgb(tonemapAgX(skyCol * 0.82));
#else
        return skyCol;
#endif
    }

    vec3 p = ro + rd * hit.x;
    float footprint = max(0.002, 2.0 * hit.x / (iResolution.y * 1.65));
    vec4 hx = smWorldToHex(p.xz);
    vec4 field = smSampleField(p.xz, hx.xy);
    vec4 cellData = smSampleCell(hx.zw);
    float ground = smTerrainHeight(p.xz, field, hx.xy);
    float waterLvl = smWaterLevel(field);
    float depth = max(waterLvl - ground, 0.0);
    vec3 n = smTerrainNormal(p.xz, max(0.24, footprint * 0.90));

#if DEBUG_MODE != 0
    vec3 dbg = smDebugOverlay(p, n, field, hx, cellData, ground, waterLvl, footprint);
    return mix(dbg, vec3(0.14, 0.17, 0.21), 1.0 - exp(-hit.x * 0.0024));
#endif

    // Rich coastal salt-marsh materials in linear space (world-space continuous across all hex tile boundaries)
    float seedShift = SEED * 0.73;
    float micro = 0.5 + 0.5 * fbm(p.xz * 1.35 + seedShift, 3);
    float patchN = 0.5 + 0.5 * fbm(p.xz * 0.14 - seedShift, 3);
    float glassN = 0.5 + 0.5 * fbm(p.xz * 0.085 + vec2(4.2, -2.7), 3);
    float tussockN = ridgedFbm(p.xz * 1.35 + vec2(seedShift, -seedShift * 0.5), 3);
    float detailFade = 1.0 - smoothstep(0.025, 0.22, footprint);
    float fineFade = 1.0 - smoothstep(0.012, 0.11, footprint);
    float leveeMask = max(field.a, 0.0);
    float slopeAmt = clamp(1.0 - n.y, 0.0, 1.0);

    // Multi-scale Spartina cordgrass & russet glasswort drifts with tussock micro-clumping & trough AO
    vec3 oliveSward = vec3(0.048, 0.102, 0.022);
    vec3 goldenSward = vec3(0.31, 0.215, 0.052);
    vec3 cordgrass = mix(oliveSward, goldenSward, clamp(patchN * 0.85 + 0.35 * (micro - 0.5) + 0.18 * (tussockN - 0.5), 0.0, 1.0));
    vec3 glasswort = vec3(0.23, 0.078, 0.034);
    vec3 sward = mix(cordgrass, glasswort, smoothstep(0.52, 0.78, glassN) * 0.58);
    // Tussock root darkening in shaded hollows + footprint-filtered anisotropic grass blades
    float clumpAO = 0.74 + 0.26 * smoothstep(0.18, 0.82, tussockN);
    float bladeVal = valueNoise(vec2(p.x + 0.42 * p.z, p.z) * vec2(9.0, 2.6) + 2.4 * micro);
    sward *= clumpAO * (0.84 + 0.38 * bladeVal * detailFade);

    // Exposed intertidal mudflat & slumped bank scarp: capillary darkening + mineral silt banding
    float heightAboveWater = ground - waterLvl;
    float capillaryWet = exp(-max(heightAboveWater, 0.0) / 0.26);
    float dampZone = 1.0 - smoothstep(0.04, 0.72, heightAboveWater);
    float mudRipple = 0.5 + 0.5 * sin(field.b * 8.5 + 3.2 * fbm(p.xz * 0.95, 2));
    vec3 drySilt = mix(vec3(0.145, 0.118, 0.082), vec3(0.225, 0.182, 0.122), micro);
    vec3 wetSilt = mix(vec3(0.032, 0.027, 0.021), vec3(0.068, 0.056, 0.042), micro * 0.7 + 0.3 * mudRipple);
    vec3 mud = mix(drySilt, wetSilt, clamp(0.45 * dampZone + 0.65 * capillaryWet, 0.0, 1.0));
    // Darker humic peat strata exposed on steep eroded scarp faces
    float scarpStrata = smoothstep(0.08, 0.34, slopeAmt) * smoothstep(0.20, 0.78, ground);
    mud = mix(mud, vec3(0.042, 0.032, 0.022), scarpStrata * (0.45 + 0.35 * sin(ground * 22.0 + micro * 3.0)));

    // Tufted grass shoulder & dark wrack line along high-tide bank edge and levee toe
    float shoulderNoise = 0.22 * (tussockN - 0.5) + 0.14 * (micro - 0.5);
    float grassMask = smoothstep(0.56, 0.86, ground + shoulderNoise) * (1.0 - smoothstep(0.20, 0.48, slopeAmt));
    // Wrack drift (dried dark sea-reeds & kelp litter at mean high-water line ~0.78 m)
    float wrackBand = exp(-((ground - 0.78) * (ground - 0.78)) / 0.014) * smoothstep(0.45, 0.78, fbm(p.xz * 0.85 + 3.1, 2));
    vec3 wrackCol = vec3(0.052, 0.042, 0.025);

    // Sculpted dry levee: grass-tufted lower shoulders transitioning organically to compacted clay-loam & shell-hash crown
    float crownNoise = 0.24 * (micro - 0.5) + 0.14 * (tussockN - 0.5);
    float crownMask = smoothstep(0.46, 0.84, leveeMask + crownNoise);
    float shoulderTufts = smoothstep(0.24, 0.70, tussockN * 0.70 + 0.40 * patchN) * (1.0 - crownMask) * smoothstep(0.05, 0.40, leveeMask);
    float shellHash = smoothstep(0.78, 0.94, valueNoise(p.xz * 9.5 + vec2(3.1 * micro, -2.4 * micro))) * fineFade;
    float crownTrack = smoothstep(0.32, 0.85, ridgedFbm(p.xz * 0.85 + seedShift, 2));
    vec3 leveeClay = mix(vec3(0.145, 0.112, 0.070), vec3(0.275, 0.218, 0.132), micro * 0.60 + 0.40 * crownTrack);
    // Warm compacted earth with subtle pale shell-hash flecks & dry wind-bleached upland sedge
    vec3 leveeCrown = mix(leveeClay, vec3(0.42, 0.37, 0.26), shellHash * 0.36);
    leveeCrown = mix(leveeCrown, vec3(0.24, 0.195, 0.085), smoothstep(0.52, 0.84, patchN) * 0.38);
    // Subtle moist toe darkening where levee base meets marsh plain
    float leveeToe = smoothstep(0.03, 0.18, leveeMask) * (1.0 - smoothstep(0.18, 0.44, leveeMask));
    vec3 leveeCol = mix(sward * 0.94, leveeCrown, crownMask);
    leveeCol = mix(leveeCol, cordgrass * 1.06, shoulderTufts * 0.72);
    leveeCol *= 1.0 - 0.18 * leveeToe * dampZone;

    vec3 albedo = mix(mud, sward, grassMask * (1.0 - 0.88 * crownMask));
    albedo = mix(albedo, leveeCol, smoothstep(0.08, 0.52, leveeMask));
    albedo = mix(albedo, wrackCol, wrackBand * 0.62 * (1.0 - crownMask));

    // Seamless world-space multi-scale micro-bump normal: wind-combed Spartina blades, compacted levee grain,
    // and smooth slumped wet-mud rills (carefully scaled so close-ups read organic, never pebbly/gravelly).
    vec2 grassCoord = rot2(0.42) * p.xz * vec2(1.45, 3.20) + seedShift;
    vec2 earthCoord = p.xz * mix(2.2, 3.4, crownMask) - seedShift * 0.6;
    vec3 gnGrass = gradientNoiseD(grassCoord);
    vec3 gnEarth = gradientNoiseD(earthCoord);
    vec3 gnFine = gradientNoiseD(p.xz * 6.8 + seedShift * 0.3);
    vec2 grassBump = rot2(-0.42) * gnGrass.yz * 0.105 + gnFine.yz * (0.045 * fineFade);
    vec2 earthBump = gnEarth.yz * 0.120 + gnFine.yz * (0.055 * fineFade);
    vec2 microGrad = mix(earthBump, grassBump, grassMask * (1.0 - crownMask));
    // Gentle intertidal mud-ripple micro-ridges & drainage rills on exposed wet banks
    vec3 gnRill = gradientNoiseD(p.xz * vec2(1.6, 3.0) + vec2(field.b * 1.2, -field.b * 0.7));
    float mudRillW = dampZone * (1.0 - grassMask) * (1.0 - leveeMask) * 0.095 * detailFade;
    n = normalize(n + vec3(microGrad.x, 0.0, microGrad.y) * detailFade + vec3(gnRill.y, 0.0, gnRill.z) * mudRillW);

    // Warm late-afternoon sun + cool coastal sky hemisphere + soft shadows
    float vis = smShadow(p + n * 0.06, sun);
    vec3 sunCol = vec3(3.15, 2.02, 1.08);
    vec3 skyAmb = hemisphereLight(n, vec3(0.20, 0.32, 0.50), vec3(0.09, 0.075, 0.05));
    float ndl = max(dot(n, sun), 0.0);
    vec3 col = albedo * (skyAmb + sunCol * ndl * vis);

    // Glossy capillary wet-mud sheen + silky Fresnel sky reflection on wet mudflats (velvety, zero noisy sparkles)
    float wetSpecMask = clamp(0.38 * dampZone + 0.85 * capillaryWet, 0.0, 1.0) * (1.0 - grassMask) * (1.0 - crownMask);
    float scarpTame = 1.0 - 0.74 * smoothstep(0.18, 0.48, slopeAmt);
    float mudRough = mix(0.40, 0.19, capillaryWet);
    col += specularGGX(n, -rd, sun, mudRough, vec3(0.036)) * sunCol * vis * wetSpecMask * scarpTame * 1.05;
    float mudFres = fresnelDielectric(max(dot(n, -rd), 0.0), 1.0, 1.333) * capillaryWet * wetSpecMask * (0.45 + 0.55 * scarpTame);
    vec3 mudRefl = smSky(normalize(vec3(reflect(rd, n).x, max(reflect(rd, n).y, 0.025), reflect(rd, n).z)), sun);
    col = mix(col, col + mudRefl * 0.50, mudFres * 0.58);
    float swardBack = grassMask * (1.0 - crownMask) * pow(clamp(dot(rd, sun), 0.0, 1.0), 3.0) * vis;
    col += albedo * vec3(1.55, 1.25, 0.45) * swardBack * 0.55;

    // Reflective tidal water with non-periodic multi-scale capillary ripples (gradientNoiseD) + shallow Beer-Lambert silt glow
    if (depth > 0.0) {
        float organicWarp = 0.65 * (valueNoise(p.xz * 0.55 + vec2(iTime * 0.10, 0.0)) - 0.5);
        float shoreDist = max(field.b + organicWarp, 0.0);
        vec2 shoreWM = shorelineWaveMask(shoreDist, depth, iTime * FLOOD_WAVE, 1.55, footprint);
        float wfp = footprint / max(abs(rd.y), 0.15);
        float rippleFade = 1.0 - smoothstep(0.02, 0.25, wfp);
        float fineRippleFade = 1.0 - smoothstep(0.008, 0.10, wfp);
        float tFlow = iTime * max(FLOOD_WAVE, 0.05);

        // 3 rotated, independently advected gradient-noise capillary layers -> crisp organic ripples, zero zebra striping!
        vec2 q0 = rot2(0.32) * p.xz * vec2(0.48, 0.96) + vec2(tFlow * 0.28, -tFlow * 0.48);
        vec2 q1 = rot2(-0.88) * p.xz * vec2(1.12, 1.95) + vec2(-tFlow * 0.58, tFlow * 0.42);
        vec2 q2 = rot2(1.42) * p.xz * vec2(2.55, 3.85) + vec2(tFlow * 0.95, tFlow * 0.68);
        vec3 rn0 = gradientNoiseD(q0);
        vec3 rn1 = gradientNoiseD(q1);
        vec3 rn2 = gradientNoiseD(q2);
        vec2 capSlope = (rot2(-0.32) * rn0.yz * 0.044 + rot2(0.88) * rn1.yz * 0.032) * rippleFade
                      + (rot2(-1.42) * rn2.yz * 0.018) * fineRippleFade;
        capSlope *= (0.35 + 0.65 * FLOOD_WAVE);

        // Gentle non-periodic shoreline lapping wavelet strictly near wet bank margin
        vec2 shoreGrad = vec2(smSampleFieldRaw(p.xz + vec2(0.65, 0.0)).b - smSampleFieldRaw(p.xz - vec2(0.65, 0.0)).b,
                              smSampleFieldRaw(p.xz + vec2(0.0, 0.65)).b - smSampleFieldRaw(p.xz - vec2(0.0, 0.65)).b);
        vec2 shoreDir = length(shoreGrad) > 1e-4 ? normalize(shoreGrad) : vec2(0.0, 1.0);
        float shoreAtten = exp(-shoreDist * 0.95) * (0.55 + 0.45 * rn0.x);
        vec2 slope = capSlope + shoreDir * (shoreWM.x * 0.42 * shoreAtten);
        vec3 wn = normalize(vec3(-slope.x, 1.0, -slope.y));

        vec3 v = -rd;
        float F = fresnelDielectric(max(dot(wn, v), 0.0), 1.0, 1.333);
        vec3 reflDir = reflect(rd, wn);
        vec3 reflCol = smSky(normalize(vec3(reflDir.x, max(reflDir.y, 0.012), reflDir.z)), sun) * (0.76 + 0.24 * vis);

        // Beer-Lambert shallow silt translucency: warm rippled submerged mud glows cleanly through shallow margins
        // before attenuating into deep olive-teal estuarine water
        float optPath = depth / max(abs(rd.y), 0.28);
        vec3 trans = beerTransmittance(SM_EXTINCTION, optPath);
        vec3 subBed = mix(vec3(0.11, 0.085, 0.052), vec3(0.19, 0.15, 0.092), 0.5 + 0.5 * rn1.x) * (skyAmb + sunCol * 0.68 * vis);
        vec3 waterCol = subBed * trans + SM_WATER_BODY * (skyAmb + sunCol * 0.36) * (1.0 - trans);
        vec3 glint = specularGGX(wn, v, sun, mix(0.038, 0.14, smoothstep(0.02, 0.20, footprint)), vec3(0.02037)) * sunCol * vis * 2.4;
        vec3 surface = waterCol * (1.0 - F) + reflCol * F + glint;

        // Delicate patchy sea-foam wisps strictly hugging the shallow meniscus
        float foamPatch = smoothstep(0.38, 0.78, valueNoise(p.xz * 2.1 + vec2(tFlow * 0.16, -tFlow * 0.09)));
        float shoreEdge = (1.0 - smoothstep(0.0, 0.42, shoreDist)) * shoreWM.y * foamPatch;
        surface = mix(surface, vec3(0.80, 0.82, 0.78) * (skyAmb + sunCol * 0.38 * vis), shoreEdge * 0.32);
        // Smooth capillary meniscus transition at water contact (no hard dark seam)
        col = mix(col * 0.82, surface, smoothstep(0.0, 0.045, depth));
    }

    // In beauty mode, when viewing a failed seed, outline the exact failing cell & conflicting neighbors
    if (smInHexGrid(hx.zw) && cellData.b < -0.5 && cellData.b > -2.5) {
        float edgeDist = hexEdgeDistance(hx.xy / SM_HEX_SPACING);
        float rim = 1.0 - smoothstep(0.02, 0.085, edgeDist);
        float pulse = 0.65 + 0.35 * sin(iTime * 5.0);
        vec3 alertCol = cellData.b > -1.5 ? vec3(1.8, 0.10, 0.12) * pulse : vec3(1.4, 0.55, 0.08);
        col = mix(col, alertCol, rim * 0.90);
    }

    // Subtle warm coastal horizon haze
    float haze = 1.0 - exp(-hit.x * 0.0022);
    col = mix(col, smSky(normalize(vec3(rd.x, 0.03, rd.z)), sun) * 0.90, haze);
    return col;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = renderSaltMarsh(fragCoord);
#if DEBUG_MODE == 0
    col = linearToSrgb(tonemapAgX(col * 1.15));
#endif
    fragColor = vec4(col + ditherTPDF(fragCoord, iFrame), 1.0);
}
