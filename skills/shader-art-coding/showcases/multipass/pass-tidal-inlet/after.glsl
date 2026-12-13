// Tidal inlet / after — standalone approximation, analytic flow in place of feedback.
// Shared domain, canonical tidal-inlet bed geometry, erodibility, and boundary helpers.
// Domain: world XZ in metres, X in [-24, 24], Z in [-16, 16].

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;
float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec3 saturate(vec3 x) { return clamp(x, 0.0, 1.0); }

// ---- shader-skills library: hash ----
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
vec2 hash22(vec2 p) {
    ivec2 q = ivec2(floor(p));
    return uintToUnit(pcg3d(uvec3(q.x, q.y, 0x2545u))).xy;
}

// ---- shader-skills library: sdf3d ----
float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}
float sdRoundBox(vec3 p, vec3 b, float r) {
    vec3 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}
float sdTorus(vec3 p, vec2 t) {
    vec2 q = vec2(length(p.xz) - t.x, p.y);
    return length(q) - t.y;
}
float sdCylinder(vec3 p, float h, float r) {
    vec2 d = abs(vec2(length(p.xz), p.y)) - vec2(r, h);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

// ---- shader-skills library: sdf2d ----
float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// ---- shader-skills library: intersect ----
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
vec3 shadePBR(vec3 n, vec3 v, vec3 l, vec3 albedo, float roughness, float metallic) {
    vec3 f0 = mix(vec3(0.04), albedo, metallic);
    float NoL = clamp(dot(n, l), 0.0, 1.0);
    vec3 F = fresnelSchlick(max(dot(n, v), 0.0), f0);
    vec3 diffuse = albedo * (1.0 - metallic) * (1.0 - F) * NoL;
    return diffuse + specularGGX(n, v, l, roughness, f0);
}
vec3 envBRDFApprox(vec3 f0, float NoV, float roughness) {
    vec4 r = roughness * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
    float a = min(r.x * r.x, exp2(-9.28 * NoV)) * r.x + r.y;
    vec2 ab = vec2(-1.04, 1.04) * a + r.zw;
    return f0 * ab.x + ab.y;
}
vec3 hemisphereLight(vec3 n, vec3 skyColor, vec3 groundColor) {
    return mix(groundColor, skyColor, 0.5 + 0.5 * n.y);
}

// ---- shader-skills library: water ----
float waterDispersion(float k, float depth, float gravity) {
    k = max(k,0.0);
    float e = exp(-2.0*k*max(depth,0.0));
    return sqrt(max(gravity,0.0)*k*(1.0-e)/(1.0+e));
}
vec4 waterWaveD(vec2 xz, float time, vec2 direction, float wavelength, float amplitude, float depth, float footprint) {
    float dl = length(direction);
    vec2 dir = dl>0.000001 ? direction/dl : vec2(1.0,0.0);
    float lengthM = max(wavelength,0.0001);
    float k = TAU/lengthM;
    float keep = smoothstep(2.0,6.0,lengthM/max(footprint,0.000001));
    float phase = k*dot(dir,xz)-waterDispersion(k,depth,9.81)*time;
    float h = amplitude*keep*sin(phase);
    return vec4(h, amplitude*keep*k*cos(phase)*dir, -k*k*h);
}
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
vec3 beerTransmittance(vec3 extinction, float pathLength) {
    return exp(-max(extinction,vec3(0.0))*max(pathLength,0.0));
}
float causticLace(vec2 p, float time, float footprint) {
    vec2 q=p+0.22*vec2(sin(1.7*p.y+time),cos(1.3*p.x-0.7*time));
    float f=sin(2.9*q.x+q.y)+0.80*sin(2.6*q.y-1.2*q.x);
    float width=clamp(2.0*footprint,0.015,0.30);
    float line=1.0-smoothstep(0.055,0.055+width,abs(f));
    return mix(line,0.085,smoothstep(0.08,0.32,footprint));
}

// ---- shader-skills library: color ----
vec3 srgbToLinear(vec3 c) {
    c = max(c, 0.0);
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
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

// ---- shader-skills library: atmosphere ----
vec3 simpleSky(vec3 rd, vec3 sunDir) {
    float y = max(rd.y, 0.0);
    vec3 zenith = vec3(0.12, 0.28, 0.62);
    vec3 horizon = vec3(0.62, 0.74, 0.88);
    vec3 col = mix(horizon, zenith, pow(y, 0.5));
    col = mix(col, vec3(0.28, 0.26, 0.24), 1.0 - smoothstep(-0.08, 0.0, rd.y));
    float mu = max(dot(rd, sunDir), 0.0);
    col += vec3(1.0, 0.75, 0.45) * (0.25 * pow(mu, 8.0) + 0.6 * pow(mu, 64.0) + 2.0 * pow(mu, 512.0));
    return col;
}

// ---- shader ----
const float GATE_OPEN = 0.48;
const float TIDE_LEVEL = 0.52;
const float BOUNDARY_MODE = 2.0;
const float SEDIMENT_RATE = 0.35;
const float INIT_MODE = 0.0;
const float CAM_VIEW = 1.0;

const float INLET_GRAVITY = 9.81;
const float INLET_X_MIN = -24.0;
const float INLET_X_MAX = 24.0;
const float INLET_Z_MIN = -16.0;
const float INLET_Z_MAX = 16.0;

float inletHash(vec2 p) {
    uvec2 q = uvec2(ivec2(floor(p)) + 4096) * uvec2(1597334677u, 3812015801u);
    uint n = (q.x ^ q.y) * 1597334677u;
    n ^= n >> 16u;
    return float(n) * (1.0 / 4294967295.0);
}

float inletNoise(vec2 p) {
    vec2 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(inletHash(i), inletHash(i + vec2(1.0, 0.0)), f.x),
               mix(inletHash(i + vec2(0.0, 1.0)), inletHash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float inletFbm(vec2 p) {
    const mat2 R = mat2(0.8, 0.6, -0.6, 0.8);
    return 0.54 * inletNoise(p) + 0.27 * inletNoise(R * p * 2.03 + 17.0)
         + 0.13 * inletNoise(p * 4.19 - 8.0) + 0.06 * inletNoise(R * p * 8.37);
}

float inletCenterZ(float x) {
    float s = smoothstep(2.0, 10.0, abs(x));
    return s * (2.6 * sin(0.14 * x) + 1.15 * sin(0.27 * x + 0.7));
}

float inletBed(vec2 p) {
    float zc = inletCenterZ(p.x);
    float distC = abs(p.y - zc);
    float halfW = mix(3.2, 4.1 + 0.65 * sin(0.12 * p.x), smoothstep(1.8, 7.0, abs(p.x)));
    float bank = smoothstep(halfW * 0.55, halfW * 1.45, distC);
    float levee = smoothstep(8.2, 13.8, abs(p.y));
    float slope = mix(-0.68, 0.18, clamp((p.x + 24.0) / 48.0, 0.0, 1.0));
    float channelFloor = slope - 0.34 * (1.0 - bank);
    float marshFlat = 0.24 + 0.42 * bank + 0.78 * levee;
    float micro = (inletFbm(p * 0.22) - 0.5) * 0.18 * (0.35 + 0.65 * bank);
    float bed = mix(channelFloor, marshFlat, bank) + micro;
    float weirX = 1.0 - smoothstep(1.2, 2.3, abs(p.x));
    float opening = 1.0 - smoothstep(2.6, 3.5, abs(p.y));
    float sill = -0.36;
    float abutment = 1.65;
    float structure = mix(abutment, sill, opening);
    return mix(bed, structure, weirX);
}

float inletBankMask(vec2 p) {
    float zc = inletCenterZ(p.x);
    float distC = abs(p.y - zc);
    float halfW = mix(3.2, 4.1 + 0.65 * sin(0.12 * p.x), smoothstep(1.8, 7.0, abs(p.x)));
    return smoothstep(halfW * 0.55, halfW * 1.45, distC);
}

float gateLeafBottomY(float gateOpen) {
    return -0.36 + 2.1 * clamp(gateOpen, 0.0, 1.0);
}
#define DEBUG_MODE 0 // 1 Depth & surface, 2 Velocity & speed, 3 Bed elevation & delta, 4 Wetness & sediment, 5 Plan probe & gate

const vec3 SUN_DIR = normalize(vec3(-0.59, 0.315, -0.87));
const float DOMAIN_HY_MIN = -1.6;
const float DOMAIN_HY_MAX = 4.4;


// Analytic review surrogate. A gated head drop feeds an expanding tailwater jet.
float cycle(){return 6.28318530718*fract(iTime/3.0);}
vec4 inletState(vec2 p){
    float bed=inletBed(p);
    float x=max(p.x,0.0);
    float level=0.54-0.39*smoothstep(-0.7,0.65,p.x)
        +0.032*sin(cycle()-0.65*p.x)
        +0.043*sin(6.1*x-3.0*cycle()+0.23*p.y*p.y)*exp(-0.46*x)*smoothstep(0.0,0.6,x);
    float h=max(level-bed,0.0);
    return vec4(bed,h,0.012*h,smoothstep(-0.125,0.01,level-bed));
}
vec4 inletDiag(vec2 p){
    float x=max(p.x,0.0);
    float z=p.y-inletCenterZ(p.x);
    float jet=(1.8+0.25*cos(cycle()-x))*smoothstep(-1.0,0.32,p.x)*exp(-x*0.25);
    float u=(0.31+jet)*(1.0-smoothstep(1.9,3.05+0.22*x,abs(z)));
    return vec4(u,u*(0.09*z+0.075*sin(3.0*x-cycle())),0.0,0.0);
}
// Smooth 5-tap wetness read to remove 256x144 texel sawtooth along oblique shorelines.
float sampleSmoothWet(vec2 xz) {
    const float r = 0.20;
    float w = 0.40 * inletState(xz).a;
    w += 0.15 * inletState(xz + vec2(r, 0.0)).a;
    w += 0.15 * inletState(xz - vec2(r, 0.0)).a;
    w += 0.15 * inletState(xz + vec2(0.0, r)).a;
    w += 0.15 * inletState(xz - vec2(0.0, r)).a;
    return w;
}


// Distance to the two nearest nuclei. The difference carves out broken bedding.
vec2 revetment(vec2 p){
    vec2 cell=floor(p),f=fract(p);
    vec2 best=vec2(8.);
    float tone=0.;
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 k=vec2(i,j);
        vec2 d=k+0.17+0.66*hash22(cell+k)-f;
        float r=dot(d,d);
        if(r<best.x){ best=vec2(r,best.x);tone=inletHash(cell+k); }
        else best.y=min(best.y,r);
    }
    return vec2(sqrt(best.y)-sqrt(best.x),tone);
}

float terrainHeight(vec2 xz) {
    float b = inletState(xz).r;
    float micro = (inletFbm(xz * 1.9) - 0.5) * 0.025 * smoothstep(2.1, 3.0, abs(xz.x));
    float tussock = (inletFbm(xz * 3.8) - 0.5) * 0.028 * smoothstep(0.42, 0.88, inletBankMask(xz)) * smoothstep(2.1, 3.2, abs(xz.x));
    float riprapBump = (inletNoise(xz * 4.2) - 0.5) * 0.030 * (1.0 - smoothstep(1.2, 2.25, abs(xz.x))) * smoothstep(3.1, 3.8, abs(xz.y));
    if(abs(xz.x)<2.55 && abs(xz.y)>2.8){
        vec2 cell=revetment(xz*vec2(4.7,2.3)+vec2(0.18,0.42)*inletNoise(xz*3.2));
        riprapBump+=(0.017+0.061*cell.y)*smoothstep(0.,0.26,cell.x)
                   *(1.-smoothstep(2.05,2.55,abs(xz.x)))*smoothstep(2.8,3.3,abs(xz.y));
    }
    if(b>0.31 && abs(xz.x)>2.15){
        float patchiness=smoothstep(0.26,0.66,inletFbm(xz*1.9));
        float reeds=inletNoise(xz*vec2(10.2,19.6)+inletNoise(xz*5.));
        tussock+=smoothstep(0.31,0.67,b)*smoothstep(2.15,2.72,abs(xz.x))
               *(0.015+0.063*patchiness)*reeds;
    }
    return b + micro + tussock + riprapBump;
}

float sdStructure(vec3 p, out int matId) {
    matId = 0;
    float zSide = abs(p.z);

    // Stepped ashlar masonry cheek piers, coping stones, wing-walls, and submerged sill apron
    float mainPier = sdRoundBox(vec3(p.x, p.y - 0.35, zSide - 4.08), vec3(1.18, 1.78, 1.05), 0.04);
    float pierCap  = sdRoundBox(vec3(p.x, p.y - 2.13, zSide - 4.08), vec3(1.24, 0.07, 1.11), 0.02);
    float wingStep = sdRoundBox(vec3(p.x, p.y - 0.18, zSide - 5.65), vec3(1.16, 1.64, 0.62), 0.04);
    float wingCap  = sdRoundBox(vec3(p.x, p.y - 1.82, zSide - 5.65), vec3(1.22, 0.06, 0.67), 0.02);
    float wingTail = sdRoundBox(vec3(p.x, p.y - 0.10, zSide - 7.10), vec3(1.14, 1.56, 0.92), 0.04);
    float apron    = sdBox(p - vec3(0.0, -0.90, 0.0), vec3(1.24, 0.55, 3.12));
    float stone    = min(min(min(mainPier, pierCap), min(wingStep, wingCap)), min(wingTail, apron));

    // Liftable steel sluice gate leaf with horizontal stiffener ribs & vertical side stiles
    float gBot = gateLeafBottomY(GATE_OPEN);
    float gMidY = gBot + 0.95;
    float gTop = gBot + 1.85;
    float screwTop = max(gTop + 0.25, 3.68);
    float screwMid = 0.5 * (gTop + screwTop);
    float screwHalf = 0.5 * (screwTop - gTop);

    // Steel sluice gantry frame, top flanges, gearbox, rising lift screw & handwheel
    float post     = sdBox(vec3(p.x, p.y - 1.40, zSide - 3.06), vec3(0.14, 1.85, 0.13));
    float postFlg  = sdBox(vec3(abs(p.x) - 0.12, p.y - 1.40, zSide - 3.06), vec3(0.03, 1.85, 0.17));
    float beam     = sdBox(p - vec3(0.0, 3.22, 0.0), vec3(0.22, 0.15, 3.35));
    float beamFlg  = sdBox(p - vec3(0.0, 3.36, 0.0), vec3(0.27, 0.035, 3.38));
    float gearbox  = sdRoundBox(p - vec3(0.0, 3.44, 0.0), vec3(0.24, 0.16, 0.24), 0.03);
    float screw    = sdCylinder(p - vec3(0.0, screwMid, 0.0), screwHalf, 0.055);
    float wheel    = sdTorus(vec3(p.x, p.y - 3.66, p.z), vec2(0.28, 0.035));
    float frame    = min(min(min(post, postFlg), min(beam, beamFlg)), min(min(gearbox, screw), wheel));

    // Hoist wheel spokes, hub and flanged bearing.
    frame=min(frame,sdCylinder(p-vec3(0.,3.66,0.),0.055,0.078));
    frame=min(frame,sdBox(p-vec3(0.,3.66,0.),vec3(0.26,0.018,0.022)));
    frame=min(frame,sdBox(p-vec3(0.,3.66,0.),vec3(0.022,0.018,0.26)));
    float leaf = sdBox(p - vec3(0.0, gMidY, 0.0), vec3(0.075, 0.95, 3.01));
    float rib = sdBox(vec3(abs(p.x) - 0.095, mod(p.y - gBot + 0.2, 0.45) - 0.225, p.z), vec3(0.035, 0.035, 2.98));
    rib = max(rib, abs(p.y - gMidY) - 0.88);
    float stile = sdBox(vec3(abs(p.x) - 0.085, p.y - gMidY, zSide - 2.92), vec3(0.04, 0.95, 0.08));
    float gate = min(min(leaf, rib), stile);

    vec3 bolt=vec3(abs(p.x)-0.133,mod(p.y-gBot+0.2,0.45)-0.225,mod(p.z+0.23,0.46)-0.23);
    gate=min(gate,max(length(bolt)-0.026,max(abs(p.y-gMidY)-0.88,zSide-2.93)));
    float d = stone;
    matId = 1;
    if (frame < d) { d = frame; matId = 2; }
    if (gate < d)  { d = gate;  matId = 3; }
    return d;
}

vec3 structureNormal(vec3 p) {
    const float e = 0.014;
    int m;
    vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * sdStructure(p + k.xyy * e, m) +
        k.yyx * sdStructure(p + k.yyx * e, m) +
        k.yxy * sdStructure(p + k.yxy * e, m) +
        k.xxx * sdStructure(p + k.xxx * e, m)
    );
}

vec3 terrainNormal(vec2 xz) {
    const float e = 0.018;
    float hL = terrainHeight(xz - vec2(e, 0.0));
    float hR = terrainHeight(xz + vec2(e, 0.0));
    float hB = terrainHeight(xz - vec2(0.0, e));
    float hT = terrainHeight(xz + vec2(0.0, e));
    return normalize(vec3(hL - hR, 2.0 * e, hB - hT));
}


// Two short advection windows. Each restart occurs at zero weight.
float flowPhase(){ return fract(iTime/3.0); }
float frothField(vec2 p,vec2 vel){
    float a=flowPhase(), b=fract(a+0.5);
    vec2 d=vel*2.0;
    vec2 f=vec2(1.65,3.7);
    return mix(inletFbm((p-d*(a-0.5))*f),inletFbm((p-d*(b-0.5))*f+41.0),
               0.5+0.5*cos(6.2831853*a));
}
vec3 waterNormal(vec2 p,vec2 vel,float h,float footprint){
    vec2 dx=vec2(0.16,0.0);
    vec4 l=inletState(p-dx),r=inletState(p+dx);
    vec4 b=inletState(p-dx.yx),t=inletState(p+dx.yx);
    vec2 grad=vec2((r.r+r.g-l.r-l.g)*smoothstep(0.0,0.035,min(l.g,r.g)),
                   (t.r+t.g-b.r-b.g)*smoothstep(0.0,0.035,min(b.g,t.g)))/0.32;
    float phase=6.2831853*flowPhase();
    vec2 q=p+0.15*vec2(inletFbm(1.3*p),inletFbm(1.8*p+7.3));
    float speed=length(vel);
    vec2 axis=vel+vec2(0.35,0.0);
    axis/=max(length(axis),0.001);
    vec2 slope=vec2(0.0);
    for(int j=0;j<9;j++){
        float i=float(j), wl=1.38*pow(0.72,i);
        float theta=1.23*sin(7.2*i+0.35);
        vec2 dir=vec2(cos(theta),sin(theta));
        // Quantize finite-depth frequency to an integer number of cycles per loop.
        float omega=waterDispersion(6.2831853/wl,0.6,9.81);
        float time=phase*floor(0.5+omega*0.477465)/omega;
        slope+=waterWaveD(q,time,dir,wl,0.006*wl,0.6,footprint).yz;
    }
    grad+=smoothstep(0.002,0.105,h)*(slope*(0.67+0.52*min(speed,2.0))
           +axis*0.065*min(speed,2.0)*sin(13.0*q.x-5.0*phase+0.47*q.y*q.y+3.5*inletFbm(q*2.)));
    return normalize(vec3(-grad.x,1.0,-grad.y));
}

vec3 shadeBedMaterial(vec3 p, vec3 n, vec3 v, vec4 st, float sunVis) {
    vec2 xz = p.xz;
    float bank = inletBankMask(xz);
    float baseBed = inletBed(xz);
    float delta = st.r - baseBed;

    // Smooth wet mask with organic micro-porosity perturbation so bank edge reads naturally
    float wetRaw = sampleSmoothWet(xz);
    float wet = saturate(wetRaw + (inletFbm(xz * 3.4) - 0.5) * 0.14 * smoothstep(0.02, 0.20, wetRaw) * (1.0 - smoothstep(0.75, 0.98, wetRaw)));

    // Heterolithic laminated muddy creek strata & drainage rills
    float strataWarp = inletFbm(xz * 0.75);
    float strata = 0.5 + 0.5 * sin(p.y * 26.0 + 4.2 * strataWarp);
    float rills = smoothstep(0.32, 0.65, abs(inletFbm(xz * 1.65 + vec2(0.0, xz.x * 0.32)) - 0.5) * 2.0);
    float grain = inletFbm(xz * 1.4);

    vec3 darkClay  = srgbToLinear(vec3(0.17, 0.14, 0.11));
    vec3 siltLayer = srgbToLinear(vec3(0.35, 0.30, 0.22));
    vec3 sandCol   = srgbToLinear(vec3(0.60, 0.51, 0.35));
    vec3 mudCol = mix(darkClay, siltLayer, 0.45 * strata + 0.35 * rills);
    vec3 bedAlb = mix(mudCol, sandCol, smoothstep(0.40, 0.85, grain) * 0.48);

    // Multi-scale Spartina saltmarsh tussocks + golden dry wrack line
    float tussock = inletFbm(xz * 2.4);
    float blades = inletNoise(vec2(xz.x * 11.0, xz.y * 17.0));
    vec3 marshDeep = srgbToLinear(vec3(0.13, 0.22, 0.08));
    vec3 marshTip  = srgbToLinear(vec3(0.28, 0.36, 0.13));
    vec3 wrackCol  = srgbToLinear(vec3(0.46, 0.39, 0.21));
    vec3 marshCol = mix(marshDeep, marshTip, 0.55 * tussock + 0.45 * blades);
    float wrackBand = smoothstep(0.32, 0.52, bank) * (1.0 - smoothstep(0.55, 0.82, bank));
    marshCol = mix(marshCol, wrackCol, wrackBand * smoothstep(0.45, 0.75, tussock) * 0.65);

    float grassMask = smoothstep(0.42, 0.86, bank) * smoothstep(0.10, 0.38, st.r) * smoothstep(2.1, 3.2, abs(xz.x));
    bedAlb = mix(bedAlb, marshCol, grassMask);

    // Riprap / dressed stone revetment on the weir embankment (|x| < 2.2) instead of flat grey ramp
    float weirMask = 1.0 - smoothstep(1.2, 2.35, abs(xz.x));
    float riprapCell = inletNoise(xz * 4.2 + vec2(0.0, floor(xz.x * 2.8) * 0.35));
    float riprapFine = inletNoise(xz * 13.0);
    float mortar = smoothstep(0.08, 0.24, abs(fract(xz.x * 1.5) - 0.5)) * smoothstep(0.08, 0.24, abs(fract(xz.y * 1.2) - 0.5));
    vec3 stoneLight = srgbToLinear(vec3(0.46, 0.44, 0.40));
    vec3 stoneDark  = srgbToLinear(vec3(0.22, 0.21, 0.19));
    vec3 riprapCol = mix(stoneDark, stoneLight, 0.28 + 0.48 * riprapCell + 0.20 * riprapFine) * (0.74 + 0.26 * mortar);
    float shoulderTurf = smoothstep(7.5, 13.5, abs(xz.y)) * smoothstep(1.3, 2.2, abs(xz.x)) * 0.45;
    riprapCol = mix(riprapCol, marshCol, shoulderTurf);
    vec2 chips=revetment(xz*vec2(4.7,2.3)+vec2(0.18,0.42)*inletNoise(xz*3.2));
    float grit=inletNoise(xz*48.);
    riprapCol=mix(vec3(0.035,0.041,0.047),vec3(0.33,0.255,0.17),chips.y)
            *(0.23+0.77*smoothstep(0.,0.16,chips.x))*(0.4+grit)*(0.27+1.32*inletFbm(xz*14.));
    float straw=inletNoise(vec2(xz.x*16.,xz.y*39.)+2.8*tussock);
    bedAlb*=mix(0.42,1.7,grit);
    bedAlb=mix(bedAlb,mix(vec3(0.028,0.043,0.013),vec3(0.225,0.155,0.021),
           smoothstep(0.37,0.86,0.48*tussock+0.52*straw))*(0.36+0.82*grit),grassMask);
    bedAlb = mix(bedAlb, riprapCol, weirMask);

    // High-frequency micro-normal perturbation so close-up riprap, mud rills, and marsh turf read crisply
    vec2 microGrad = vec2(
        inletNoise(xz * 9.5 + vec2(0.04, 0.0)) - inletNoise(xz * 9.5 - vec2(0.04, 0.0)),
        inletNoise(xz * 9.5 + vec2(0.0, 0.04)) - inletNoise(xz * 9.5 - vec2(0.0, 0.04))
    );
    float microStrength = mix(0.22, 0.42, max(grassMask, weirMask)) * (1.0 - 0.6 * wet);
    n = normalize(n - vec3(microGrad.x, 0.0, microGrad.y) * microStrength);

    // Scour clay exposure vs prograding golden-buff foreset sandbar deposit
    bedAlb = mix(bedAlb, srgbToLinear(vec3(0.72, 0.60, 0.38)), smoothstep(0.012, 0.12, delta) * 0.78);
    bedAlb = mix(bedAlb, srgbToLinear(vec3(0.11, 0.10, 0.09)), smoothstep(0.012, 0.14, -delta) * 0.65);

    // Wetness darkens porous mud/sand & lowers roughness for realistic wet-bank sheen
    bedAlb *= mix(1.0, 0.40, wet);
    float rough = mix(0.88, 0.14, wet);
    rough = mix(rough, 0.94, grassMask * (1.0 - wet));

    float NoV = max(dot(n, v), 0.02);
    vec3 skyFill = hemisphereLight(n, vec3(0.30, 0.45, 0.65), vec3(0.10, 0.09, 0.07));
    vec3 sunCol = vec3(9.8,5.85,2.62);
    vec3 direct = shadePBR(n, v, SUN_DIR, bedAlb, max(rough,0.38), 0.0) * sunCol * sunVis;
    // Broad diffuse lobe on unresolved grass clumps.
    direct=mix(direct,bedAlb*sunCol*(0.085+0.08*max(dot(n,SUN_DIR),0.0))*(0.45+0.55*sunVis),0.79*grassMask);
    vec3 envSpec = envBRDFApprox(vec3(0.04), NoV, rough) * simpleSky(reflect(-v, n), SUN_DIR) * wet * 0.65;
    return bedAlb * skyFill + direct + envSpec;
}

vec3 shadeStructure(vec3 p, vec3 rd, int matId) {
    vec3 n = structureNormal(p);
    vec3 v = -rd;
    vec3 alb;
    float rough = 0.65;
    float metal = 0.0;
    if (matId == 1) {
        // Ashlar stone blocks, recessed mortar joints, waterline algae, and TIDE_LEVEL mark
        float row = floor(p.y * 2.2 + 0.5);
        float joints = smoothstep(0.02, 0.06, abs(fract(p.y * 2.2) - 0.5))
                     * smoothstep(0.02, 0.06, abs(fract((p.x + p.z) * 1.1 + 0.5 * row) - 0.5));
        float blockNoise = inletNoise(p.xz * 3.2 + p.y * 2.0);
        alb = srgbToLinear(vec3(0.46, 0.44, 0.40)) * (0.80 + 0.28 * blockNoise) * (0.68 + 0.32 * joints);
        if(n.y>0.75){
            float joint=abs(fract(p.z*1.14+0.23)-0.5);
            joints=smoothstep(0.003,0.026,joint);
            alb=vec3(0.14,0.122,0.099)*(0.43+inletFbm(p.xz*13.));
        }
        float algae = (1.0 - smoothstep(0.15, 0.78, p.y)) * (0.45 + 0.55 * inletNoise(p.xz * 4.5 + p.y * 3.0));
        alb = mix(alb, srgbToLinear(vec3(0.15, 0.22, 0.12)), algae * 0.52);
        float tideMark = 1.0 - smoothstep(0.0, 0.035, abs(p.y - TIDE_LEVEL));
        if (p.x < -0.2 && abs(p.z) < 3.4) {
            alb = mix(alb, srgbToLinear(vec3(0.16, 0.46, 0.50)), tideMark * 0.55);
        }
        vec2 stoneUV=n.y>0.75?p.xz:vec2(p.x+p.z,p.y);
        alb*=mix(0.4,1.42,inletFbm(stoneUV*14.0))*(0.55+0.82*inletHash(vec2(floor(stoneUV.x*1.1+0.5*row+0.5),row)))*(0.35+0.65*joints);
        rough = mix(0.84, 0.38, algae * 0.5);
    } else if (matId == 2) {
        // Painted structural steel gantry & bronze lift screw
        float isScrew = step(length(p.xz), 0.09) * step(p.y, 3.55);
        alb = mix(srgbToLinear(vec3(0.24, 0.29, 0.33)), srgbToLinear(vec3(0.58, 0.45, 0.24)), isScrew);
        rough = mix(0.36, 0.28, isScrew);
        metal = mix(0.75, 0.90, isScrew);
    } else {
        // Sluice gate leaf: brushed gunmetal steel with subtle lower-edge water patina
        float patina = 1.0 - smoothstep(0.0, 0.55, p.y - gateLeafBottomY(GATE_OPEN));
        alb = mix(srgbToLinear(vec3(0.28, 0.34, 0.38)), srgbToLinear(vec3(0.34, 0.24, 0.16)), patina * 0.45);
        rough = mix(0.34, 0.52, patina * 0.5);
        metal = 0.82;
    }

    float occlusion=1.0;
    if(matId>1){
        vec2 uv=vec2(p.z+p.x,p.y);
        float y=p.y-gateLeafBottomY(GATE_OPEN);
        float seam=mod(y+0.2,0.45)-0.225;
        float rib=step(0.095,abs(p.x));
        float grain=inletNoise(uv*62.);
        float streak=inletFbm(uv*vec2(23.,1.8));
        float age=0.38*streak+0.44*inletFbm(uv*5.)+0.14*grain;
        float lower=1.-smoothstep(0.04,0.37,y+0.17*(streak-0.5));
        float rust=smoothstep(0.57,0.66,age+0.18*lower+0.038*rib);
        vec3 enamel=mix(vec3(0.009,0.055,0.065),vec3(0.038,0.235,0.247),smoothstep(0.21,0.81,age));
        if(matId==2){
            enamel=vec3(0.77,0.265,0.026)*(0.55+0.65*streak);
            if(length(p.xz)<0.11)enamel=vec3(0.52,0.33,0.14)*(0.7+0.3*sin(140.*p.y));
        }else{
            occlusion=mix(0.28+0.72*smoothstep(0.01,0.12,abs(seam)),1.,rib);
            occlusion*=0.48+0.52*smoothstep(0.,0.29,2.97-abs(p.z));
            enamel*=1.0-0.6*lower;
        }
        alb=mix(enamel,vec3(0.21,0.049,0.009)*(0.16+grain),rust)*(0.72+0.57*grain);
        rough=mix(0.31,0.85,rust);
        metal=mix(0.49,0.03,rust);
    }
    float NoV = max(dot(n, v), 0.02);
    vec3 f0 = mix(vec3(0.04), alb, metal);
    vec3 skyFill = hemisphereLight(n, vec3(0.31, 0.44, 0.58), vec3(0.10, 0.10, 0.09));
    vec3 envSpec = envBRDFApprox(f0, NoV, rough) * simpleSky(reflect(rd, n), SUN_DIR);
    vec3 col = alb * (1.0 - metal * 0.65) * skyFill
             + shadePBR(n, v, SUN_DIR, alb, rough, metal) * vec3(9.8,5.85,2.62)
             + envSpec * (0.45 + 0.55 * metal);
    int tmp;
    float ao=clamp(sdStructure(p+n*0.22,tmp)/0.22,0.18,1.0);
    float damp=1.-smoothstep(0.22,0.74,p.y+0.15*inletFbm(p.xz*6.));
    return col*ao*occlusion*(1.-0.68*damp);
}

vec3 riverReflection(vec3 p,vec3 r){
    float mu=max(0.,dot(r,SUN_DIR));
    vec3 sky=mix(vec3(1.69,1.34,0.93),vec3(0.092,0.29,0.48),smoothstep(0.06,0.65,r.y))
           +vec3(1.82,0.91,0.38)*pow(mu,62.);
    float t=0.055;
    for(int i=0;i<25;i++){
        vec3 a=p+r*t;
        if(a.y>3.9 || abs(a.x)>1.4 && a.x*r.x>0.0)break;
        int id;
        float d=sdStructure(a,id);
        if(d<0.015)return shadeStructure(a,r,id)*0.78;
        t+=max(0.015,d);
    }
    return mix(vec3(0.052,0.087,0.037),sky,smoothstep(0.045,0.17,r.y));
}

float marchShadow(vec3 ro, vec3 rd) {
    float t = 0.10;
    float vis = 1.0;
    for (int i = 0; i < 20; i++) {
        vec3 p = ro + rd * t;
        if (abs(p.x) > 24.0 || abs(p.z) > 16.0 || p.y > 4.2) break;
        int m;
        float d = sdStructure(p, m);
        float hb = terrainHeight(p.xz);
        float h = min(d, p.y - hb);
        if (h < 0.01) return 0.16;
        vis = min(vis, 7.0 * h / t);
        t += clamp(h, 0.08, 0.65);
    }
    return clamp(vis, 0.16, 1.0);
}

vec3 debugColor(vec2 xz, vec4 st, vec4 dg) {
#if DEBUG_MODE == 1
    float h = st.g;
    float contour = 1.0 - smoothstep(0.01, 0.04, abs(fract((st.r + h) * 4.0) - 0.5));
    vec3 ramp = mix(vec3(0.06, 0.08, 0.12), vec3(0.05, 0.45, 0.72), smoothstep(0.0, 0.5, h));
    ramp = mix(ramp, vec3(0.25, 0.92, 0.85), smoothstep(0.5, 1.6, h));
    return mix(ramp, vec3(1.0), contour * step(0.005, h) * 0.35);
#elif DEBUG_MODE == 2
    vec2 v = dg.rg;
    float spd = length(v);
    vec3 dirCol = vec3(0.5 + 0.5 * clamp(v.x / 2.5, -1.0, 1.0),
                       0.5 + 0.5 * clamp(v.y / 2.5, -1.0, 1.0),
                       clamp(spd / 3.0, 0.0, 1.0));
    return mix(vec3(0.05, 0.06, 0.08), dirCol, smoothstep(0.005, 0.02, st.g));
#elif DEBUG_MODE == 3
    float b = st.r;
    float delta = b - inletBed(xz);
    float contour = 1.0 - smoothstep(0.01, 0.04, abs(fract(b * 2.5) - 0.5));
    vec3 base = mix(vec3(0.12, 0.16, 0.24), vec3(0.65, 0.58, 0.42), saturate((b + 1.2) / 2.8));
    base = mix(base, vec3(0.95, 0.22, 0.12), smoothstep(0.01, 0.15, -delta));
    base = mix(base, vec3(0.15, 0.85, 0.95), smoothstep(0.01, 0.15, delta));
    return mix(base, vec3(0.05), contour * 0.35);
#elif DEBUG_MODE == 4
    float conc = (st.g > 0.005) ? saturate(st.b / max(st.g, 0.02) * 8.0) : 0.0;
    return vec3(conc * 1.1, 0.25 * st.a + 0.45 * conc, st.a);
#else
    return vec3(0.0);
#endif
}

vec3 renderPlanDiagnostic(vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec2 xz = mix(vec2(INLET_X_MIN, INLET_Z_MIN), vec2(INLET_X_MAX, INLET_Z_MAX), uv);
    vec4 st = inletState(xz);
    vec4 dg = inletDiag(xz);
    float zc = inletCenterZ(xz.x);
    vec3 col = mix(vec3(0.12, 0.14, 0.12), vec3(0.05, 0.38, 0.62), smoothstep(0.002, 0.8, st.g));
    col += vec3(0.85, 0.55, 0.15) * saturate(st.b * 25.0);
    float centerLine = 1.0 - smoothstep(0.12, 0.26, abs(xz.y - zc));
    col = mix(col, vec3(0.9, 0.9, 0.2), centerLine * 0.55);
    float gateLine = 1.0 - smoothstep(0.18, 0.35, abs(xz.x));
    vec3 gateCol = mix(vec3(0.95, 0.2, 0.2), vec3(0.2, 0.95, 0.4), GATE_OPEN);
    col = mix(col, gateCol, gateLine * step(abs(xz.y), 3.5));
    for (int i = 0; i < 3; i++) {
        float px = (i == 0) ? 3.0 : ((i == 1) ? 10.0 : 18.0);
        float d = length(xz - vec2(px, inletCenterZ(px)));
        col = mix(col, vec3(1.0, 0.95, 0.95), 1.0 - smoothstep(0.45, 0.70, d));
    }
    if (uv.y > 0.95) {
        float slot = uv.x * 5.0;
        float val = (slot < 1.0) ? GATE_OPEN
                  : (slot < 2.0) ? saturate((TIDE_LEVEL + 0.1) / 1.2)
                  : (slot < 3.0) ? BOUNDARY_MODE / 2.0
                  : (slot < 4.0) ? saturate(SEDIMENT_RATE / 2.0)
                  : INIT_MODE / 3.0;
        col = mix(vec3(0.08), vec3(0.3, 0.85, 0.7), step(fract(slot), val));
    }
    float spd = length(dg.rg);
    col += vec3(0.05, 0.12, 0.16) * saturate(spd * 0.25);
    return col;
}


vec3 exteriorEstuary(vec3 ro,vec3 rd,vec3 horizonCol){
    float u=rd.z-0.74*rd.x;
    float y=rd.y, m=max(0.,dot(rd,SUN_DIR));
    vec3 c=mix(vec3(2.4,1.56,0.91),vec3(0.21,0.42,0.64),smoothstep(0.,0.29,y));
    float cloud=inletFbm(vec2(u*4.,y*32.)+inletFbm(rd.xz*6.));
    c*=0.65+0.65*cloud;
    c+=vec3(4.2,1.9,0.65)*pow(m,42.);
    for(int i=0;i<4;i++){
        float k=float(i);
        float x=u*(4.0+2.*k)+19.5*k;
        float ridge=0.021-0.037*k+0.175*inletFbm(vec2(x,9.2*k))
                      +0.018*inletFbm(vec2(x*16.,8.2));
        float trees=inletNoise(vec2(x*29.,k));
        ridge+=0.011*trees*step(1.5,k);
        vec3 hill=mix(vec3(0.027,0.061,0.079),vec3(0.74,0.66,0.54),exp(-0.75*k));
        hill+=vec3(1.8,0.83,0.26)*pow(m,18.)*(1.0-k*0.26);
        hill*=1.+1.4*max(0.,ridge-y);
        c=mix(c,hill,1.-smoothstep(ridge-0.002,ridge+0.002,y));
    }
    // Extend the flats past the simulation box. Tree line fades into salt haze.
    float haze=smoothstep(-0.165,-0.046,y);
    vec2 flatXZ=ro.xz+rd.xz*(ro.y-0.71)/max(0.006,-y);
    float pasture=mix(0.45,inletFbm(flatXZ*0.124),smoothstep(0.045,0.18,-y));
    vec3 field=mix(vec3(0.035,0.056,0.025),vec3(0.30,0.20,0.074),pasture);
    float reed=inletFbm(vec2(u*92.,y*31.));
    vec3 wood=mix(vec3(0.016,0.041,0.035),vec3(0.22,0.18,0.075),reed*reed);
    wood+=vec3(0.56,0.28,0.08)*pow(m,18.);
    c=mix(c,wood,(1.-smoothstep(-0.058,0.031,y-0.11*(reed-0.5)))*0.88);
    return mix(field,c,haze);
}

void inletSample(out vec4 fragColor, in vec2 fragCoord) {
#if DEBUG_MODE == 5
    fragColor = vec4(linearToSrgb(tonemapAgX(renderPlanDiagnostic(fragCoord))), 1.0);
    return;
#endif
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = (CAM_VIEW >= 0.5) ? vec3(8.25, 3.25, 4.45) : vec3(-14.5, 5.8, 11.8);
    vec3 ta = (CAM_VIEW >= 0.5) ? vec3(0.9, 0.91, -0.3) : vec3(4.5, 0.25, -0.5);
    float focal = (CAM_VIEW >= 0.5) ? 2.20 : 1.85;
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec3 rd = cameraRay(cam, uv, focal);

    vec3 horizonCol = simpleSky(normalize(vec3(rd.x, max(rd.y, 0.02), rd.z)), SUN_DIR);
    vec3 col = exteriorEstuary(ro, rd, horizonCol);

    vec3 boxCenter = vec3(0.0, 0.5 * (DOMAIN_HY_MIN + DOMAIN_HY_MAX), 0.0);
    vec3 boxHalf = vec3(24.0, 0.5 * (DOMAIN_HY_MAX - DOMAIN_HY_MIN), 16.0);
    vec2 tb = iBox(ro - boxCenter, rd, boxHalf);
    if (tb.y > 0.0) {
        float tStart = max(tb.x, 0.001);
        float tEnd = tb.y;
        float t = tStart;
        int hitKind = 0; // 0=none, 1=terrain, 2=water, 3=structure, 4=cutaway wall
        int hitMat = 0;

        vec3 pEntry = ro + rd * tStart;
        vec4 stEntry = inletState(pEntry.xz);
        if (tb.x > 0.0 && pEntry.y < stEntry.r) {
            hitKind = 4;
        } else {
            for (int i = 0; i < 164; i++) {
                if (t > tEnd) break;
                vec3 p = ro + rd * t;
                vec4 st = inletState(p.xz);
                float hb = terrainHeight(p.xz);
                float dTerr = p.y - hb;
                float dWat = (st.g > 0.004) ? (p.y - (st.r + st.g)) : 1e5;
                int sm;
                float dStr = sdStructure(p, sm);

                float dMin = min(min(dTerr * 0.65, dWat * 0.72), dStr);
                // Finer steps on the slopes next to the gate.
                if(abs(p.x)<2.6 && abs(p.z)>2.7 && dTerr<0.35) dMin=min(dMin,0.29*dTerr);
                if (dMin < 0.004 + 0.0012*max(t-13.,0.)) {
                    if (dStr <= dTerr * 0.65 && dStr <= dWat * 0.72) {
                        hitKind = 3; hitMat = sm;
                    } else if (dWat < dTerr) {
                        hitKind = 2;
                    } else {
                        hitKind = 1;
                    }
                    break;
                }
                t += clamp(dMin, 0.005, 0.90);
            }
            if (hitKind == 1 || hitKind == 2) {
                float tLo = max(tStart, t - 0.35), tHi = min(tEnd,t + min(0.055,0.006/max(-rd.y,0.01)));
                for (int j = 0; j < 5; j++) {
                    float tMid = 0.5 * (tLo + tHi);
                    vec3 pm = ro + rd * tMid;
                    vec4 stm = inletState(pm.xz);
                    float surf = (hitKind == 2 && stm.g > 0.004) ? (stm.r + stm.g) : terrainHeight(pm.xz);
                    if (pm.y > surf) tLo = tMid; else tHi = tMid;
                }
                t = 0.5 * (tLo + tHi);
            }
        }

        vec3 p = ro + rd * t;
        vec4 st = inletState(p.xz);
        vec4 dg = inletDiag(p.xz);

        if (hitKind == 4) {
            float strata = 0.85 + 0.15 * inletNoise(p.xz * 2.0 + p.y * 4.0);
            vec3 earth = srgbToLinear(vec3(0.11, 0.10, 0.09)) * strata;
            col = earth * (0.45 + 0.55 * max(dot(normalize(vec3(-sign(p.x) * step(23.9, abs(p.x)), 0.1, -sign(p.z) * step(15.9, abs(p.z)))), SUN_DIR), 0.0));
        } else if (hitKind == 1) {
#if DEBUG_MODE >= 1 && DEBUG_MODE <= 4
            col = debugColor(p.xz, st, dg);
#else
            vec3 n = terrainNormal(p.xz);
            float vis = marchShadow(p + n * 0.04, SUN_DIR);
            col = shadeBedMaterial(p, n, -rd, st, vis);
#endif
        } else if (hitKind == 3) {
#if DEBUG_MODE >= 1 && DEBUG_MODE <= 4
            col = shadeStructure(p, rd, hitMat) * 0.65;
#else
            col = shadeStructure(p, rd, hitMat);
#endif
        } else if (hitKind == 2) {
#if DEBUG_MODE >= 1 && DEBUG_MODE <= 4
            col = debugColor(p.xz, st, dg);
#else
            float footprint=t/(iResolution.y*focal*0.5);
            vec3 nw=waterNormal(p.xz,dg.rg,st.g,footprint);
            float F=fresnelDielectric(clamp(dot(-rd,nw),0.02,1.0),1.0,1.333);
            float light=marchShadow(p+vec3(0,0.05,0),SUN_DIR);
            float shade=smoothstep(0.015,0.24,st.g);
            light*=0.16+0.84*shade;
            vec3 reflDir=reflect(rd,nw);
            vec3 reflCol=riverReflection(p,reflDir)*(0.19+0.81*shade);
            if(reflDir.y<0.0)reflCol=vec3(0.018,0.058,0.052);
            vec3 refrDir = refract(rd, nw, 1.0 / 1.333);
            float pathLen = st.g / max(-refrDir.y, 0.22);
            // Refine the exit from the water column against the sloping bed.
            for(int j=0;j<3;j++){
                float bedY=inletState(p.xz+refrDir.xz*pathLen).r;
                pathLen=mix(pathLen,clamp((p.y-bedY)/max(-refrDir.y,0.22),0.,st.g*3.2),0.6);
            }
            vec3 bedPos = p + refrDir * pathLen;
            vec4 bedSt = inletState(bedPos.xz);
            vec3 bedN = terrainNormal(bedPos.xz);
            vec3 bedCol = shadeBedMaterial(bedPos, bedN, -refrDir, bedSt, 0.85);
            float caust = causticLace(bedPos.xz * 1.45, sin(flowPhase()*6.2831853), 0.05);
            bedCol *= 1.0 + 0.65 * caust * exp(-0.75 * pathLen);

            float sedConc = (st.g > 0.005) ? saturate(st.b / max(st.g, 0.02) * (1.5 + 1.0 * SEDIMENT_RATE)) : 0.0;
            vec3 ext = mix(vec3(1.45, 0.42, 0.32), vec3(1.85, 1.95, 2.95), sedConc);
            vec3 trans = beerTransmittance(ext, pathLen);
            vec3 inScatter = mix(vec3(0.012, 0.215, 0.195), vec3(0.46, 0.31, 0.14), sedConc) * (1.0 - trans);
            vec3 refrCol = (bedCol * trans + inScatter)*(0.32+0.68*light);

            // Bore, sluice jet, & hydraulic jump aerated foam
            float spd = length(dg.rg);
            float shoreAlpha = smoothstep(0.003, 0.032, st.g);
            float slopeFoam = smoothstep(0.18, 0.50, length(nw.xz));
            float velFoam = smoothstep(0.95, 2.4, spd) * smoothstep(0.015, 0.12, st.g);
            float jetFoam = (1.0 - smoothstep(0.6, 4.2, abs(p.x))) * smoothstep(0.6, 1.8, spd);
            float noise=frothField(p.xz,dg.rg);
            float flecks=frothField(p.xz*4.7,dg.rg*4.7);
            float fine=inletNoise(p.xz*53.+nw.xz*8.);
            noise=0.68*noise+0.32*flecks+0.25*(fine-0.5);
            float curl=1.-smoothstep(0.015,0.095,abs(flecks-0.56));
            float density=0.48*velFoam+0.5*jetFoam+0.44*slopeFoam;
            float foam=smoothstep(0.73,0.98,noise+(0.46+0.21*curl)*density+0.35*velFoam*noise)*shoreAlpha;
            foam*=smoothstep(0.01,0.14,density);
            foam=max(foam,0.36*smoothstep(0.52,0.74,noise)*(1.-smoothstep(0.02,0.14,st.g))*shoreAlpha);
            vec3 watCol=mix(refrCol,reflCol,F);
            watCol+=light*specularGGX(nw,-rd,SUN_DIR,0.19,vec3(0.02))*vec3(5.,3.,1.2);
            watCol=mix(watCol,(vec3(0.24,0.38,0.48)+vec3(1.8,1.36,0.8)*light)*max(0.13,noise*1.7-0.25),foam);
            col = mix(bedCol, watCol, shoreAlpha);
#endif
        }

        if (hitKind != 0) {
            float fog = 1.0 - exp(-0.00011 * t * t);
#if DEBUG_MODE == 0
            float edge=max(smoothstep(18.,24.,abs(p.x)),smoothstep(12.,16.,abs(p.z)));
            col=mix(col,exteriorEstuary(ro,rd,horizonCol),edge);
#endif
            col = mix(col, horizonCol, fog * 0.62);
        }
    }

    // Keep discrete mode uniforms active across DEBUG_MODE 0 without visual shift.
    col += vec3(1e-6 * (BOUNDARY_MODE + INIT_MODE + SEDIMENT_RATE + CAM_VIEW));

#if DEBUG_MODE == 0
    col*=1.24/(1.+0.095*dot(uv,uv));
    col=pow(max(col,vec3(0.0)),vec3(1.09));
#else
    col*=1.05;
#endif
    col = tonemapAgX(col);

    fragColor = vec4(col, 1.0);
}

// Two rotated subpixel samples resolve the flanges and the riprap silhouette.
void mainImage(out vec4 fragColor,in vec2 fragCoord){
#if DEBUG_MODE != 0
    inletSample(fragColor,fragCoord);
#if DEBUG_MODE != 5
    fragColor.rgb=linearToSrgb(fragColor.rgb);
#endif
#else
    vec4 a,b;
    vec2 offset=vec2(0.19,0.265);
    inletSample(a,fragCoord-offset);
    inletSample(b,fragCoord+offset);
    fragColor=vec4(linearToSrgb(0.5*(a.rgb+b.rgb)),1.0);
#endif
}
