// Standalone review adaptation of duct-smoke. Analytic dye proxy, no simulation.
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
#define DEBUG_MODE 0 // 0 3D duct smoke | 2 2D density slice | 3 2D velocity field | 5 pressure & divergence

const float CAM_ANGLE = 0.46;
const float CAM_PITCH = 0.36;
const float CAM_ZOOM = 1.0;
const float LIGHT_ANGLE = 2.35;
const float LIGHT_ELEV = 0.78;
const float SOLVER_MODE = 1.0;
const float GRID_SIZE = 128.0;

// Arc length and signed offset from centerline (positive toward outer wall).
vec2 ductChart(vec2 p) {
    vec2 q=p-DUCT_BEND_CENTER;
    if(q.x<0.0) return vec2(q.x+0.70,-q.y-0.70);
    if(q.y>0.0) return vec2(1.7995574+q.y,q.x-0.70);
    return vec2(0.70+0.70*atan(q.x+1e-7,-q.y),length(q)-0.70);
}
// Review approximation only. Compress streamlines into the open half at
// the vane, expand in its lee and roll up a recirculating pocket.
vec3 sampleDyeSmooth(vec2 uv){
    if(any(lessThan(uv,vec2(0.0)))||any(greaterThan(uv,vec2(1.0)))) return vec3(0.0);
    vec2 p=uvToDuct(uv);
    vec2 st=ductChart(p);
    float x=st.x-1.249779;
    float a=6.28318530718*iTime/3.0;
    float choke=exp(-abs(x)*(x<0.0?7.0:3.8));
    float jet=smoothstep(0.0,0.23,x)*(1.0-smoothstep(0.45,1.2,x));
    float w=0.6-0.32*choke-0.17*jet;
    float y=(st.y+0.30-0.08*jet)/w;
    float u=st.x-0.11*sign(x)*(1.0-choke);
    float ph=6.2831853*u/2.94-a;
    float wake=smoothstep(0.0,0.32,x);
    vec2 ed=vec2(x-0.29,st.y-0.125);
    float spin=exp(-30.0*dot(ed,ed));
    y+=wake*(0.105*sin(4.0*ph+5.0*y)+0.09*sin(7.0*ph-y));
    y+=spin*0.34*sin(4.0*a+18.0*length(ed));
    float s=2.0*y-1.0;
    float core=1.0-smoothstep(0.72,1.0,abs(s));
    float rho=core*(0.68+0.32*cos(3.0*ph-8.5*s));
    return vec3(rho+0.13*spin,core*(0.5+0.5*sin(4.0*s-2.0*ph)),spin*12.0*sin(3.0*ph));
}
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

// Black glass optical bench. The card field is evaluated at every
// interface including the internal surfaces of the rounded shell.
float bell(float x){return exp(-x*x);}
vec3 cards(vec3 r,vec3 p,vec3 L){
    vec3 d=normalize(r+p*0.24);
    float strip=bell((d.y-0.74)*24.0)+0.4*bell((d.y-0.85)*52.0);
    float vertical=bell((d.x+0.78)*32.0)+bell((d.x-0.84)*44.0);
    float side=bell((d.x+0.31)*16.0)*smoothstep(-0.44,0.2,d.y);
    return vec3(0.032,0.062,0.087)+vec3(0.5,0.83,1.0)*(strip*19.0+vertical*9.0)
          +vec3(1.0,0.64,0.29)*(15.0*pow(max(dot(r,L),0.0),28.0)+side*4.0)
          +vec3(0.10,0.16,0.23)*smoothstep(-0.15,0.26,d.y);
}
vec3 sweep(vec3 ro,vec3 rd,vec3 L){
    vec3 sky=vec3(0.009,0.021,0.039)*(0.17+0.83*bell(rd.y*7.0));
    float t=iPlane(ro,rd,vec3(0,1,0),1.035);
    if(t<=0.0||t>18.0)return sky;
    vec3 p=ro+t*rd;
    float grit=valueNoise(p.xz*180.0);
    float scuff=valueNoise(p.xz*vec2(12.0,240.0));
    vec2 g=abs(fract(p.xz*2.0+0.5)-0.5);
    float pix=clamp(2.6*t/iResolution.y,0.003,0.1);
    float line=1.0-smoothstep(0.0,pix,min(g.x,g.y));
    float ao=smoothstep(-0.012,0.125,ductStand3D(p));
    float shade=1.0;
    for(int i=1;i<21;i++){
        vec3 q=p+L*float(i)*0.065;
        shade*=0.76+0.24*smoothstep(-0.06,0.09,ductInterior3D(q));
    }
    vec3 c=vec3(0.014,0.027,0.042)*(0.38+0.44*grit+0.36*scuff+0.44*line);
    // Rough first-bounce image of the lit smoke. Sample near the
    // center plane along the reflected ray with increasing blur.
    vec3 r=rd*vec3(1,-1,1);
    if(r.z< -0.01 && p.z>0.0){
        vec3 q=p-r*(p.z/r.z);
        float scatter=0.0;
        for(int i=-2;i<=2;i++){
            vec2 v=q.xy+vec2(0.04*float(i),0.086*(grit-0.5)+0.05*(scuff-0.5));
            scatter+=sampleDyeSmooth(ductToUv(v)).r*(1.0-smoothstep(-0.1,0.04,ductFluidSDF(v)));
        }
        c+=vec3(0.012,0.024,0.034)*scatter*exp(-2.2*p.z);
    }
    c+=vec3(0.17,0.085,0.033)*bell((p.x+1.3)*1.2)*bell((p.z+1.1)*1.7)*(0.55+0.9*scuff);
    c*=0.08+0.92*ao;
    c*=0.18+0.82*shade;
    return mix(c,sky,smoothstep(3.8,12.0,length(p.xz)));
}
// Keep the simulation as the support of the medium. Unresolved folds
// use circular phase coordinates so the transported detail loops exactly.
float mist(vec3 p,bool coarse){
    float wall=max(ductInterior3D(p),-ductBaffleSDF(p.xy));
    if(wall>=0.0)return 0.0;
    vec3 dye=sampleDyeSmooth(ductToUv(p.xy));
    if(dye.r<0.001)return 0.0;
    vec2 st=ductChart(p.xy);
    float x=st.x-1.24978;
    float y=(st.y+0.3)/(1.0-BAFFLE_LEN/0.6*exp(-6.0*abs(x)))-0.3;
    float u=st.x-0.072*sign(x)*(1.0-exp(-6.0*abs(x)));
    float a=6.2831853*(u/2.94-iTime/3.0);
    vec2 ring=vec2(cos(a),sin(a));
    float eddy=smoothstep(-0.3,0.4,x);
    vec3 q=vec3(2.6*ring,8.0*y)+vec3(p.z*4.0,p.z*6.0,0.65*dye.y);
    float n=valueNoise(q);
    float z=p.z+(n-0.5)*0.18;
    float f=y+(n-0.5)*(0.18+0.26*eddy)+0.06*sin(12.0*z+2.0*a+3.0*dye.g);
    float base=dye.r*smoothstep(0.0,0.03,-wall)*bell(z*5.3);
    if(coarse)return 8.0*base;
    vec3 v=vec3(f*13.0,z*11.0,0.0)+vec3(ring.y,0.0,ring.x)*4.0;
    float fine=valueNoise(v)+0.46*valueNoise(v.yzx*2.1)+0.22*valueNoise(v.zxy*4.37)-0.84;
    float fold=f+0.123*fine;
    float sheets=bell(45.0*fold)+0.7*bell(55.0*(fold+0.125))+0.5*bell(80.0*(fold-0.115));
    return base*(0.055+13.0*sheets+1.75*smoothstep(0.02,0.39,fine));
}
float transmission(vec3 p,vec3 L){
    float tau=0.0;
    for(int i=0;i<6;i++){
        vec3 q=p+L*(0.045+0.09*float(i));
        tau+=0.09*mist(q,true)+2.0*(1.0-smoothstep(0.0,0.032,ductBaffle3D(q)));
    }
    return exp(-tau);
}
void scatterRay(vec3 p,vec3 rd,float len,vec3 L,float jitter,inout vec3 c,inout vec3 tr){
    float ds=max(0.009,len/92.0);
    float phase=12.56637*phaseDualHG(dot(rd,L),0.48,-0.24,0.65);
    for(int i=0;i<92;i++){
        float t=(float(i)+jitter)*ds;
        if(t>=len)break;
        vec3 q=p+rd*t;
        float rho=mist(q,false);
        if(rho>0.003){
            float lit=transmission(q,L);
            vec3 source=vec3(0.033,0.098,0.21)+mix(vec3(0.46,1.5,2.8),vec3(4.7,2.0,0.42),smoothstep(-0.39,0.51,q.y))*phase*lit;
            volumeStep(c,tr,vec3(rho),rho*source,ds);
        }
    }
}
vec3 metal(vec3 p,vec3 rd,float id,vec3 L){
    vec3 n=calcOpaqueNormal(p);
    float u=id<1.5?p.x+p.y:(p.x<0.0?p.x:p.y);
    float grain=valueNoise(vec2(u*490.0,(p.z+p.y)*23.0));
    vec3 base=id<1.5?vec3(0.64,0.215,0.047):vec3(0.38,0.46,0.55);
    if(id>3.0)base=vec3(0.054,0.062,0.072);
    if(id<1.5){
        // Vane-local machining. All recesses are shading detail only.
        float radius=dot(p.xy-DUCT_BEND_CENTER,vec2(0.70710678,-0.70710678));
        vec2 local=vec2(radius-0.946,abs(p.z)-0.205);
        float ring=length(local);
        float grainV=valueNoise(vec2(radius*450.0,p.z*26.0));
        base*=mix(0.24,1.0,smoothstep(0.0,0.16,0.996-radius));
        base*=0.51+0.86*grainV;
        base*=1.0-0.73*bell((radius-0.898)*230.0);
        if(BAFFLE_LEN>0.11 && ring<0.042){
            vec3 radial=vec3(local.x*0.7071,-local.x*0.7071,local.y*sign(p.z));
            n=normalize(n+radial*(22.0-46.0*smoothstep(0.029,0.039,ring)));
            base=vec3(0.48,0.54,0.58)*(1.0-0.96*bell((ring-0.035)*310.0));
            if(max(abs(local.x),dot(abs(local),vec2(0.5,0.866)))<0.014)base*=0.018;
        }
    }
    // Lathe cuts and an inset copper index on the collars.
    if(id>1.5 && id<2.5){
        float axis=abs(u)-0.82;
        float groove=bell((abs(axis)-0.013)*410.0);
        base=mix(base,vec3(0.84,0.29,0.055),bell(axis*182.0));
        base*=1.0-0.88*groove;
        n=normalize(n+vec3(0.0,0.04,0.02)*(grain-0.5));
    }
    vec3 r=reflect(rd,n);
    vec3 env=cards(r,p,L);
    return base*(0.72+0.56*grain)*(0.045+env*0.55+0.38*max(dot(n,L),0.0))
           +specularGGX(n,-rd,L,0.32,base);
}
vec3 traceDuct(vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 target=mix(vec3(-0.02,-0.04,0.0),vec3(0.32,-0.22,0.0),clamp(CAM_ZOOM-1.0,0.0,1.0));
    vec3 ro=target+2.65/CAM_ZOOM*vec3(cos(CAM_PITCH)*sin(CAM_ANGLE),sin(CAM_PITCH),cos(CAM_PITCH)*cos(CAM_ANGLE));
    vec3 rd=cameraRay(cameraMatrix(ro,target,0.0),uv,1.85);
    vec3 L=normalize(vec3(cos(LIGHT_ELEV)*cos(LIGHT_ANGLE),sin(LIGHT_ELEV),cos(LIGHT_ELEV)*sin(LIGHT_ANGLE)));
    vec2 box=iBox(ro-vec3(0,-0.06,0),rd,vec3(0.94,0.99,0.42));
    if(box.y<0.0)return sweep(ro,rd,L);
    vec3 p=ro+rd*max(0.0,box.x);
    vec3 c=vec3(0),tr=vec3(1);
    bool glass=ductGlass3D(p)<0.0;
    float jitter=interleavedGradientNoise(floor(fragCoord*2.0),0);
    // Trace consecutive glass boundaries. Only follow reflected paths on
    // total internal reflection, approximate other reflections with cards.
    for(int j=0;j<9;j++){
        float t=0.0,id=-1.0;
        vec3 q=p;
        for(int i=0;i<76;i++){
            q=p+t*rd;
            if(any(greaterThan(abs(q-vec3(0,-0.06,0)),vec3(0.95,1.0,0.43))))break;
            vec2 h=mapOpaque(q);
            float g=ductGlass3D(q)*(glass?-1.0:1.0);
            if(h.x<0.00045){id=h.y;break;}
            if(g<0.00045){id=0.0;break;}
            t+=min(g,h.x)*0.94;
        }
        if(glass)tr*=exp(-vec3(2.4,0.54,0.33)*t);
        else scatterRay(p,rd,t,L,jitter,c,tr);
        if(id<0.0)return c+tr*sweep(j==0?ro:p,rd,L);
        if(id>0.5)return c+tr*metal(q,rd,id,L);
        vec3 n=calcGlassNormal(q);
        if(dot(n,rd)>0.0)n=-n;
        vec3 r=reflect(rd,n);
        vec3 b=refract(rd,n,glass?1.49:1.0/1.49);
        if(dot(b,b)<0.1){
            rd=r;
        }else{
            float F=fresnelSchlick(max(0.0,-dot(rd,n)),vec3(0.039)).x;
            c+=tr*F*cards(r,q,L);
            tr*=1.0-F;
            rd=b;
            glass=!glass;
            n=-n;
        }
        p=q+0.0012*n;
    }
    return c+tr*cards(rd,p,L)*0.25;
}

vec3 render3D(vec2 fragCoord){
    vec2 d=vec2(0.375,0.125);
    vec3 sum=vec3(0.0);
    for(int k=0;k<4;k++){
        sum+=traceDuct(fragCoord+d);
        d=vec2(-d.y,d.x);
    }
    return sum*0.25;
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = render3D(fragCoord);
    fragColor=vec4(linearToSrgb(tonemapAgX(col * 1.151)) + ditherTPDF(fragCoord, 0),1.0);
}
