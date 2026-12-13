// Single-pass approximation: first bounce evaluated on demand without a history texture.
// A warm ceiling panel lights a repaired porcelain sphere in a blue and terracotta room.
// @render time=1.42
// @variant DEBUG_MODE=6
#define DEBUG_MODE 0 // 6 indirect radiance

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

// ---- shader-skills library: intersect ----
// Ray vs sphere centered at c with radius r. Returns vec2(tNear, tFar), or vec2(-1) on a miss. Uses the precision-friendly form that measures from the closest point on the ray.
vec2 iSphere(vec3 ro, vec3 rd, vec3 c, float r) {
    vec3 oc = ro - c;
    float b = dot(oc, rd);
    vec3 qc = oc - b * rd;
    float h = r * r - dot(qc, qc);
    if (h < 0.0) return vec2(-1.0);
    h = sqrt(h);
    return vec2(-b - h, -b + h);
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
// Approximate diffuse form factor from a small, oriented patch to a surface point. Both normals point out of their surfaces. Area is in squared world units. The finite area softens near-field error.
float diffusePatchWeight(vec3 point, vec3 normal, vec3 center, vec3 patchNormal, float area) {
    vec3 delta = center - point;
    float distance2 = dot(delta, delta);
    vec3 direction = delta * inversesqrt(max(distance2, 1e-10));
    float coupling = max(dot(normal, direction), 0.0) * max(dot(patchNormal, -direction), 0.0);
    return coupling * max(area, 0.0) / max(PI * distance2 + max(area, 0.0), 1e-10);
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

// ---- shader-skills library: post ----
// Triangular-PDF dither of +-1 LSB for 8-bit output. Add AFTER linearToSrgb, right before writing fragColor.
vec3 ditherTPDF(vec2 fragCoord, int frame) {
    vec2 r = hash22(vec2(floor(fragCoord) + 7919.0 * float(frame % 1024)));
    return vec3((r.x + r.y - 1.0) / 255.0);
}

// ---- shader ----
const float BOUNCE=1.0;
#define PANEL_X (0.66*sin(iTime*2.09439510239-1.1))
const vec3 ORB=vec3(-0.23,-0.39,-0.29);
const float RADIUS=0.60;

vec3 wallPigment(float side){
    return side<0.0 ? vec3(0.82,0.135,0.044) : vec3(0.035,0.40,0.62);
}
// Five inward-facing room surfaces, 4x4 diffuse patches per surface.
// The sphere participates in visibility and receives bounced light.
void roomPatch(ivec2 index,out vec3 p,out vec3 n,out vec3 albedo,out float area){
    int face=index.x/4;
    vec2 uv=(vec2(index.x%4,index.y)+0.5)/4.0;
    vec3 v=vec3(mix(-1.4,1.4,uv.x),mix(-1.0,1.3,uv.y),mix(-1.6,1.5,uv.x));
    if(face<2){
        float side=face==0?-1.0:1.0;
        p=vec3(1.4*side,v.y,v.z);n=vec3(-side,0,0);
        albedo=0.78*wallPigment(side);area=2.3*3.1/16.0;
    }else if(face<4){
        float side=face==2?-1.0:1.0;
        p=vec3(v.x,side<0.0?-1.0:1.3,mix(-1.6,1.5,uv.y));n=vec3(0,-side,0);
        albedo=side<0.0?vec3(0.22,0.225,0.23):vec3(0.72);area=2.8*3.1/16.0;
    }else{
        p=vec3(v.x,v.y,-1.6);n=vec3(0,0,1);
        albedo=0.78*vec3(0.73,0.70,0.64);area=2.8*2.3/16.0;
    }
}
// Project the finite patch onto the sphere silhouette. Fade the occluded
// fraction over its angular footprint instead of toggling entire texels.
float visibleFraction(vec3 p,vec3 q,float width){
    vec3 v=q-p;
    float u=clamp(dot(ORB-p,v)/max(dot(v,v),1e-8),0.0,1.0);
    float penumbra=0.001+u*width;
    return smoothstep(-penumbra,penumbra,length(p+u*v-ORB)-RADIUS);
}
vec3 softPanel(vec3 p,vec3 n){
    vec3 sum=vec3(0);
    for(int j=0;j<10;j++) for(int i=0;i<5;i++){
        vec3 q=vec3(PANEL_X-0.20+0.1*float(i),1.29,-0.95+0.1*float(j));
        sum+=vec3(11,8.8,6.7)*diffusePatchWeight(p,n,q,vec3(0,-1,0),0.01)
            *visibleFraction(p+n*0.001,q,0.093);
    }
    return sum;
}

// Eight area elements per patch light estimate for the review path.
vec3 patchLight(vec3 p,vec3 n){
    vec3 sum=vec3(0);
    for(int j=0;j<4;j++) for(int i=0;i<2;i++){
        vec3 q=vec3(PANEL_X-0.125+0.25*float(i),1.29,-0.875+0.25*float(j));
        sum+=vec3(11,8.8,6.7)*diffusePatchWeight(p,n,q,vec3(0,-1,0),0.0625)
            *visibleFraction(p+n*0.002,q,0.20);
    }
    return sum;
}
vec3 gatherRoom(vec3 p,vec3 n){
    vec3 sum=vec3(0);
    float total=0.0;
    for(int y=0;y<4;y++) for(int x=0;x<20;x++){
        ivec2 id=ivec2(x,y);
        vec3 center,normal,albedo;float area;
        roomPatch(id,center,normal,albedo,area);
        float w=diffusePatchWeight(p,n,center,normal,area);
        if(w>0.0){
            w*=visibleFraction(p+n*0.002,center,0.58*sqrt(area));
            sum+=w*(albedo*patchLight(center,normal));
            total+=w;
        }
    }
    return sum/max(1.0,total);
}

// One reflected ray into the open box. Blur the lamp footprint on the
// ceiling and use one area element for the reflected diffuse wall light.
vec3 reflectedRoom(vec3 p,vec3 r,float rough){
    vec3 bound=mix(vec3(-1.4,-1,-1.6),vec3(1.4,1.3,1.5),step(vec3(0),r));
    vec3 dist=abs(bound-p)/max(abs(r),vec3(1e-6));
    float t=min(dist.x,min(dist.y,dist.z));
    vec3 q=p+t*r;
    vec3 n=vec3(0,0,1),paint=vec3(0.73,0.70,0.64);
    if(t==dist.x){n=vec3(-sign(r.x),0,0);paint=wallPigment(sign(r.x));}
    else if(t==dist.y){n=vec3(0,-sign(r.y),0);paint=vec3(0.72);}
    else if(r.z>0.0) return vec3(0.016,0.024,0.036);
    vec3 lamp=vec3(PANEL_X,1.29,-0.50);
    vec3 light=vec3(11,8.8,6.7);
    float direct=diffusePatchWeight(q,n,lamp,vec3(0,-1,0),0.5)*visibleFraction(q+0.002*n,lamp,0.42);
    float glow=0.0;
    if(n.y<0.0){
        vec2 edges=abs(q.xz-lamp.xz)-vec2(0.25,0.5);
        float blur=rough*t;
        glow=1.0-smoothstep(-blur,blur,max(edges.x,edges.y));
    }
    return paint*(0.065+light*direct)+light*glow;
}

// Two nearest jittered sites approximate a chipped seam through the ceramic.
// Three-dimensional cells stay continuous at the poles and around the back.
float fracture(vec3 p,out vec3 bevel){
    vec3 cell=floor(p);
    vec3 a=vec3(0),b=vec3(0);
    vec2 best=vec2(100);
    for(int z=-1;z<=1;z++) for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
        vec3 id=cell+vec3(x,y,z);
        vec3 d=id+0.13+0.74*hash33(id)-p;
        float f=dot(d,d);
        if(f<best.x){b=a;a=d;best=vec2(f,best.x);}
        else if(f<best.y){b=d;best.y=f;}
    }
    float size=max(0.001,length(a-b));
    bevel=(a-b)/size;
    return 0.5*(best.y-best.x)/size;
}

// Low frequency reflected sphere in honed stone. Integrate a small cone
// about the mirror ray. Contact stays sharp as the ray length tends to zero.
vec3 floorSheen(vec3 p,vec3 r){
    vec3 result=vec3(0);
    for(int i=0;i<12;i++){
        float angle=float(i)*2.399963;
        vec3 v=normalize(r+0.018*sqrt(float(i))*vec3(cos(angle),0,sin(angle)));
        vec2 roots=iSphere(p,v,ORB,RADIUS);
        if(roots.x>0.0){
            vec3 q=p+roots.x*v;
            vec3 normal=normalize(q-ORB);
            float w=diffusePatchWeight(q,normal,vec3(PANEL_X,1.29,-0.5),vec3(0,-1,0),0.5);
            result+=(vec3(0.13,0.119,0.106)+vec3(9,7.8,6.3)*w)*smoothstep(-1.04,-0.85,q.y);
        }else result+=reflectedRoom(p,v,0.15);
    }
    return result/12.0;
}
vec3 shadeRoom(vec2 uv){
    float phase=iTime*2.09439510239;
    vec3 ro=vec3(-0.23+0.37*sin(phase),0.36+0.11*cos(phase),2.72);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(-0.09,-0.325,-0.29),0.0),uv,3.44);
    // The camera looks into a five-sided room. Find the nearest forward plane.
    float t=(-1.6-ro.z)/rd.z;
    vec3 n=vec3(0,0,1),base=vec3(0.73,0.70,0.64);
    if(abs(rd.x)>1e-6){
        float side=sign(rd.x), wall=(side*1.4-ro.x)/rd.x;
        if(wall<t){ t=wall; n=vec3(-side,0,0); base=wallPigment(side); }
    }
    if(abs(rd.y)>1e-6){
        float plane=rd.y<0.0 ? -1.0 : 1.3;
        float wall=(plane-ro.y)/rd.y;
        if(wall<t){ t=wall; n=vec3(0,-sign(rd.y),0); base=vec3(0.72); }
    }
    vec2 sphere=iSphere(ro,rd,ORB,RADIUS);
    bool orb=sphere.x>0.0 && sphere.x<t;
    if(orb){
        t=sphere.x;n=normalize(ro+t*rd-ORB);base=vec3(0.84,0.81,0.73);
    }
    vec3 p=ro+t*rd;
    vec3 direct=softPanel(p,n);
    vec3 indirect=gatherRoom(p,n);
    float grain=gradientNoise(p*48.0);
    float grit=valueNoise(132.0*p)-0.5;
    float wash=gradientNoise(4.0*p)+0.46*gradientNoise(13.0*p)+0.21*grain;
    float gap=orb?p.y+1.0:length(p-ORB)-RADIUS;
    float contact=1.0-0.90*exp(-max(gap,0.0)*8.0);
    vec3 fill=contact*(BOUNCE*indirect*1.55+vec3(0.009,0.012,0.018));
    vec3 col;
    if(orb){
        vec3 bevel;
        vec3 site=(p-ORB)*1.85+vec3(3.65,5.28,0.12);
        site+=vec3(0.09*wash+0.012*grit,0.075*gradientNoise(p*11.0)+0.018*grain,0.03*grain);
        float edge=fracture(site,bevel);
        float metal=1.0-smoothstep(0.002,0.011,edge+0.004*wash);
        float groove=1.0-smoothstep(0.005,0.014,edge);
        vec3 bump=vec3(grain,grit,gradientNoise(p*42.0));
        vec3 normal=normalize(n+0.017*bump+metal*(0.28*bevel+0.50*bump));
        vec3 r=reflect(rd,normal);
        vec3 env=vec3(0);
        for(int k=0;k<7;k++){
            float angle=float(k)*2.399963;
            vec3 tangent=normalize(cross(r,abs(r.y)<0.95?vec3(0,1,0):vec3(1,0,0)));
            vec3 off=cos(angle)*tangent+sin(angle)*cross(tangent,r);
            env+=reflectedRoom(p,normalize(r+0.019*sqrt(float(k))*off),0.045+0.04*metal);
        }
        env/=7.0;
        float fres=pow(clamp(1.0+dot(rd,normal),0.0,1.0),5.0);
        vec3 unusedAxis;
        float craze=fracture(7.3*site+0.25*wash,unusedAxis);
        float patina=(1.0-smoothstep(0.0,0.062,craze))*smoothstep(-0.35,0.32,wash);
        vec3 ivory=(1.0-0.28*patina)*base*(0.94+0.25*wash+0.046*grit);
        vec3 glaze=ivory*(direct+fill)*(1.0-0.54*groove)+mix(0.092,0.94,fres)*env*contact;
        vec3 gilt=vec3(1.0,0.56,0.13)*(0.37*direct+fill+2.25*mix(env,vec3(dot(env,vec3(0.3,0.5,0.2))),0.46)+0.041);
        col=mix(glaze,gilt,metal);
    }else if(n.y>0.99){
        float strata=gradientNoise(p*vec3(4,1,13)+1.8*wash+0.08*grain);
        float vein=1.0-smoothstep(0.0,0.048,abs(strata+0.18));
        vec3 stone=vec3(0.24,0.245,0.25)*(0.89+0.34*wash+0.34*strata+0.20*grit+0.22*vein);
        vec3 r=reflect(rd,normalize(n+vec3(grain,0,grit)*0.027));
        float fres=0.11+0.74*pow(1.0+rd.y,5.0);
        col=stone*(direct+fill)+fres*floorSheen(p,r)*contact;
    }else{
        float pores=smoothstep(0.22,0.53,grit+grain*0.28);
        float corner=min(p.y+1.0,n.z>0.5?1.4-abs(p.x):p.z+1.6);
        float occlusion=1.0-0.54*exp(-max(corner,0.0)*30.0);
        base*=0.78+0.28*wash+0.14*grain+0.1*grit-0.25*pores;
        col=base*(direct+fill)*occlusion;
        if(n.y < -0.99 && abs(p.x-PANEL_X)<0.25 && abs(p.z+0.5)<0.5) col=vec3(11,8.8,6.7);
    }
#if DEBUG_MODE == 6
    col=4.0*indirect;
#endif
    return tonemapAgXPunchy(col*2.45);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 pitch=vec2(1.0/iResolution.y);
    vec3 color=shadeRoom(uv+pitch*vec2(-0.58,-0.27));
    color+=shadeRoom(uv+pitch*vec2(0.53,-0.48));
    color+=shadeRoom(uv+pitch*vec2(0.05,0.75));
    fragColor=vec4(linearToSrgb(color/3.0)+ditherTPDF(fragCoord,0),1);
}
