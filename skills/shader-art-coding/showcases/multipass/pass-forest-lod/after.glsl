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
    vec2 q=ray.xy*vec2(4.,14.)+vec2(.024*sin(phaseF),.037*cos(phaseF));
    float n=fieldF(q+fieldF(.67*q)*1.7);
    float w=smoothstep(.46,.74,n);
    vec3 c=mix(vec3(1.7,.78,.26),vec3(.016,.087,.185),smoothstep(.10,.49,y));
    c=mix(c,mix(vec3(1.65,.76,.29),vec3(.18,.19,.22),w),w*.83);
    c+=vec3(1.,.48,.11)*(.062/(d*d+.007)+38.*edgeF(d-.014,.001));
    float ridge=.21+.134*fieldF(vec2(ray.x*7.,37.))-.10*exp(-10.*d*d);
    ridge+=.022*(fieldF(vec2(73.*ray.x,15.))-.5);
    vec2 face=vec2(ray.x*42.,y*14.);
    face.x+=fieldF(face*.19)*4.;
    float ribs=fieldF(face);
    float snow=smoothstep(.28,.33,y+.15*(ribs-.52)+.036*valueNoise(face*5.));
    vec3 rock=mix(vec3(.031,.061,.105),vec3(.53,.36,.23),smoothstep(.39,.76,ribs)*.6);
    rock=mix(rock,vec3(1.13,.82,.59)*(.36+ribs),snow);
    vec3 mist=vec3(.176,.247,.32);
    rock=mix(rock,mist,.16+.73*exp(-14.*max(y-.15,0.)));
    c=mix(c,rock+vec3(.94,.46,.17)*pow(m,14.),edgeF(y-ridge,.0014));
    return c;

}
vec3 airF(vec3 c,vec3 ray,float z){
    float m=max(0.,dot(ray,sunF));
    float r=length(ray-sunF);
    vec2 a=(ray.xy-sunF.xy)/max(.02,r);
    float beams=.3+1.32*fieldF(a*vec2(8.,4.)+vec2(1.2,.04*sin(phaseF)));
    float low=exp(-16.*abs(ray.y-.086));
    vec3 fog=vec3(.074,.145,.22)*(.57+low)+vec3(1.,.42,.098)*beams*(.043/(r*r+.023)+low*.32*pow(m,8.));
    float ext=.009*max(z-9.,0.)+.012*max(z-24.,0.);
    return mix(c,fog,1.-exp(-ext));

}
vec4 pineF(vec2 p,float seed,float px,float heightPx,vec3 ray){
    float h=clamp(p.y,0.,1.);
    float gust=sin(phaseF+seed*.43)+.32*sin(2.*phaseF+seed);
    p.x-=(.026*gust+.018*sin(seed))*pow(h,1.6)+.006*sin(h*8.+seed)*h;
    float x=abs(p.x),s=sign(p.x);
    float trunk=.024*(1.-.91*h)+.017*exp(-23.*h);
    float bark=edgeF(max(x-trunk,max(-p.y,p.y-1.)),px);
    float ridges=fieldF(vec2(p.x*180.,p.y*11.)+seed);
    float side=smoothstep(.14,1.,p.x/trunk+.64*(ridges-.5));
    vec3 wood=vec3(.013,.009,.007)*(.36+1.25*ridges)+vec3(.25,.109,.029)*side*side*ridges;
    vec3 rgb=wood*bark;
    float alpha=bark;
    float nearL=smoothstep(64.,185.,heightPx);
    float bands=14.+floor(6.*hash12(vec2(seed,6.)));
    float tier=(p.y-.17)*bands/.81;
    // Conifer whorls. Stagger alternate branches in depth and let each tip
    // bend relative to its fixed collar. Micro detail fades by projected size.
    float grain=mix(.5,valueNoise(p*vec2(239.,310.)+seed),smoothstep(135.,360.,heightPx));
    for(int j=-3;j<=3;j++){
        float i=floor(tier+.5)+float(j);
        if(i<0.||i>bands)continue;
        vec2 r=hash22(vec2(i+33.*s,seed));
        float b=i/bands;
        float len=(.037+.338*pow(1.-b,.83))*(.55+.57*r.x);
        float u=x/len;
        if(u>1.29)continue;
        float axis=.17+.81*b+.036*(r.y-.5);
        axis+=u*((.14*r.y-.076-.102*(1.-b))+.078*u)*(1.-.73*b);
        axis+=.009*u*u*sin(phaseF*2.+seed+i*2.);
        float y=p.y-axis;
        float twig=edgeF(max(abs(y)-(.005-.003*b)*(1.-.88*u),x-len),px);
        float reach=1.-.59*b;
        float spacing=.029*reach;
        float q=(x-y*(.55+.57*r.x))/spacing+r.x;
        float k=floor(q);
        vec2 a=hash22(vec2(k+i*37.,seed+5.*s));
        float rise=(.043+.056*a.x)*reach;
        float v=(y+.015*reach)/rise;
        float crossX=abs(fract(q)-.5);
        float ripple=mix(.5,valueNoise(vec2(x*94.,y*115.)+seed+i),smoothstep(50.,173.,heightPx));
        float envelope=max(.065*r.x-u,u-1.055+.22*(ripple-.5))*len;
        float serration=(grain-.5)*.017*nearL+(ripple-.5)*.029;
        float dist=max(max(-v,v-1.)*rise,(crossX-.68*(1.-v*v))*spacing);
        float coarse=abs(y-.008*reach)-(.014+.017*a.y)*reach;
        float d=max(envelope,mix(coarse,dist,.78*nearL)+serration*reach);
        float mask=edgeF(d,px*1.45+.0012)*(1.-smoothstep(1.04,1.23,u));
        float glow=clamp(.13+.42*u+.19*b+.23*v+.17*s+.34*(a.y-.5)+.38*(ripple-.5),0.,1.);
        float sunlit=pow(max(dot(ray,sunF),0.),9.);
        float shine=glow*glow*glow*(.23+sunlit)*(.18+1.65*r.y);
        shine+=1.15*sunlit*smoothstep(.64,1.,v)*smoothstep(.55,.84,grain);
        vec3 spray=(vec3(.004,.013,.012)*(.28+glow)+vec3(.34,.268,.036)*shine)*(.38+grain);
        spray*=.4+.6*smoothstep(.0,.74,b+.38*u);
        float cover=max(mask,twig);
        // Fade the outer candidate before the tier search window advances.
        cover*=1.-smoothstep(2.85,3.49,abs(i-tier));
        rgb=mix(rgb,mix(wood*.45,spray,mask),cover);
        alpha+=cover*(1.-alpha);
    }
    return vec4(rgb/max(alpha,.001),alpha);
}
// Cone projected opposite the light; contact footprint and penumbra grow separately.
float shadeF(vec2 g,vec2 base,float size){
    vec2 d=(base-g)/size;
    vec2 l=normalize(sunF.xz);
    float t=dot(d,l);
    float w=abs(dot(d,vec2(l.y,-l.x)));
    float a=smoothstep(-.01,.91,t)*(1.-smoothstep(2.3,4.7,t));
    return min(smoothstep(.01,.28,length(d)),1.-a*(1.-smoothstep(.06,.42,w)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phaseF=iTime*2.09439510239;
    sunF=normalize(vec3(.344,.208,.94));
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

            float vis=shadeF(g,vec2(-4.9,-10.),6.25)*shadeF(g,vec2(4.6,-10.5),6.45)
                    *shadeF(g,vec2(1.4,-12.6),5.6)*shadeF(g,vec2(-.8,1.5),7.45)
                    *shadeF(g,vec2(8.5,-4.5),7.2)*shadeF(g,vec2(-8.2,-3.5),6.8);
            float shafts=fieldF(vec2(dot(g,vec2(.94,-.344)),g.y*.13));
            float grass=mix(valueNoise(g*vec2(39.,13.)+m*6.),.5,smoothstep(12.,32.,t));
            float tuft=fieldF(g*vec2(5.,2.)+grass*.4);
            float sun=vis*vis*smoothstep(.36,.66,shafts+.33*(tuft-.5));
            vec3 soil=(vec3(.012,.027,.023)*(.49+.51*vis)+vec3(.349,.196,.033)*sun)*(.22+1.66*tuft*tuft)*(.36+grass);
            // Thin bent sedges in front of the terrain hit. Quantize the
            // intercept in world Z, then solve each blade at the ray height.
            float gust=sin(phaseF+.7*g.x+.31*g.y);
            if(t<30.){
                for(int blade=0;blade<9;blade++){
                    float z=(floor(g.y*9.)-float(blade))/9.;
                    float dt=(z-g.y)/ray.z;
                    float x=g.x+dt*ray.x;
                    float y=ro.y+(t+dt)*ray.y-hills(vec2(-x,z));
                    if(y<0.||y>.29)continue;
                    float q=(x-y*(.14+.44*y*gust+.34*sin(z*22.)))*22.;
                    vec2 r=hash22(vec2(floor(q),floor(z*9.+.5)));
                    float h=y/(.045+.215*r.x*r.x);
                    float d=abs(fract(q)-.25-.5*r.y)-.16*(1.-h);
                    float px=22.*t/iResolution.y;
                    float cov=edgeF(d,.6*px)*min(1.,.35/px)*(1.-smoothstep(.75,1.,h));
                    vec3 straw=vec3(.024,.046,.028)+vec3(.68,.361,.046)*sun;
                    soil=mix(soil,straw*(.32+h)*(.48+r.y),cov*(1.-smoothstep(17.,30.,t)));
                }
            }
            c=airF(soil,ray,t);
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
    float flare=length(ray-sunF);
    c+=vec3(1.,.39,.058)*.065*exp(-12.*flare);
    fragColor=vec4(linearToSrgb(tonemapAgX(c*1.27)),1.);
}
