// @render time=0.85
#define REFINE 1
// Shared exact 2D slice geometry for the 2D Jump Flooding Algorithm (JFA) slice experiment.
// Evaluates exact 2D Euclidean cross-sections of the closed torus (2D annulus slice at z = SLICE_Z) and
// the hollow thin-walled seed capsule (2D U-shaped meridian shell), so 2D JFA nearest-seed propagation
// error is measured directly against true 2D Euclidean distance with zero off-plane 3D bias.

#define SLICE_Z (0.06+0.059*cos(2.094395102*iTime+.37))           // Z cross-section offset in world units (-0.12..0.12)

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: hash ----
// PCG-style 1D integer hash.
uint pcgHash(uint v) {
    uint state = v * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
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

// ---- shader-skills library: sdf2d ----
// Signed world-space distance from a converged 2D JFA texel (xy = nearest seed pixel center, z > 0.5 valid, w = sign where < 0 is inside). Returns 1e6 when no valid seed has reached this pixel.
float jfaDistance2D(vec2 pixelCenter, vec4 jfaSample, float pixelWorldSize) {
    if (jfaSample.z <= 0.5) return 1e6;
    float s = (jfaSample.w < 0.0) ? -1.0 : 1.0;
    return s * length(pixelCenter - jfaSample.xy) * max(pixelWorldSize, 0.0);
}

// ---- shader-skills library: color ----
// Exact sRGB encode (OETF): linear -> display [0,1]. Apply exactly once, after tonemapping. pow(c, 1/2.2) is visibly wrong near black (0.001 encodes to 0.013 here vs 0.043 with 2.2).
vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

// ---- shader-skills library: tonemap ----
// Stephen Hill's ACES fit (RRT + ODT, sRGB primaries). Contrasty and saturated; blues drift purple when very bright. Darker than AgX at the same exposure: multiply the input by about 1.6 to compensate.
vec3 tonemapACES(vec3 c) {
    c = max(c, 0.0) * mat3(0.59719, 0.35458, 0.04823,
                           0.07600, 0.90834, 0.01566,
                           0.02840, 0.13383, 0.83777);
    c = (c * (c + 0.0245786) - 0.000090537) / (c * (0.983729 * c + 0.4329510) + 0.238081);
    c = c * mat3(1.60475, -0.53108, -0.07367,
                 -0.10208, 1.10813, -0.00605,
                 -0.00327, -0.07276, 1.07602);
    return clamp(c, 0.0, 1.0);
}

// ---- shader ----
const float WALL_THICKNESS = 0.068;  // hollow capsule wall thickness in world units
const float CUTAWAY = 0.0;           // 0 symmetric U-shell | >0 clips upper right lip to test corners

// Square isotropic 2D domain so pixel spacing dx == dy == SLICE_SPAN / 256.
const vec2  SLICE_ORIGIN = vec2(-1.35, -0.75);
const float SLICE_SPAN = 2.70;

const vec2  TORUS_CENTER_2D = vec2(-0.62, 0.56);
const vec2  TORUS_RAD_2D = vec2(0.40, 0.145);
const vec2  CAPSULE_CENTER_2D = vec2(0.58, 0.62);
const float CAPSULE_HALF_H = 0.22;
const float CAPSULE_MID_R = 0.36;
const float CAPSULE_CUT_Y = 0.18;

// Exact 2D Euclidean SDF of the hollow seed-capsule cross-section in the slice plane z = zPos.
float sdHollowCapsuleSlice2D(vec2 p, float zPos, float halfH, float midR, float cutY, float wallThick) {
    float az = abs(zPos);
    float rEff = sqrt(max(midR * midR - az * az, 0.0004));
    vec2 q = vec2(abs(p.x), p.y);
    float dRim = length(q - vec2(rEff, cutY));
    float dSide = abs(q.x - rEff);
    float dBot = abs(length(vec2(q.x, q.y + halfH)) - rEff);
    float dCenter = (q.y >= cutY) ? dRim : ((q.y >= -halfH) ? dSide : dBot);
    return dCenter - 0.5 * wallThick;
}

// Exact 2D Euclidean SDF of the torus (in the XY plane) + hollow seed capsule cross-section at z = zPos.
float exactSlice2D(vec2 xy, float zPos) {
    float tubeR = sqrt(max(TORUS_RAD_2D.y * TORUS_RAD_2D.y - zPos * zPos, 0.0004));
    float dt = abs(length(xy - TORUS_CENTER_2D) - TORUS_RAD_2D.x) - tubeR;

    vec2 pc = xy - CAPSULE_CENTER_2D;
    float dc = sdHollowCapsuleSlice2D(pc, zPos, CAPSULE_HALF_H, CAPSULE_MID_R, CAPSULE_CUT_Y, WALL_THICKNESS);
    if (CUTAWAY > 0.01) {
        float cutX = mix(0.42, 0.05, clamp(CUTAWAY, 0.0, 1.0));
        float cutBox = max(pc.x - cutX, pc.y - 0.05);
        dc = max(dc, cutBox);
    }
    return min(dt, dc);
}

vec2 slicePixelToWorld(vec2 pixelCenter, vec2 texSize) {
    return SLICE_ORIGIN + (pixelCenter / max(texSize, vec2(1.0))) * SLICE_SPAN;
}
// Review approximation: search the virtual raster around a closest point,
// not a replay of the 10 feedback draws. No texture inputs.
const float gridStep=2.70/256.0;
float field(vec2 p){return exactSlice2D(p,SLICE_Z);}
vec2 slope(vec2 p){
    vec2 e=vec2(.0002,0.);
    vec2 g=vec2(field(p+e.xy)-field(p-e.xy),field(p+e.yx)-field(p-e.yx));
    return g/max(length(g),1e-8);
}
float estimate(vec2 p){
    vec2 pixel=(p-SLICE_ORIGIN)/gridStep;
    float d=field(p);
    vec2 base=floor(pixel-d*slope(p)/gridStep)+.5;
    vec2 best=base;
    float cost=1e9;
    for(int x=-2;x<=2;x++)for(int y=-2;y<=2;y++){
        vec2 id=base+vec2(x,y);
        vec2 q=SLICE_ORIGIN+gridStep*id;
        float f=field(q);
#if REFINE
        if(abs(f)>gridStep)continue;
        id-=f*slope(q)/gridStep;
#else
        vec2 e=vec2(gridStep,0.);
        bool s=f<0.;
        if((field(q+e.xy)<0.)==s && (field(q-e.xy)<0.)==s &&
           (field(q+e.yx)<0.)==s && (field(q-e.yx)<0.)==s)continue;
#endif
        float r=dot(id-pixel,id-pixel);
        if(r<cost){best=id;cost=r;}
    }
    return jfaDistance2D(pixel,vec4(best,1.,d<0.?-1.:1.),gridStep);
}
// Section comparator. A moving strip light follows a closed path above
// the work surface. The lower inset measures absolute error in texels.
float bell(float x){return exp(-x*x);}
float lineAt(float x,float w,float aa){return 1.-smoothstep(w-aa,w+aa,abs(x));}
vec2 directionOf(vec2 v){return v/max(length(v),1e-6);}
vec3 plate(vec2 p,float d,float err,vec2 fc){
    float t=2.094395102*iTime;
    float aa=1.60/iResolution.y;
    float grain=hash12(floor(p*580.));
    float cloud=valueNoise(p*4.)+.45*valueNoise(p*17.);
    vec2 key=directionOf(vec2(-.67+.45*sin(t),.77+.32*cos(t)));
    vec2 q=p-TORUS_CENTER_2D;
    float r=length(q);
    bool ring=p.x<0.;
    vec2 pc=p-CAPSULE_CENTER_2D;
    vec2 radial=vec2(pc.x,min(0.,pc.y+CAPSULE_HALF_H));
    vec2 axis=ring?directionOf(q):directionOf(radial);
    float rad=sqrt(max(.0004,CAPSULE_MID_R*CAPSULE_MID_R-SLICE_Z*SLICE_Z));
    float a=dot(axis,key);
    float b=dot(axis,vec2(-key.y,key.x));
    float brushed=valueNoise(vec2((ring?r:d)*290.,p.y*7.));
    float streak=valueNoise(vec2(p.x*3.,p.y*310.+p.x*90.));
    float light=bell((dot(p,key)-.74+.24*sin(t))*.95);
    float micro=.72+.27*grain+.25*streak+.16*cloud;
    vec3 c=vec3(.021,.037,.049)*micro*(.42+light);
    // Cut grooves and a travelling equal-distance wave on the base.
    float band=fract(d*10.+.5)-.5;
    float crest=bell((fract(d*2.-t/6.2831853+.5)-.5)*10.);
    c*=1.-.8*lineAt(band,.019,aa*10.);
    c+=vec3(.16,.21,.23)*lineAt(band-.038,.011,aa*10.)*(.18+light*.64);
    c+=vec3(.98,.43,.105)*(.025+.35*lineAt(band,.015,aa*10.))*crest;
    c+=vec3(.85,.33,.05)*exp(-abs(d)*24.)*.34;
    // Area shadow of raised edges and ambient occlusion at contact.
    float occ=0.;
    for(int i=1;i<=9;i++){
        float h=float(i)/9.;
        float s=exactSlice2D(p+.092*h*key,SLICE_Z);
        occ=max(occ,1.-smoothstep(-.025*h,.025*h,s));
    }
    c*=(1.-.83*occ)*(.26+.74*smoothstep(0.,.065,d));
    float side=exactSlice2D(p+vec2(0.,.027),SLICE_Z);
    vec3 alloy=ring?vec3(.64,.78,.9):vec3(1.,.46,.112);
    vec3 wall=alloy*(.021+.23*bell((a+.56)*9.)+.11*bell(b*7.))*(.7+.4*grain);
    c=mix(c,wall,1.-smoothstep(-aa,aa,min(side,exactSlice2D(p+vec2(0.,.013),SLICE_Z))));
    // Lathe marks, rolled bevels, softbox reflection and contrasting inlay.
    float x=-d;
    float bevel=1.-smoothstep(.0,ring?.018:.011,x);
    float nd=a*sign(r-.4);

    if(!ring){
        vec2 cap=pc-vec2(sign(pc.x)*rad,CAPSULE_CUT_Y);
        nd=pc.y>CAPSULE_CUT_Y?dot(directionOf(cap),key):a*sign(length(radial)-rad);
    }
    if(!ring && CUTAWAY>.01){
        vec2 e=vec2(.001,0.);
        vec2 g=vec2(exactSlice2D(p+e.xy,SLICE_Z)-exactSlice2D(p-e.xy,SLICE_Z),
                    exactSlice2D(p+e.yx,SLICE_Z)-exactSlice2D(p-e.yx,SLICE_Z));
        nd=dot(key,directionOf(g));
    }
    float scratch=.56+.53*brushed+.28*grain+.10*cloud;
    float lobe=.044+1.65*bell(b*3.7)+.55*bell((a-.51)*5.)+.48*bell((a+.72)*9.);
    if(!ring){
        float strip=bell((pc.y-.06-.15*sin(t)+.12*pc.x)*9.);
        lobe+=.22+.87*strip+.16*cos(pc.y*18.+t);
    }
    float spec=lobe*scratch*(.78+.35*light);
    float edge=.032+2.5*bell((nd-.72)*3.)+1.45*bell((nd+.91)*8.);
    vec3 metal=alloy*mix(spec,edge*scratch,bevel);
    metal+=alloy*lineAt(x-.004,.0017,aa)*(.38+2.*max(nd,0.));
    if(ring){
        float u=abs(r-.40);
        float width=sqrt(max(.0004,.145*.145-SLICE_Z*SLICE_Z))*.49;
        float z=u-width;
        float angle=atan(q.y,q.x+1.e-7);
        float ticks=abs(fract(angle*48./3.14159265+.5)-.5);
        float tall=abs(fract(angle*6./3.14159265+.5)-.5);
        float tick=lineAt(ticks,.054,aa*37.)*smoothstep(width-.027,width-.023,r-.40);
        tick*=1.-smoothstep(width-.017,width-.013,r-.40);
        float lens=bell((a+.34+.12*sin(t))*4.5);
        vec3 glass=vec3(.003,.044,.087)*(.47+cloud)+vec3(.027,.30,.48)*lens;
        glass+=vec3(.16,.68,.96)*bell((z+.009)*115.)*(.16+.65*max(a,0.));
        glass+=vec3(.87,.62,.27)*tick*(.62+.52*lineAt(tall,.036,.012));
        glass+=vec3(.21,.72,1.)*lineAt(u,.0013,aa)*(.26+2.*bell(b*6.));
        metal=mix(metal,glass,1.-smoothstep(-aa,aa,z));
        metal=mix(metal,vec3(.018,.013,.007),lineAt(z-.004,.004,aa));
        metal+=vec3(1.,.49,.12)*lineAt(z-.010,.0025,aa)*(.36+lobe);
        metal*=1.-.72*lineAt(x-.024,.0018,aa);
    }
    c=mix(c,metal,smoothstep(-aa,aa,x));
    c*=1.-.22*dot(p-vec2(0.,.5),p-vec2(0.,.5));
    c=mix(c,vec3(.32,.25,.16),.68*lineAt(p.x,.001,aa));
    float y=fc.y/iResolution.y;
    if(y<.14){
        float level=clamp(log2(1.+err*1024.)/10.,0.,1.);
        c=vec3(.006,.012,.021)+vec3(.09,.34,.58)*level;
        c+=vec3(1.,.25,.028)*smoothstep(.35,.92,level);
        c*=.37+.63*smoothstep(0.,.03,.14-y);
        float tick=abs(fract(p.x*20.+.5)-.5);
        float major=abs(fract(p.x*4.+.5)-.5);
        c+=vec3(.53,.42,.28)*lineAt(tick,.027,aa*20.)*step(.126-.013*lineAt(major,.03,.01),y);
    }
    c+=vec3(.46,.32,.18)*lineAt(y-.14,.00095,aa*.65);
    if(abs(p.x)>1.35)c=vec3(.009,.014,.019);
    return linearToSrgb(tonemapACES(max(c,vec3(0.))));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(fragCoord-.5*iResolution.xy)*1.60/iResolution.y+vec2(0.,.46);
    vec2 cell=SLICE_ORIGIN+(floor((p-SLICE_ORIGIN)/gridStep)+.5)*gridStep;
    float b=field(p);
    float a=b,err=0.;
    if(fragCoord.y<.14*iResolution.y){
        err=abs(estimate(cell)-field(cell))/gridStep;
    }else if(p.x<0.){
        vec2 u=(p-SLICE_ORIGIN)/gridStep-.5;
        vec2 lo=SLICE_ORIGIN+(floor(u)+.5)*gridStep;
        vec2 e=vec2(gridStep,0.);
        vec2 w=fract(u);
        a=mix(mix(estimate(lo),estimate(lo+e.xy),w.x),
              mix(estimate(lo+e.yx),estimate(lo+gridStep),w.x),w.y);
    }
    fragColor=vec4(plate(p,p.x<0.?a:b,err,fragCoord),1.);
}
