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
    return normalize(vec3(-0.344, 0.208, 0.94));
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

float softEdge(float d,float width) { return 1.0-smoothstep(-width,width,d); }
float hash21u(vec2 p) {
    uvec2 q = uvec2(ivec2(floor(p)));
    uint h = q.x * 1664525u + q.y * 1013904223u + 374761393u;
    h = ((h >> 16u) ^ h) * 2246822519u;
    return float((h >> 8u) & 0x00ffffffu) / 16777216.0;
}

float valueNoise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21u(i);
    float b = hash21u(i + vec2(1.0, 0.0));
    float c = hash21u(i + vec2(0.0, 1.0));
    float d = hash21u(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float ridgeNoise(vec2 p){
    float f=0.,a=.52;
    for(int i=0;i<5;i++){ f+=a*valueNoise2(p);p=mat2(1.72,1.17,-1.17,1.72)*p+17.;a*=.5; }
    return f;
}
vec3 forestSky(vec3 ray, vec3 sunF, bool includeDisk) {
    float y=ray.y,m=max(dot(ray,sunF),0.);
    float d=length(ray-sunF);
    if(!includeDisk) return vec3(.176,.247,.32)+vec3(.94,.46,.17)*pow(m,14.);
    vec2 q=ray.xy*vec2(-4.,14.);
    float n=ridgeNoise(q+ridgeNoise(.67*q)*1.7);
    float w=smoothstep(.46,.74,n);
    vec3 c=mix(vec3(1.7,.78,.26),vec3(.016,.087,.185),smoothstep(.10,.49,y));
    c=mix(c,mix(vec3(1.65,.76,.29),vec3(.18,.19,.22),w),w*.83);
    c+=vec3(1.,.48,.11)*(.062/(d*d+.007)+38.*softEdge(d-.014,.001));
    float ridge=.21+.134*ridgeNoise(vec2(-ray.x*7.,37.))-.10*exp(-10.*d*d);
    ridge+=.022*(ridgeNoise(vec2(-73.*ray.x,15.))-.5);
    vec2 face=vec2(-ray.x*42.,y*14.);
    face.x+=ridgeNoise(face*.19)*4.;
    float ribs=ridgeNoise(face);
    float snow=smoothstep(.28,.33,y+.15*(ribs-.52)+.036*valueNoise2(face*5.));
    vec3 rock=mix(vec3(.031,.061,.105),vec3(.53,.36,.23),smoothstep(.39,.76,ribs)*.6);
    rock=mix(rock,vec3(1.13,.82,.59)*(.36+ribs),snow);
    vec3 mist=vec3(.176,.247,.32);
    rock=mix(rock,mist,.16+.73*exp(-14.*max(y-.15,0.)));
    c=mix(c,rock+vec3(.94,.46,.17)*pow(m,14.),softEdge(y-ridge,.0014));
    return c;
}
vec3 applyAerialFog(vec3 c,vec3 ray,float z,vec3 sunF) {
    float m=max(dot(ray,sunF),0.);
    float r=length(ray-sunF);
    vec2 a=(ray.xy-sunF.xy)/max(.02,r);
    float beams=.3+1.32*ridgeNoise(a*vec2(8.,4.)+vec2(1.2,0.));
    float low=exp(-16.*abs(ray.y-.086));
    vec3 fog=vec3(.074,.145,.22)*(.57+low)+vec3(1.,.42,.098)*beams*(.043/(r*r+.023)+low*.32*pow(m,8.));
    float ext=.009*max(z-9.,0.)+.012*max(z-24.,0.);
    return mix(c,fog,1.-exp(-ext));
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
    float dist=length(worldPos-camPos);
    vec3 sunCol=vec3(4.1,2.18,.72);
    float nl=dot(n,sunDir);
    float exposed=smoothstep(.24,1.,ao);
    float facing=max(0.,dot(-v,sunDir));
    float needle=step(.5,matId);
    vec3 hemi=mix(vec3(.072,.051,.033),vec3(.21,.37,.54),.5+.5*n.y);
    vec3 diffuse=albedo*hemi*(.18+.82*ao*ao);
    vec3 direct=albedo*sunCol*(.07+.93*exposed*exposed)*max(0.,nl+.12*needle);
    // Thin shoots transmit amber light primarily near the forward lobe.
    float thin=needle*(1.-thickness)*exposed*exposed;
    float lobe=.09+.54*pow(facing,8.)+.46*pow(facing,64.);
    vec3 through=albedo*sunCol*vec3(1.6,.89,.34)*thin*lobe*(.52-.48*nl);
    vec3 wax=sunCol*.035*thin*pow(1.-clamp(dot(n,v),0.,1.),4.)*facing;
    return applyAerialFog(diffuse+direct+through+wax,-v,dist,sunDir);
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
