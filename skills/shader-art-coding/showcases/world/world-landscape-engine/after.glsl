#define IMPROVED
// Solstice cove review adaptation. Procedural fort and beach replace scanned meshes.
// Integer temporal harmonics replace FFT cascades. No history or textures.
#define DEBUG_MODE 0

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

// ---- shader-skills library: water ----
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
const float turn=6.28318530718;
float phase;
vec3 sun,light,ambient;
float fBmCoast(vec2 p){
    float a=.52,v=0.;
    for(int i=0;i<6;i++){v+=a*valueNoise(p);p=mat2(1.74,1.13,-1.13,1.74)*p+7.1;a*=.5;}
    return v;
}
vec3 sky(vec3 d){
    float y=max(d.y,0.),s=max(dot(sun,d),0.);
    float r=length(sun-d);
    vec3 c=mix(vec3(1.68,.91,.52),vec3(.082,.19,.36),1.-exp(-6.5*y));
    vec2 q=d.xz/(y+.16)*1.8+.055*vec2(cos(phase),sin(phase));
    q.y*=1.78;
    float v=fBmCoast(q+fBmCoast(q*.71)*.84);
    float lit=clamp(.46+5.*(v-fBmCoast(q+vec2(.045,.017))),0.,1.);
    vec3 cloud=mix(vec3(.22,.21,.29),vec3(1.56,.71,.38),lit);
    c=mix(c,cloud,smoothstep(.445,.66,v)*smoothstep(.02,.15,y));
    return c+vec3(1.,.47,.15)*(.17/(.06+r*r*4.)+.0016/(.0006+r*r)+22.*(1.-smoothstep(.019,.021,r)));
}
float bed(vec2 p){
    return min(1.05,.067*(p.y+20.+.35*p.x+4.8*sin(.16*p.x)+5.*(valueNoise(p*.13)-.5))+ .11*(valueNoise(p*.69)-.5));
}
float fort(vec3 p){
    vec2 q=vec2(abs(p.x)-22.,p.z);
    float r=length(q), a=atan(q.y,q.x+.00001);
    float parapet=abs(fract(a*16./turn+.5)-.5);
    float tower=max(r-6.7+.105*p.y,max(p.y-14.,min(p.y-12.75,(parapet-.28)*2.)));
    float gate=length(vec2(p.x,max(p.y-4.5,0.)))-2.25;
    float wall=max(max(abs(p.z)-1.4,abs(p.x)-22.),max(-gate,max(p.y-10.,min(p.y-9.,abs(mod(p.x+1.6,3.2)-1.6)-.8))));
    float ledge=max(r-6.7+.105*p.y-.18,abs(p.y-12.15)-.22);
    float gateDoor=max(max(abs(p.x)-3.,abs(p.z-1.68)-.23),p.y-7.);
    float jamb=max(abs(gate+.35)-.39,abs(p.z+1.35)-.31);
    return min(min(tower,ledge),min(wall,min(gateDoor,jamb)));
}
float stone(vec3 p,vec3 center,vec3 scale){
    vec3 q=(p-center)/scale;
    return (max(length(q)*.87,max(abs(q.x+.26*q.y),abs(q.y-.18*q.z)))-.91)*scale.y;
}
vec2 scene(vec3 p){
    float b=bed(p.xz);
    vec2 hit=vec2(p.y-b,1.);
    float w=fort(p);
    if(w<hit.x) hit=vec2(w,2.);
    float r=min(stone(p,vec3(9.,-.16,-33.),vec3(3.2,1.6,2.6)),stone(p,vec3(5.,-.1,-34.),vec3(1.7,1.2,2.)));
    r=min(r,stone(p,vec3(30.,-.35,-41.),vec3(5.3,2.9,4.1)));
    r=min(r,stone(p,vec3(26.,-.5,-42.),vec3(1.8,1.3,1.5)));
    r=min(r,stone(p,vec3(16.,-.33,-45.),vec3(1.3,.75,1.4)));
    if(r<3.)r+=.32*(valueNoise(p*1.7)-.5)+.13*(valueNoise(p*5.)-.5)+.072*(valueNoise(p*13.)-.5);
    if(r<hit.x)hit=vec2(r,3.);
    return hit;
}
vec2 trace(vec3 o,vec3 d,float end){
    float t=.05;
    for(int i=0;i<105;i++){
        vec2 h=scene(o+t*d);
        if(h.x<.0005*t)return vec2(t,h.y);
        // Avoid exhausting the budget along almost tangent sand and reflected rays.
        float stepLen=h.x*.77;
        if(h.y==1.&&h.x<1.3){
            float pace=max(.16,.24-d.y);
            stepLen=min(min(h.x/pace,.65),max(.016,fort(o+t*d)*.8));
        }
        t+=max(.01,stepLen);
        if(t>end)break;
        if(d.y>=0.&&o.y+t*d.y>14.2)break;
    }
    return vec2(end,0.);
}
vec3 distant(vec3 d){
    float x=d.x+.79;
    float h=.023+.19*abs(x)+.17*(fBmCoast(vec2(d.x*8.,2.))-.34);
    if(d.y>h)return sky(d);
    float g=fBmCoast(vec2(d.x*43.+d.y*8.,d.y*11.));
    g+=.36*fBmCoast(vec2(d.x*238.+d.y*46.,d.y*95.))-.18;
    float back=smoothstep(.012,.045+abs(x)*.073,d.y+.043*(fBmCoast(vec2(d.x*14.,7.))-.5));
    vec3 c=mix(vec3(.046,.049,.069),vec3(.19,.17,.2),back)*(.51+.92*g);
    return c+vec3(1.,.47,.22)*(.115/(.08+3.*dot(sun-d,sun-d)))+vec3(.08,.084,.105)*exp(-max(0.,d.y)*15.);
}
vec3 surface(vec3 p,float id,float t){
    float e=.0008*t;
    vec2 k=vec2(e,0.);
    vec3 n=normalize(vec3(scene(p+k.xyy).x-scene(p-k.xyy).x,scene(p+k.yxy).x-scene(p-k.yxy).x,scene(p+k.yyx).x-scene(p-k.yyx).x)+vec3(0,1e-6,0));
    vec2 uv=vec2(p.x,p.y);
    vec2 q=vec2(abs(p.x)-22.,p.z);
    if(length(q)<6.8)uv.x=atan(q.y,q.x+.00001)*6.;
    if(id!=2.)uv=p.xz+p.y*vec2(.46,1.1);
    float grain=fBmCoast(uv*2.);
    vec3 mat=mix(vec3(.31,.22,.14),vec3(.81,.64,.42),grain);
    if(id==2.){
        vec2 b=uv*vec2(1.6,3.6)+.16*vec2(valueNoise(uv*9.),valueNoise(uv*6.));
        float arch=length(vec2(p.x,max(p.y-4.5,0.)));
        if(arch<3.05&&p.z<0.)b=vec2(arch*1.4, p.y>4.5?atan(p.y-4.5,p.x)*8.:p.y*2.5);
        b.x+=hash12(vec2(floor(b.y),0.));
        vec2 edge=abs(fract(b)-.5);
        mat*=.47+.7*hash12(floor(b));
        mat*=1.-.43*smoothstep(.39,.5,max(edge.x,edge.y));
        mat*=.24+.76*smoothstep(.85,4.4,p.y+grain*1.7);
        mat*=.49+grain;
        if(abs(p.x)<2.35&&p.z>1.4)mat*=.046+.08*fract(p.x*4.);
        float slit=abs(fract(uv.x*.21)-.5);
        if(length(q)<6.8&&slit<.031&&abs(p.y-9.7)<.69)mat*=.07;
        mat*=1.-.47*exp(-abs(p.y-11.88)*6.);
        n=normalize(n+.17*(valueNoiseD(uv*8.).y*vec3(n.z,0,-n.x)+valueNoiseD(uv*6.).z*vec3(0,1,0)));
    }
    if(id==3.){
        float fleck=fBmCoast(uv*22.);
        mat*=.08+.48*grain*fleck;
        n=normalize(n+vec3(valueNoiseD(uv*21.).yz,0.)*.34);
    }
    if(id==1.){
        mat*=.33+.67*smoothstep(.0,.57,p.y);
        mat*=.78+.35*valueNoise(uv*12.);
        n=normalize(vec3(n.x*.22,1.,n.z*.22));
    }
    float sh=1.,l=.12;
    for(int i=0;i<24;i++){
        float h=scene(p+n*.08+sun*l).x;
        sh=min(sh,clamp(h*10./l,0.,1.));l+=max(h,.09);
        if(l>55.||sh==0.)break;
    }
    float ao=1.;
    for(int i=1;i<=4;i++){
        float l=.19*float(i*i);
        ao*=.66+.34*clamp(scene(p+n*l).x/l,0.,1.);
    }
    vec3 c=mat*(ambient*(.62+.38*n.y)*ao+light*max(dot(n,sun),0.)*sh);
    if(id==1.){
        vec3 ray=normalize(p-vec3(25.,3.75,-53.));
        vec3 reflected=reflect(ray,n);
        float film=1.-smoothstep(.01,.32,p.y+grain*.085);
        c=mix(c,sky(reflected)*.55,film*.47);
    }
    if(id==3.)c+=light*sh*pow(max(0.,dot(normalize(sun+normalize(vec3(25.,3.,-53.)-p)),n)),12.)*.13;
    if(DEBUG_MODE==2)return n*.5+.5;
    return mix(c,vec3(.34,.29,.32),1.-exp(-.0016*t))+vec3(1.,.46,.19)*.19*exp(-.088*(p.x+26.))*smoothstep(10.,45.,t);
}
// Group velocity and phases approximated by a periodic directional spectrum.
vec4 sea(vec2 p,float px){
    vec4 w=vec4(0.);
    for(int i=0;i<18;i++){
        float j=float(i);
        float k=.83*exp(.265*j);
        vec2 dir=vec2(sin(j*2.4+.22),cos(j*2.4+.22));
        dir.y=abs(dir.y);
        float a=(.057+.025*cos(j*3.7))*pow(k,-1.17)*smoothstep(2.,6.,turn/(px*k));
        float f=dot(dir,p)*k-phase*floor(.5+sqrt(k*9.81)*3./turn)+j*4.1;
        w+=a*vec4(sin(f),k*cos(f)*dir,k*sin(f));
    }
    return w;
}
vec3 water(vec3 o,vec3 d,float t){
    float px=t/(iResolution.y*1.14*sqrt(max(.03,-d.y)));
    vec3 p=o+d*t;
    float depth;
    // Solve a bounded height intersection near the flat plane for both views.
    float lo=t-.25/max(-d.y,.03),hi=t+.25/max(-d.y,.03);
    for(int i=0;i<6;i++){
        float test=(lo+hi)*.5;
        vec3 m=o+test*d;
        float limit=max(.001,-bed(m.xz)*.4);
        float h=limit*tanh(clamp(sea(m.xz,max(px,.17)).x/limit,-8.,8.));
        if(m.y>h)lo=test;else hi=test;
    }
    p=o+d*mix(t,(lo+hi)*.5,smoothstep(.075,.19,-d.y));
    depth=max(.001,-bed(p.xz));
    vec4 w=sea(p.xz,px);
    float u=clamp(w.x/(.4*depth),-8.,8.);
    float sat=tanh(u);
    vec2 slope=w.yz*(1.-sat*sat);
#ifdef IMPROVED
    vec2 b=vec2(.18,0.);
    slope/=clamp(1.-1.9*w.w,.48,1.48);
    vec2 ripple=p.xz*vec2(5.,11.)+vec2(cos(phase*2.),sin(phase*2.))*.55;
    slope+=.035*valueNoiseD(ripple).yz*(1.-smoothstep(.035,.11,px));
    slope+=.4*(sat-u*(1.-sat*sat))*(-vec2(bed(p.xz+b),bed(p.xz+b.yx))-depth)/b.x;
#endif
    vec3 n=normalize(vec3(-slope.x,1.,-slope.y));
    n=normalize(n-d*max(.0,.02+dot(n,d)));
    vec3 r=reflect(d,n);
    r.y=max(.018,abs(r.y));
    vec2 h=trace(vec3(p.x,max(p.y,0.)+.08,p.z),r,90.);
    vec3 refl=h.y>0.?surface(vec3(p.x,max(p.y,0.)+.08,p.z)+r*h.x,h.y,h.x):distant(r);
    vec3 tr=refract(d,n,.75019);
    vec3 trans=beerTransmittance(vec3(.54,.265,.16),depth*(1.3-1./tr.y));
    vec3 c=mix(vec3(.006,.058,.075),vec3(.16,.11,.077),trans);
#ifdef IMPROVED
    float back=pow(max(.0,dot(d,sun)),4.);
    float crest=smoothstep(-.025,.097,w.x);
    float shadow=1.;
    float st=.09;
    for(int i=0;i<14;i++){
        float v=scene(p+sun*st+vec3(0,.065,0)).x;
        shadow=min(shadow,clamp(6.*v/st,0.,1.));
        st+=max(.1,v);
        if(st>28.)break;
    }
    c*=.45+.55*shadow;
    c+=vec3(.015,.18,.17)*crest*(.35+back)*shadow*(1.-trans.r);
#endif
    c=mix(c,refl,fresnelDielectric(-dot(n,d),1.,1.333));
    float spec=max(dot(n,normalize(sun-d)),0.);
    float specVisibility=1.;
#ifdef IMPROVED
    specVisibility=shadow;
#endif
    c+=specVisibility*light*(pow(spec,570.)*4.+pow(spec,80.)*.034);
#ifdef IMPROVED
    float foam=max(smoothstep(.55,1.42,u),smoothstep(.105,.265,w.w))*smoothstep(.01,.095,depth);
    float wash=depth+.038*sin(p.z*2.6-2.*phase+3.*valueNoise(p.xz*.8));
    foam=max(foam,(1.-smoothstep(.027,.156,wash))*smoothstep(0.,.042,depth));
    float contact=scene(p).x;
    foam=max(foam,(1.-smoothstep(.045,.44,contact))*(.42+.58*crest));
    vec2 q=p.xz-slope*.34+vec2(cos(phase),sin(phase))*.06;
    float eddy=valueNoise(q*1.7);
    float lace=abs(.42*eddy+.38*valueNoise(q*7.+eddy*2.7)+.2*valueNoise(q*31.)-.5);
    c=mix(c,vec3(.82,.87,.85)*(ambient+shadow*light*max(dot(n,sun),0.)),foam*(1.-smoothstep(.09*foam,.08+.19*foam,lace)));
#endif
    if(DEBUG_MODE==2)return n*.5+.5;
    return mix(vec3(.12,.08,.058),c,smoothstep(.0,.043,depth));
}
vec3 sampleCove(vec2 fragCoord){
    phase=turn*mod(iTime,3.)/3.;
    sun=normalize(vec3(-1.17,.206,1.));
    light=vec3(3.8,1.79,.77);
    ambient=vec3(.23,.31,.45);
    vec2 uv=(fragCoord-.5*iResolution.xy)/iResolution.y;
    vec3 o=vec3(25.+.59*sin(phase),4.2+.07*cos(phase),-53.+.3*cos(phase));
    vec3 f=normalize(vec3(-.51,.003,1.)),right=normalize(cross(vec3(0,1,0),f));
    vec3 d=normalize(f*1.14+right*uv.x+cross(f,right)*uv.y);
    float end=d.y<-.001?min(100.,-o.y/d.y):100.;
    vec2 h=trace(o,d,end);
    vec3 c;
    if(h.y>0.) c=surface(o+h.x*d,h.y,h.x);
    else if(end<100.) c=water(o,d,end);
    else c=distant(d);
    if(DEBUG_MODE==2)return c;
    return tonemapACES(c*.91);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 color=sampleCove(fragCoord+vec2(.23,.25));
    color+=sampleCove(fragCoord-vec2(.23,.25));
    fragColor=vec4(linearToSrgb(max(.5*color,vec3(0.))),1.);
}
