// @render time=0.1
// Forest LOD • portable approximation. Depth-sorted tree planes,
// tapered boughs, analytic near sprays and filtered distant silhouettes.
// No atlas, MRTs or reprojected history in this gallery view.

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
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

// ---- shader ----
float phaseF;
float edgeF(float d,float px){return 1.-smoothstep(-px,px,d);}
float hills(vec2 p){
    return .115*p.y+1.15*sin(.085*p.x+.035*p.y)+.65*cos(.145*p.y-.065*p.x)+.28*sin(.28*p.x+.21*p.y);
}
float fieldF(vec2 p){
    float f=0.,a=.52;
    for(int i=0;i<5;i++){ f+=a*valueNoise(p);p=mat2(1.72,1.17,-1.17,1.72)*p+17.;a*=.5; }
    return f;
}
vec3 sunF;
vec3 skyF(vec3 ray){
    float y=ray.y,m=max(dot(ray,sunF),0.);
    float d=length(ray-sunF);
    vec3 c=mix(vec3(1.05,.68,.34),vec3(.28,.46,.74),smoothstep(-.02,.22,y));
    c=mix(c,vec3(.08,.21,.54),smoothstep(.16,.72,y));
    return c+vec3(1.3,.74,.28)*(.34*pow(m,4.)+1.15*pow(m,28.)+3.2*pow(m,200.))+vec3(15,10,4.8)*edgeF(d-.022,.004);

}
vec3 airF(vec3 c,vec3 ray,float z){
    return mix(c,skyF(ray),1.-exp(-max(z-18.,0.)*.0058));

}
vec4 pineF(vec2 p,float seed,float px,float heightPx,vec3 ray){
    float h=clamp(p.y,0.,1.);
    float gust=sin(phaseF+seed*.43)+.32*sin(2.*phaseF+seed);
    p.x-=(.026*gust+.018*sin(seed))*pow(h,1.6)+.006*sin(h*8.+seed)*h;
    float x=abs(p.x),s=sign(p.x);
    float trunk=.039*(1.-.86*h)+.02*exp(-18.*h);
    float bark=edgeF(max(x-trunk,max(-p.y,p.y-1.)),px);
    float woodLight=smoothstep(.2,1.,p.x/trunk);
    float leaf=0.,light=0.;
    // Test neighboring tiers, since a hanging spray can cross a tier boundary.
    float bands=7.;
    float tier=(p.y-.22)/.11;
    for(int j=-2;j<=1;j++){
        float i=floor(tier+.5)+float(j);
        if(i<0.||i>=bands)continue;
        vec2 r=hash22(vec2(i+13.*s,seed));
        float b=i/(bands-1.);
        float len=(.368-.245*b)*(.64+.51*r.x);
        float u=x/len;
        if(u>1.38)continue;
        float axis=.22+.11*i+.036*(r.y-.5)+u*(.089*b-.075+.075*(r.y-.5))+.057*u*u;
        axis+=.009*u*u*sin(phaseF*2.+seed+i*2.);
        float y=p.y-axis;
        float twig=edgeF(max(abs(y)-(.012-.007*b)*(1.-.81*u),x-len),px);
        woodLight=mix(woodLight,.14+.6*step(0.,y),twig);
        bark=max(bark,twig);
        float reach=1.-.46*b;
        float spacing=.039*reach;
        float q=(x-y*(.54+.39*r.y))/spacing+r.x;
        float k=floor(q);
        vec2 a=hash22(vec2(k+i*37.,seed+5.*s));
        float rise=(.056+.071*a.x)*reach;
        float v=(y+.018*reach)/rise;
        float crossX=abs(fract(q)-.5);
        float envelope=max(.23-u,u-1.12)*len;
        float dist=max(max(-v,v-1.)*rise,(crossX-.59*(1.-v*v))*spacing);
        float coarse=max(envelope,abs(y-.031*reach)-.045*reach);
        float lod=smoothstep(42.,108.,heightPx);
        float d=mix(coarse,max(dist,envelope),lod);
        d+=.025*(valueNoise(vec2(x,y)*68.+seed+i)-.5)*lod;
        float mask=edgeF(d,px)*(1.-smoothstep(1.,1.22,u));
        float lum=clamp(.19+.39*u+.18*b+.21*v+.13*s+.21*(a.y-.5),0.,1.);
        light=mix(light,lum,mask);
        leaf=max(leaf,mask);
    }
    vec3 wood=vec3(.088,.056,.034)*(.15+woodLight*woodLight*1.45);
    vec3 green=vec3(.036,.104,.022)*(.38+light*light*vec3(4.6,2.25,.97)*(.35+.8*max(dot(ray,sunF),0.)));

    return vec4(mix(wood,green,leaf),leaf+bark*(1.-leaf));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phaseF=iTime*2.09439510239;
    sunF=normalize(vec3(.56,.23,.79));
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(1.12*sin(phaseF),2.8+.073*sin(2.*phaseF),-22.+.19*cos(phaseF));
    vec3 fw=normalize(vec3(.15*ro.x,4.9,12.)-ro);
    vec3 rt=normalize(cross(vec3(0,1,0),fw));
    vec3 ray=normalize(2.414214*fw+uv.x*rt+uv.y*cross(fw,rt));
    vec3 c=skyF(ray);
    float ground=180.;
    if(ray.y<.14){
        float t=0.;
        for(int j=0;j<55;j++){
            vec3 pt=ro+ray*t;
            float gap=pt.y-hills(vec2(-pt.x,pt.z));
            if(gap<.001||t>155.)break;
            t+=gap/(.43-ray.y);
        }
        vec2 g=(ro+ray*t).xz;
        if(t<155. && ro.y+t*ray.y-hills(vec2(-g.x,g.y))<.025){
            ground=t;
            float m=fieldF(g*.68);
            vec3 dirt=mix(vec3(.036,.072,.02),vec3(.092,.056,.026),smoothstep(.32,.72,m));
            c=airF(dirt*(.42+.67*valueNoise(g*6.)),ray,t);
        }
    }
    // Back to front. Explicit near placements match the six hero trees.
    for(int row=20;row>=0;row--){
        float i=float(row),z=-12.6,x=1.4,size=5.6;
        if(row==1){z=-10.5;x=4.6;size=6.45;}
        if(row==2){z=-10.;x=-4.9;size=6.25;}
        if(row==3){z=-4.5;x=8.5;size=7.2;}
        if(row==4){z=-3.5;x=-8.2;size=6.8;}
        if(row==5){z=1.5;x=-.8;size=7.45;}
        if(row==6){z=2.;x=4.7;size=6.7;}
        if(row==7){z=3.;x=-5.9;size=6.4;}
        float cell=0.;
        if(row>=8){
            z=4.+4.97*(i-8.);
            float shift=hash12(vec2(i,4.))*6.;
            cell=floor((ro.x+ray.x/ray.z*(z-ro.z)-shift)/6.+.5);
            vec2 rnd=hash22(vec2(cell,i));
            x=6.*cell+shift+.85*(rnd.x-.5);
            size=4.65+rnd.y*2.05+.037*i;
        }
        float t=(z-ro.z)/ray.z;
        vec2 p=((ro+ray*t).xy-vec2(x,hills(vec2(-x,z))-.12))/size;
        if(abs(p.x)>.54||p.y<-.02||p.y>1.09||t>ground+.45)continue;
        float hp=iResolution.y*1.2071/(t*dot(ray,fw))*size;
        vec4 tree=pineF(p,i*71.+cell,.59/hp,hp,ray);
        float blend=1.;
        if(row>=8)blend=1.-smoothstep(2.16,2.56,abs(p.x*size));
        c=mix(c,airF(tree.rgb,ray,t),tree.a*blend);
    }
    fragColor=vec4(linearToSrgb(tonemapAgX(c)),1.);
}
