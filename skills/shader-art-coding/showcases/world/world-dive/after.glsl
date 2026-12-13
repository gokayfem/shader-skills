// Abyssal Garden, upward tracking shot. Single-image approximation of the WebGPU world.
// @render time=1.2
#define DEBUG_MODE 0

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
// Squared length.
float dot2(vec2 v) { return dot(v, v); }
float dot2(vec3 v) { return dot(v, v); }
// 2D rotation matrix. `rot2(a) * v` rotates v counter-clockwise by a radians. (cos, sin) is renormalized because GLSL ES leaves trig precision undefined: on SwiftShader and some mobile GPUs a raw cos/sin pair is far enough from unit length that rotations stop preserving distances.
mat2 rot2(float a) {
    vec2 cs = normalize(vec2(cos(a), sin(a)));
    return mat2(cs.x, cs.y, -cs.y, cs.x);
}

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
// Random vec3 in [0,1)^3 for an integer-valued 2D input.
vec3 hash32(vec2 p) {
    ivec2 q = ivec2(floor(p));
    return uintToUnit(pcg3d(uvec3(q.x, q.y, 0x9E37u)));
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
// Cellular (Worley/Voronoi) noise. Returns vec4(F1, F2, nearestCell.xy). F1 = distance to nearest feature point, F2 = second nearest. nearestCell is integer-valued, so hash it for per-cell randomness. jitter in [0,1] (0 = regular grid). Searches 3x3 cells. F2 can be slightly off at jitter 1.
vec4 voronoi(vec2 p, float jitter) {
    vec2 ip = floor(p), fp = fract(p);
    float f1 = 8.0, f2 = 8.0;
    vec2 nearest = vec2(0.0);
    for (int j = -1; j <= 1; j++)
    for (int i = -1; i <= 1; i++) {
        vec2 g = vec2(float(i), float(j));
        vec2 r = g + jitter * hash22(ip + g) - fp;
        float d = dot(r, r);
        if (d < f1) { f2 = f1; f1 = d; nearest = ip + g; }
        else if (d < f2) { f2 = d; }
    }
    return vec4(sqrt(f1), sqrt(f2), nearest);
}

// ---- shader-skills library: sdf3d ----
// Unsigned distance to a 3D quadratic Bezier curve A-B-C; subtract a radius for a tube. Solves the closest-point cubic analytically. Falls back to a segment when the curve is straight.
float sdQuadraticBezier(vec3 pos, vec3 A, vec3 B, vec3 C) {
    vec3 a = B - A;
    vec3 b = A - 2.0 * B + C;
    vec3 c = a * 2.0;
    vec3 d = A - pos;
    float bb = dot(b, b);
    if (bb < 1e-10) {
        vec3 pa = pos - A, ca = C - A;
        return length(pa - ca * clamp(dot(pa, ca) / dot(ca, ca), 0.0, 1.0));
    }
    float kk = 1.0 / bb;
    float kx = kk * dot(a, b);
    float ky = kk * (2.0 * dot(a, a) + dot(d, b)) / 3.0;
    float kz = kk * dot(d, a);
    float pp = ky - kx * kx;
    float q = kx * (2.0 * kx * kx - 3.0 * ky) + kz;
    float h = q * q + 4.0 * pp * pp * pp;
    float res;
    if (h >= 0.0) {
        h = sqrt(h);
        vec2 x = (vec2(h, -h) - q) / 2.0;
        vec2 uv = sign(x) * pow(abs(x), vec2(1.0 / 3.0));
        float t = clamp(uv.x + uv.y - kx, 0.0, 1.0);
        res = dot2(d + (c + b * t) * t);
    } else {
        float z = sqrt(-pp);
        float v = acos(clamp(q / (pp * z * 2.0), -1.0, 1.0)) / 3.0;
        float m = cos(v);
        float n = sin(v) * 1.7320508;
        vec2 t = clamp(vec2(m + m, -n - m) * z - kx, 0.0, 1.0);
        res = min(dot2(d + (c + b * t.x) * t.x), dot2(d + (c + b * t.y) * t.y));
    }
    return sqrt(res);
}

// ---- shader-skills library: sdf2d ----
// Unsigned distance to segment a-b. Subtract a width to get a stroke.
float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}
// Unsigned distance to a quadratic Bezier curve A-B-C. Solves the closest-point cubic analytically. Falls back to a segment when the curve degenerates to a line. Float error in the cubic solve is about 1e-4.
float sdQuadraticBezier(vec2 pos, vec2 A, vec2 B, vec2 C) {
    vec2 a = B - A;
    vec2 b = A - 2.0 * B + C;
    vec2 c = a * 2.0;
    vec2 d = A - pos;
    float bb = dot(b, b);
    if (bb < 1e-10) return sdSegment(pos, A, C);
    float kk = 1.0 / bb;
    float kx = kk * dot(a, b);
    float ky = kk * (2.0 * dot(a, a) + dot(d, b)) / 3.0;
    float kz = kk * dot(d, a);
    float pp = ky - kx * kx;
    float q = kx * (2.0 * kx * kx - 3.0 * ky) + kz;
    float h = q * q + 4.0 * pp * pp * pp;
    float res;
    if (h >= 0.0) {
        h = sqrt(h);
        vec2 x = (vec2(h, -h) - q) / 2.0;
        vec2 uv = sign(x) * pow(abs(x), vec2(1.0 / 3.0));
        float t = clamp(uv.x + uv.y - kx, 0.0, 1.0);
        res = dot2(d + (c + b * t) * t);
    } else {
        float z = sqrt(-pp);
        float v = acos(clamp(q / (pp * z * 2.0), -1.0, 1.0)) / 3.0;
        float m = cos(v);
        float n = sin(v) * 1.7320508;
        vec2 t = clamp(vec2(m + m, -n - m) * z - kx, 0.0, 1.0);
        res = min(dot2(d + (c + b * t.x) * t.x), dot2(d + (c + b * t.y) * t.y));
    }
    return sqrt(res);
}

// ---- shader-skills library: water ----
// Procedural caustic filaments on a receiving surface. Footprint is measured in input pattern units.
float causticLace(vec2 p, float time, float footprint) {
    vec2 q=p+0.22*vec2(sin(1.7*p.y+time),cos(1.3*p.x-0.7*time));
    float f=sin(2.9*q.x+q.y)+0.80*sin(2.6*q.y-1.2*q.x);
    float width=clamp(2.0*footprint,0.015,0.30);
    float line=1.0-smoothstep(0.055,0.055+width,abs(f));
    return mix(line,0.085,smoothstep(0.08,0.32,footprint));
}

// ---- shader-skills library: color ----
// Exact sRGB encode (OETF): linear -> display [0,1]. Apply exactly once, after tonemapping. pow(c, 1/2.2) is visibly wrong near black (0.001 encodes to 0.013 here vs 0.043 with 2.2).
vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

// ---- shader-skills library: tonemap ----
// Khronos PBR Neutral: leaves [0, ~0.76] almost untouched and compresses only highlights, preserving hue.
vec3 tonemapNeutral(vec3 c) {
    const float startCompression = 0.76;
    const float desaturation = 0.15;
    c = max(c, 0.0);
    float x = min(c.r, min(c.g, c.b));
    float offset = x < 0.08 ? x - 6.25 * x * x : 0.04;
    c -= offset;
    float peak = max(c.r, max(c.g, c.b));
    if (peak < startCompression) return c;
    const float d = 1.0 - startCompression;
    float newPeak = 1.0 - d * d / (peak + d - startCompression);
    c *= newPeak / peak;
    float g = 1.0 - 1.0 / (desaturation * (peak - newPeak) + 1.0);
    return mix(c, vec3(newPeak), g);
}

// ---- shader ----
float phase,px;
vec2 tide;

float bellD(float x){return exp(-x*x);}
float coverD(float d,float w){return 1.-smoothstep(-w,w,d);}
float swell(vec2 p){
 return .52*valueNoise(p+tide*.28)+.27*valueNoise(rot2(.73)*p*2.2-tide*.4)+.14*valueNoise(p*5.+tide.yx*.53)+.07*valueNoise(p*11.-tide);
}
float shafts(vec2 p){
 float a=(p.x-.64)/(1.58-p.y);
 vec2 u=vec2(a*13.,4.)+tide*.18;
 return .6*valueNoise(u)+.3*valueNoise(u*3.7-tide*.44)+.1*valueNoise(u*13.);
}
vec3 ocean(vec2 p){
 float r=length(p-vec2(.64,1.07));
 float b=shafts(p);
 vec2 q=vec2(p.x,2.4)/max(.33,p.y+.85);
 float h=swell(q*5.);
 float lace=swell(q*18.+4.*h);
 float glint=smoothstep(.44,.8,.54*h+.46*lace);
 b=pow(b,2.)*1.55;
 vec3 c=vec3(.001,.024,.064)+vec3(.009,.36,.53)*exp(-r*.88)*(.43+1.3*b);
 c+=vec3(.24,.88,.94)*exp(-r*2.)*(.2+2.*b);
 c+=smoothstep(-.18,1.,p.y)*vec3(.39,.81,.83)*(.08+2.4*glint)*exp(-r*1.24);
 c+=vec3(1.,.98,.76)*exp(-4.*r)*(1.4+glint*13.);
 c*=.46+.65*smoothstep(-1.,.86,p.y);
 return c;
}
// Each stem carries overlapping blade rows. Test adjacent rows to allow overhang.
vec3 kelp(vec3 c,vec2 p,float id,float root,float sc,float z){
 vec3 seed=hash32(vec2(id,47.));
 float y=(p.y+1.)/sc+seed.y*4.;
 float x=(p.x-root+(.34*seed.z-.19+.15*sign(root))*p.y+.057*sin(phase+seed.x*3.+p.y*1.8)+.053*sin(y*2.+seed.z*8.)+.11*sin(p.y*3.+id))/sc;
 float w=px/sc*(1.+1.45*z*z);
 if(abs(x)>.58)return c;
 vec3 fog=vec3(.003,.105,.16)*z*(.8+.63*p.y);
 c=mix(c,fog+vec3(.004,.017,.012),coverD(abs(x)-.019,w));
 float row=y*10.5;
 for(int j=-6;j<=1;j++){
  float k=floor(row)+float(j);
  vec3 h=hash32(vec2(id,k));
  float dir=mod(k,2.)*2.-1.;
  float l=.11+.39*h.x;
  float u=clamp(dir*x/l,0.,1.);
  float a=sin(phase+seed.x*4.-u*2.+y*.65);
  float curl=sin(u*5.+h.z*7.+phase);
  float v=(row-k-.43*h.z)/10.5-l*u*(.17+.59*h.y+.19*a)-.027*u*curl;
  float width=(.024+.047*h.z)*pow(max(0.,sin(3.14159*pow(u,.72))),.69);
  float edge=abs(v)-width;
  float face=.45+.4*sin(u*5.+phase+h.y*6.);
  vec3 leaf=mix(vec3(.004,.032,.026),vec3(.18,.24,.045),h.y*h.y)*(.35+face);
  width*=.67+.31*face+.09*sin(u*23.+h.z*18.+phase)+.04*sin(u*59.);
  edge=abs(v)-width;
  float rid=clamp(v/max(.001,width),-1.,1.);
  float rib=bellD(rid*10.);
  float light=pow(max(.0,face+.28*rid),4.);
  leaf*=.45+.29*rid+.17*sin(37.*u-abs(rid)*3.)+.55*rib+1.7*light;
  leaf+=vec3(.14,.22,.077)*light*smoothstep(.76,1.,abs(rid));

  leaf*=.14+2.2*shafts(p);
  leaf*=.28+1.3*smoothstep(-1.,1.,p.y);
  c=mix(c,mix(leaf,fog,z)+fog*.33,coverD(max(edge,max(-dir*x,dir*x-l)),w*1.3));
  float spark=bellD(length(vec2(x-dir*.043,v))/max(w,.009))*min(1.,.009/w);
  c+=step(.86,h.x)*spark*vec3(1.,.74,.14)*(.55+.45*a);
 }
 return c;
}
vec3 animal(vec3 c,vec2 p){
 float size=.915+.025*tide.x;
 vec2 q=rot2(-.39-.062*tide.y)*(p-vec2(.012+.089*tide.x,.036+.05*tide.y))/size;
 float w=px/size;
 // Oblique projection, then invert a quadratic approximation to the compressed span.
 q/=1.+.12*q.x+.085*q.y;
 float x=abs(q.x);
 float beat=phase-.52;
 float a=min(x,1.);
 float bend;
 float compression=sin(beat-1.32);
 float k=.115*compression*compression;
 x+=k*x*x*x*(1.+3.*k*x*x);
 a=min(x,1.);
 bend=.405*a*a*(.095+sin(beat-1.58*a+.91*q.y));

 float z=(q.y-bend)/.77;
 float lead=.52-.74*pow(a,1.35)+.07*bellD((a-.13)/.05)-.05*bellD(a/.05)-.08*pow(a,5.);
 float trail=-.48+.36*pow(a,.91)-.065*pow(a,3.)-.08*pow(a,5.);
 lead+=.009*bellD((a-.198)/.026);

 float d=max(x-1.,max(z-lead,trail-z));
 float s=clamp((-q.y-.29)/1.25,0.,1.);
 float tail=abs(q.x-.13*s*sin(phase-4.*s))-.015*(1.-s);
 c=mix(c,vec3(.008,.056,.086),coverD(max(tail,max(q.y+.29,-q.y-1.54)),w));
 vec2 lobe=vec2(x,q.y);
 float horn=sdQuadraticBezier(lobe,vec2(.121,.36),vec2(.19,.49),vec2(.094,.569))-.041+.029*smoothstep(.41,.61,q.y);
 vec3 lobeColor=vec3(.012,.053,.079);
 lobeColor+=vec3(.21,.36,.36)*bellD((horn+.013)/.009)*(.58+.42*sign(.126-x));

 c=mix(c,lobeColor,coverD(horn,w));
 // Coverage of the projected leading edge widens at steep wing slopes.
 float edgeWidth=w*(1.25+1.44*a*a);
 if(d>edgeWidth)return c;
 float u=clamp((z-trail)/max(.002,lead-trail),0.,1.);
 float grit=valueNoise(vec2(q.x,z)*35.);
 vec3 skin;
 float g;
 // Reconstruct the ventral relief from the chord ellipse and trunk.
 float arch=sqrt(max(.0001,4.*u*(1.-u)));
 float core=bellD(x/.223);
 float slope=.81*a*sin(beat-1.58*a+.91*q.y)-.64*a*a*cos(beat-1.58*a+.91*q.y);
 float dz=.27*(.22+core)*(2.*u-1.)/arch;
 float ridge=.051*sin(82.*x-12.*z+3.*grit)*smoothstep(.24,.64,x);
 vec3 n=normalize(vec3(sign(q.x)*(slope+ridge+3.5*x*core*arch),dz,1.));
 vec3 L=normalize(vec3(.75,.37,-.15));
 float diffuse=max(0.,dot(n,L));
 float rim=pow(max(0.,1.-n.z),2.)*smoothstep(.0,.09,arch);
 vec2 st=vec2(q.x,z);
 float grain=mix(valueNoise(st*131.),.5,smoothstep(.003,.01,w));
 float marble=.62*valueNoise(st*9.+grit*.19)+.38*valueNoise(st*23.);
 float freckle=1.-smoothstep(.10,.22,voronoi(st*18.,.95).x);
 float blotch=smoothstep(.55,.7,valueNoise(st*17.+grain*.135));
 float spots=(freckle*.57+blotch*.48)*(1.-smoothstep(-.14,.06,z));
 float bib=(1.-smoothstep(.21,.47,x-.21*z+.17*(marble-.5)+.067*(grit-.5)))*smoothstep(.025,.28,arch);
 vec3 ivory=vec3(.39,.58,.57)*(1.-.89*spots);
 skin=mix(vec3(.009,.031,.062)*(.47+marble),ivory,bib);
 skin*=.92+.09*grain+.12*grit;
 float ca=causticLace(st*3.+.21*marble+.14*tide,tide.x,2.*w);
 skin*=.25+.37*arch+.97*diffuse+.066*ca+.13*(marble-.5);
 skin+=vec3(.095,.33,.36)*(rim+.21*diffuse)*(.53+.94*a);
 skin+=vec3(.055,.19,.23)*pow(a,3.)*(.26+marble)*(.34+.66*u);
 float r=(x-.129)/.062;
 float row=(z-.08+.018*r*r)/.046;
 float slit=fract(row+.5)-.5;
 float band=(1.-smoothstep(.52,.98,abs(r)))*(1.-smoothstep(2.18,2.45,abs(row-2.)));
 g=band*bellD(slit/.162);
 skin*=1.+band*.37*bellD((slit+.23)/.12);
 float mouth=z-.456-.018*pow(min(1.,x/.12),2.);
 skin*=1.-.92*bellD(mouth/.021)*(1.-smoothstep(.081,.112,x));
 float eye=length(vec2(x-.194,z-.42));
 skin=mix(skin,vec3(.002,.009,.014),1.-smoothstep(.014,.025,eye));
 skin+=vec3(.46,.77,.79)*bellD(length(vec2(x-.197,z-.429))/.006);
 skin+=vec3(.21,.57,.61)*bellD(d/max(.007,edgeWidth))*smoothstep(.35,.93,u);
 #if DEBUG_MODE == 2
 return mix(c,n*.5+.5,coverD(d,edgeWidth));

#endif
 skin*=1.-.74*g;
 skin+=vec3(.006,.021,.036);
 return mix(c,skin,coverD(d,edgeWidth));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
 vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
 px=2./iResolution.y;
 phase=6.2831853*fract(iTime/3.);
 tide=vec2(cos(phase),sin(phase));
 vec3 c=ocean(p);
 for(int j=0;j<19;j++){
  float id=float(j);
  float side=mod(id,2.)*2.-1.;
  float z=1.-id/20.;
  float root=side*(.27+.83*hash12(vec2(id,2.))+1.06*(1.-z));
  c=kelp(c,p,id,root,.145+1.11*(1.-z)*(1.-z),z);
 }
 for(int j=0;j<75;j++){
  vec3 h=hash32(vec2(float(j),31.));
  vec2 f=p-vec2(.52+1.48*(h.x-.5)+.14*tide.x,-.56+.48*(h.y-.5)+.53*(h.x-.5)+.035*sin(phase+7.*h.x));
  float r=.012+.038*h.z*h.z;
  f=rot2(-.33-.13*sin(phase+5.*h.y)-.19*(h.z-.5))*f/r;
  f.y+=.12*sin(phase*3.+f.x*2.+h.y*7.)*max(0.,-f.x);
  float fish=min(length(f*vec2(1.,3.6))-1.,max(abs(f.y)-.67*max(-f.x-.69,0.),abs(f.x+1.06)-.31));
  c=mix(c,vec3(.006,.041,.070)+vec3(.14,.27,.3)*bellD((f.y-.11)*7.)*h.z*(.65+.35*sin(phase*2.+h.x*8.)),coverD(fish,px/r*1.5));
 }
 c=animal(c,p);
 c=kelp(c,p,27.,-1.71,1.37,.015);
 c=kelp(c,p,22.,1.89,1.58,.02);
 for(int j=0;j<3;j++){
  vec2 f=p*(9.+float(j)*9.)+.41*tide+float(j)*3.;
  vec3 h=hash32(floor(f));
  c+=vec3(.57,.88,.94)*step(.95,h.z)*exp(-180.*dot2(fract(f)-.25-.5*h.xy))*.23;
 }
 // Rising air beads. Wrap beyond the crop, one vertical traverse per cycle.
 for(int j=0;j<21;j++){
  vec3 h=hash32(vec2(98.,float(j)));
  float y=2.46*fract(h.y+iTime/3.)-1.23;
  float rad=.006+.033*h.z*h.z*h.z;
  vec2 b=(p-vec2((j<13?1.:-1.)*(.88+.37*h.x)+.055*sin(y*5.+h.z*6.),y))/rad;
  b.y*=1.14+.08*sin(phase*3.+h.y*19.);
  float rr=length(b);
  float aa=px/rad;
  float edge=coverD(rr-1.,aa);
  vec3 bead=c*(.71+.48*rr);
  bead+=vec3(.21,.53,.57)*bellD((rr-.88)/(.09+aa))*(.47+.45*b.y);
  bead+=vec3(1.,1.,.88)*bellD(length(b-vec2(.26,.72))/(.15+.23*aa));
  bead+=vec3(.24,.48,.56)*bellD(length(b-vec2(-.32,-.63))/.26);
  c=mix(c,bead,edge*.73);
 }
 float glare=exp(-length(p-vec2(.64,1.07))*2.9);
 c+=vec3(.51,.91,.86)*glare*(.17+.68*shafts(p));
 c*=1.-.48*smoothstep(.76,2.2,length(p));
 fragColor=vec4(linearToSrgb(tonemapNeutral(c)),1.);
}
