// Shared GLSL ES 3.00 library for Forest LOD (terrain, sky, wind, octahedral atlas, shading, tonemap).
// Prepend `#version 300 es\nprecision highp float;\n` when compiling vertex/fragment programs.

const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;

// Representation IDs stored in G-buffer and displayed in DEBUG_MODE 3
const float REP_SKY      = 0.0;
const float REP_TERRAIN  = 1.0;
const float REP_MESH     = 2.0;
const float REP_IMPOSTOR = 3.0;
const float REP_CARD     = 4.0;

// Atlas parameters (must match atlas-baker.js)
const int   ATLAS_GRID = 8;
const int   ATLAS_TILE = 128;
const float IMPOSTOR_SHELL = 0.15;

// Low golden afternoon sun shining obliquely across the ridge (back-side rim illumination)
vec3 forestSunDir() {
    return normalize(vec3(-0.56, 0.23, 0.79));
}

float terrainHeight(vec2 xz) {
    float slope = 0.115 * xz.y;
    float undul = 1.15 * sin(0.085 * xz.x + 0.035 * xz.y)
                + 0.65 * cos(0.145 * xz.y - 0.065 * xz.x)
                + 0.28 * sin(0.28 * xz.x + 0.21 * xz.y);
    return slope + undul;
}

vec3 terrainNormal(vec2 xz) {
    float e = 0.25;
    float hL = terrainHeight(xz - vec2(e, 0.0));
    float hR = terrainHeight(xz + vec2(e, 0.0));
    float hD = terrainHeight(xz - vec2(0.0, e));
    float hU = terrainHeight(xz + vec2(0.0, e));
    return normalize(vec3(hL - hR, 2.0 * e, hD - hU));
}

vec3 srgbToLinear(vec3 c) {
    c = max(c, 0.0);
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

float luminance(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec3 tonemapAgX(vec3 c) {
    const mat3 inset = mat3(
        0.842479062253094, 0.0423282422610123, 0.0423756549057051,
        0.0784335999999992, 0.878468636469772, 0.0784336,
        0.0792237451477643, 0.0791661274605434, 0.879142973793104);
    const mat3 outset = mat3(
        1.19687900512017, -0.0528968517574562, -0.0529716355144438,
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

vec3 forestSky(vec3 rd, vec3 sunDir, bool includeDisk) {
    float y = clamp(rd.y, -0.25, 1.0);
    vec3 zenith  = vec3(0.08, 0.21, 0.54);
    vec3 midSky  = vec3(0.28, 0.46, 0.74);
    vec3 horizon = vec3(1.05, 0.68, 0.34);
    vec3 col = mix(horizon, midSky, smoothstep(-0.02, 0.22, y));
    col = mix(col, zenith, smoothstep(0.16, 0.72, y));
    float mu = max(dot(rd, sunDir), 0.0);
    col += vec3(1.30, 0.74, 0.28) * (0.34 * pow(mu, 4.0) + 1.15 * pow(mu, 28.0) + 3.2 * pow(mu, 200.0));
    if (includeDisk) {
        float ang = acos(clamp(dot(rd, sunDir), -1.0, 1.0));
        float disk = 1.0 - smoothstep(0.018, 0.026, ang);
        col += vec3(15.0, 10.0, 4.8) * disk;
    }
    return col;
}

vec3 applyAerialFog(vec3 col, vec3 rd, float dist, vec3 sunDir) {
    float fog = 1.0 - exp(-max(dist - 18.0, 0.0) * 0.0058);
    vec3 fogCol = forestSky(normalize(vec3(rd.x, max(rd.y, 0.02), rd.z)), sunDir, false);
    return mix(col, fogCol, clamp(fog, 0.0, 0.88));
}

// Root-anchored macro wind bend in canonical tree space (height y in [0, 1]).
// Shared identically by 3D mesh, upright cards, and parallax impostors.
vec2 treeMacroWindXZ(float yNorm, vec3 worldBase, float windStrength, float windPhase, float treeSeed) {
    if (windStrength <= 0.0 || yNorm <= 0.0) return vec2(0.0);
    float h = clamp(yNorm, 0.0, 1.25);
    float bendProfile = pow(h, 1.45);
    float gust = sin(windPhase * 0.92 + dot(worldBase.xz, vec2(0.11, 0.07)));
    float sway = sin(windPhase * 1.45 + treeSeed * TAU);
    float crossSway = cos(windPhase * 1.08 + treeSeed * 4.71);
    vec2 dir = vec2(0.86, 0.51);
    vec2 perp = vec2(-dir.y, dir.x);
    float amp = windStrength * 0.082 * bendProfile;
    return dir * amp * (0.55 + 0.45 * gust + 0.28 * sway) + perp * amp * 0.24 * crossSway;
}

vec3 rotateYVec(vec3 v, float yaw) {
    float c = cos(yaw), s = sin(yaw);
    return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

// Full-sphere octahedral mapping (+Y at center (0.5, 0.5), horizon on |ex|+|ey|=1 diamond)
vec2 octEncode(vec3 n) {
    float l1 = abs(n.x) + abs(n.y) + abs(n.z);
    n /= max(l1, 1e-6);
    if (n.y < 0.0) {
        vec2 signNotZero = vec2(n.x >= 0.0 ? 1.0 : -1.0, n.z >= 0.0 ? 1.0 : -1.0);
        n.xz = (1.0 - abs(n.zx)) * signNotZero;
    }
    return n.xz * 0.5 + 0.5;
}

vec3 octDecode(vec2 uv) {
    vec2 e = uv * 2.0 - 1.0;
    vec3 n = vec3(e.x, 1.0 - abs(e.x) - abs(e.y), e.y);
    if (n.y < 0.0) {
        vec2 signNotZero = vec2(n.x >= 0.0 ? 1.0 : -1.0, n.z >= 0.0 ? 1.0 : -1.0);
        n.xz = (1.0 - abs(n.zx)) * signNotZero;
    }
    return normalize(n);
}

void cellOrthoBasis(vec3 viewDir, out vec3 right, out vec3 up) {
    vec3 refUp = abs(viewDir.y) > 0.985 ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 1.0, 0.0);
    right = normalize(cross(refUp, viewDir));
    up = cross(viewDir, right);
}

// Unified surface shading for mesh trees, impostors, upright cards, and terrain
vec3 shadeForestSurface(vec3 worldPos, vec3 n, vec3 camPos, vec3 albedo, float ao, float matId, float thickness) {
    vec3 sunDir = forestSunDir();
    vec3 v = normalize(camPos - worldPos);
    vec3 sunCol = vec3(3.8, 2.35, 1.05);
    vec3 skyFill = vec3(0.20, 0.34, 0.58);
    vec3 groundBounce = vec3(0.06, 0.07, 0.04);

    float wrap = matId > 0.5 ? 0.30 : 0.08;
    float sunDiff = max((dot(n, sunDir) + wrap) / ((1.0 + wrap) * (1.0 + wrap)), 0.0);
    float shadowApprox = mix(0.14, 1.0, ao * ao);
    vec3 direct = albedo * sunCol * sunDiff * shadowApprox;

    // Translucent golden backlit foliage glow strongest on thin outer shoots
    float trans = 0.0;
    if (matId > 0.5) {
        vec3 h = normalize(sunDir + n * 0.32);
        trans = pow(clamp(dot(v, -h), 0.0, 1.0), 2.4) * (1.0 - thickness) * (0.28 + 0.72 * ao);
    }
    vec3 backGlow = albedo * vec3(1.85, 1.32, 0.36) * sunCol * trans * 0.92;

    // Hemisphere ambient + crisp golden silhouette rim sheen
    vec3 hemi = mix(groundBounce, skyFill, 0.5 + 0.5 * n.y);
    vec3 ambient = albedo * hemi * (0.24 + 0.76 * ao);
    float rim = pow(clamp(1.0 - max(dot(n, v), 0.0), 0.0, 1.0), 3.0);
    float backAlign = clamp(0.30 + 0.70 * dot(-v, sunDir), 0.0, 1.0);
    vec3 sheen = vec3(0.065) * sunCol * rim * backAlign * ao * (matId > 0.5 ? 0.65 : 0.22);

    vec3 lit = direct + backGlow + ambient + sheen;
    float dist = length(worldPos - camPos);
    vec3 rd = (worldPos - camPos) / max(dist, 1e-5);
    return applyAerialFog(lit, rd, dist, sunDir);
}

vec3 debugHeat(float t) {
    t = clamp(t, 0.0, 1.0);
    return clamp(vec3(1.5 * t, 1.6 * t * t * t - 0.1, 0.9 * sin(PI * t) + 0.2 * t * t), 0.0, 1.0);
}

vec3 repColor(float repId) {
    if (repId < 0.5) return vec3(0.03, 0.04, 0.06);          // Sky
    if (repId < 1.5) return vec3(0.14, 0.18, 0.15);          // Terrain
    if (repId < 2.5) return vec3(0.10, 0.62, 0.88);          // 3D Mesh (cyan-blue)
    if (repId < 3.5) return vec3(0.95, 0.48, 0.10);          // Parallax Impostor (amber-orange)
    return vec3(0.88, 0.18, 0.68);                           // Upright Card (magenta)
}
