

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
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
// Random vec3 in [0,1)^3 for an integer-valued 3D input.
vec3 hash33(vec3 p) { return uintToUnit(pcg3d(uvec3(ivec3(floor(p))))); }

// ---- shader-skills library: noise ----
// Quintic fade 6t^5 - 15t^4 + 10t^3: C2-continuous interpolation weights for lattice noise.
vec2 quinticFade(vec2 f) { return f * f * f * (f * (f * 6.0 - 15.0) + 10.0); }
vec3 quinticFade(vec3 f) { return f * f * f * (f * (f * 6.0 - 15.0) + 10.0); }
// Derivative of quinticFade: 30 t^2 (t - 1)^2.
vec2 quinticFadeDeriv(vec2 f) { return 30.0 * f * f * (f * (f - 2.0) + 1.0); }
vec3 quinticFadeDeriv(vec3 f) { return 30.0 * f * f * (f * (f - 2.0) + 1.0); }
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
// Three-second flat divide review. CPU patch mesh approximated by a continuous
// heightfield with footprint LOD. No cube sphere, stitch indices or history.
// @render time=1.2
const mat2 turn = mat2(.8,.6,-.6,.8);
float ridge(vec2 p, float px) {
    float total=0., weight=1., amp=1.;
    for(int i=0;i<8;i++){
        float g=gradientNoiseD(p).x;
        float r=max(0.,1.-1.55*sqrt(.001+g*g));
        r*=r;
        float keep=1.-smoothstep(.18,.55,px);
        total+=amp*weight*mix(.46,r,keep);
        if(keep<.01) break;
        weight=min(1.,r*2.1);
        amp*=.46;
        p=turn*p*2.07+vec2(11.31,7.19);
        px*=2.07;
    }
    return total;
}
float land(vec2 p,float px){
    float spine=14.*sin(.032*p.y)+5.5*sin(.079*p.y);
    float d=p.x-spine;
    float flank=exp(-abs(d)/mix(34.,23.,smoothstep(-4.,4.,d)));
    float crest=10.2+2.8*sin(.025*p.y)+3.4*gradientNoiseD(vec2(.048*p.y,1.3)).x;
    vec2 q=.055*p;
    q.x+=.48*gradientNoiseD(q*.65+2.1).x;
    // A local uplift on the spine leaves a saddle behind the summit.
    vec2 summit=p-vec2(15.,31.);
    summit.x+=.23*summit.y+1.4*gradientNoiseD(.18*p).x;
    float horn=max(0.,1.-length(summit*vec2(.072,.054)));
    return -2.+flank*crest+horn*8.4
        +3.6*max(0.,1.-length((summit-vec2(-6.,-2.))*vec2(.18,.086)))
        +2.6*max(0.,1.-length((summit-vec2(3.,5.))*vec2(.19,.11)))+(1.45+1.6*flank+horn)*ridge(q,.055*px)
        +smoothstep(23.,70.,abs(d))*4.;
}
float traceLand(vec3 eye,vec3 ray,float pixel){
    float t=1.,prev=0.;
    for(int i=0;i<260;i++){
        vec3 p=eye+t*ray;
        if(t>155. || p.y>34.)break;
        float gap=p.y-land(p.xz,t*pixel);
        if(gap<0.){
            for(int j=0;j<7;j++){
                float m=.5*(t+prev);
                p=eye+m*ray;
                if(p.y>land(p.xz,m*pixel))prev=m;else t=m;
            }
            return t;
        }
        prev=t;
        t+=max(t*pixel*.69,min(3.,gap*.29));
    }
    return 300.;
}
vec3 surface(vec3 p,float px){
    vec2 e=vec2(.65*px,0.);
    return normalize(vec3(land(p.xz-e,px)-land(p.xz+e,px),2.*e.x,
                     land(p.xz-e.yx,px)-land(p.xz+e.yx,px)));
}
// Late winter sun. Probe successively broader ridges for penumbra.
float visibility(vec3 p,vec3 s,float px){
    float d=px*2.,vis=1.;
    for(int i=0;i<23;i++){
        vec3 q=p+s*d;
        float gap=q.y-land(q.xz,max(px,.018*d));
        vis=min(vis,smoothstep(-.045,.055,(gap+.6*px)/d));
        if(vis<.01||d>55.)break;
        d=d*1.31+.04;
    }
    return vis;
}
vec3 sky(vec3 v,vec3 s){
    float y=max(v.y,0.), mu=max(dot(v,s),0.);
    float warm=pow(mu,3.);
    vec3 c=mix(vec3(.86,.52,.38)+warm*vec3(2.,.94,.24),vec3(.018,.088,.22),1.-exp(-y*9.));
    vec2 q=v.xz*vec2(.86,1.41)/(y+.048);
    q.y+=.89*fbm(.72*q,4);
    float veil=fbm(q,7)+.23*fbm(q*4.1,4);
    float cloud=smoothstep(-.14,.42,veil)*smoothstep(.0,.1,y);
    vec3 rim=mix(vec3(.19,.16,.21),vec3(1.64,.68,.28),smoothstep(-.2,.25,fbm(q+.13,5)));
    return mix(c,rim,.51*cloud)+vec3(1.4,.69,.24)*pow(mu,9.);
}
vec3 shade(vec3 p,vec3 n,vec3 s,vec3 v,float t,float px){
    float vis=visibility(p,s,px);
    // Broken tilted bedding and longitudinal joints on exposed faces.
    vec3 q=p;
    q.y+=.32*p.x-.16*p.z;
    vec4 g=gradientNoiseD(q*vec3(2.,1.,2.));
    vec4 b=gradientNoiseD(q*vec3(2.,7.,2.)+g.x*.52);
    float fine=1.-smoothstep(.22,.86,px*7.);
    float seam=fbm(vec2(p.z*.62,q.y*1.8)+.42*g.x,5)+.4*b.x*fine;
    float drift=fbm(p.xz*.37,4);
    float snow=smoothstep(.65,.85,n.y+.22*seam+.18*g.x+.034*(p.y-11.)+.14*drift)*smoothstep(4.,9.,p.y);
    vec3 rock=mix(vec3(.023,.022,.032),vec3(.18,.14,.12),smoothstep(-.42,.46,seam));
    vec3 a=mix(rock,vec3(.86,.93,1.),snow);
    vec3 bump=(g.yzw*.33+b.yzw*.33*fine)*mix(1.,.18,snow);
    vec3 m=normalize(n-bump+n*dot(n,bump));
    float ao=(.38+.62*n.y)*(.74+.26*smoothstep(-.36,.27,seam));
    float low=1.-smoothstep(.08,.34,s.y);
    vec3 sunCol=mix(vec3(3.6,1.99,.94),vec3(5.,1.18,.36),low);
    float l=max(dot(m,s),0.);
    vec3 light=sunCol*vis*l+ao*vec3(.087,.164,.315);
    vec3 lit=a*light;
    // Confine the inversion to low ground. Sample along the view segment.
    float tau=.00145*t;
    for(int i=0;i<8;i++){
        vec3 w=p+v*t*(float(i)+.5)/8.;
        float h=w.y+3.*fbm(w.xz*.085,4);
        tau+=.011*t*exp(-max(0.,h-5.)*.46);
    }
    vec3 fog=mix(vec3(.285,.365,.485),vec3(1.34,.65,.31),pow(max(dot(-v,s),0.),3.));
    return mix(lit,fog,1.-exp(-tau));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float phase=iTime*2.0943951;
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 eye=vec3(31.+4.*sin(phase),14.2+.67*cos(phase),-12.+2.7*cos(phase));
    vec3 f=normalize(vec3(10.,15.4,23.)-eye);
    vec3 r=normalize(cross(f,vec3(0,1,0)));
    vec3 ray=normalize(2.85*f+uv.x*r+uv.y*cross(r,f));
    vec3 sun=normalize(vec3(.92,.21+.095*sin(phase),.52+.27*cos(phase)));
    float pixel=2./(2.85*iResolution.y);
    float t=traceLand(eye,ray,pixel);
    vec3 col=sky(ray,sun);
    if(t<155.){
        vec3 p=eye+t*ray;
        vec3 n=surface(p,t*pixel);
        col=mix(shade(p,n,sun,-ray,t,t*pixel),col,smoothstep(82.,150.,t));
    }
    fragColor=vec4(linearToSrgb(tonemapACES(col*1.15)),1.);
}
