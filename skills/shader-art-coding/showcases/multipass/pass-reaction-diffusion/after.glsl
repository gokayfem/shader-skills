

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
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
vec3 hash32(vec2 p) {
    ivec2 q = ivec2(floor(p));
    return uintToUnit(pcg3d(uvec3(q.x, q.y, 0x9E37u)));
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

// ---- shader-skills library: color ----
vec3 linearToSrgb(vec3 c) {
    c = max(c, 0.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

// ---- shader-skills library: tonemap ----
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

// ---- shader-skills library: post ----
vec3 ditherTPDF(vec2 fragCoord, int frame) {
    vec2 r = hash22(vec2(floor(fragCoord) + 7919.0 * float(frame % 1024)));
    return vec3((r.x + r.y - 1.0) / 255.0);
}

// ---- shader ----
// Review approximation, no feedback. A narrow band of Fourier modes
// represents the dominant wavelength. The left has a higher activation
// threshold (spots), the right develops branching ridges. Native uses RG.
vec3 colony(vec2 p,float t){
    float f=0.0;
    vec2 df=vec2(0);
    mat2 h=mat2(0);
    for(int i=0;i<32;i++){
        float j=float(i);
        vec3 a=hash32(vec2(j,37.0));
        float angle=(j+a.x)*0.098175;
        vec2 k=vec2(cos(angle),sin(angle))*(0.48+0.12*a.y);
        float phase=dot(k,p)+6.283185*a.z+0.62*sin(t+21.0*a.y);
        f+=cos(phase);
        df-=sin(phase)*k;
        h-=cos(phase)*outerProduct(k,k);
    }
    // Normalize front widths by local wave energy. Differentiate the
    // quotient as well so highlights follow neck formation continuously.
    f*=0.25;
    df*=0.25;
    h*=0.25;
    float e=inversesqrt(0.86+0.34*f*f+0.91*dot(df,df));
    float x=f*e-0.32+0.010*p.x;
    vec2 dx=e*df-f*e*e*e*(0.34*f*df+0.91*h*df)+vec2(0.009,0);
    float s=1.0/(1.0+exp(-3.85*x));
    return vec3(0.402*s,0.402*3.85*s*(1.0-s)*dx);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=fragCoord/iResolution.xy;
    float px=61.0/iResolution.y;
    vec2 p=(fragCoord-0.5*iResolution.xy)*px;
    float t=mod(iTime,3.0)*2.0943951;
    vec3 field=colony(p,t);
    float b=field.x;
    vec2 grad=field.yz;
    float shadowB=colony(p+vec2(-2.7,2.1),t).x;
    float pore=1.0-b*1.8;
    // Amber gel on a mineral bed. All lengths in simulation texels.
    vec3 key=normalize(vec3(-0.78,0.61,0.62));
    float cloud=valueNoise(p*0.19);
    mat2 rot=mat2(.8,.6,-.6,.8);
    vec3 grit=valueNoiseD(rot*p*1.25);
    vec3 dust=valueNoiseD(rot*rot*p*3.45);
    float fine=1.0-smoothstep(0.13,0.38,px);
    float sediment=mix(grit.x,dust.x,0.62*fine);
    float body=smoothstep(.115,.23,b);
    float foot=smoothstep(.012,.14,b);
    float crown=smoothstep(.24,.397,b);
    float occlusion=exp(-5.5*max(shadowB-b-.055,0.0));
    vec2 textureSlope=grit.yz*rot*.023+dust.yz*rot*rot*(.034*fine);
    vec3 n=normalize(vec3(-9.2*grad+textureSlope*(1.0-.8*foot),1.0));
    vec3 r=reflect(vec3(0,0,-1),n);
    float lit=max(dot(n,key),0.0);
    float pool=exp(-2.4*dot(uv-vec2(.32,.68),uv-vec2(.32,.68)));
    vec3 bed=mix(vec3(.003,.011,.022),vec3(.01,.14,.154),cloud*cloud);
    bed*=0.42+1.1*sediment+0.35*pore;
    vec3 lagoon=mix(bed,vec3(.009,.31,.24)*(.6+.9*sediment),foot);
    vec3 amber=mix(vec3(.83,.18,.023),vec3(1.0,.59,.18),crown);
    vec3 albedo=mix(lagoon,amber,body);
    vec3 col=albedo*(.06+.145*n.z+.07*cloud+1.48*lit*occlusion)*(.32+.96*pool);
    // Internal scatter, bright meniscus and suspended mineral flecks.
    float edge=exp(-abs(b-.185)*51.);
    col+=vec3(.023,.45,.37)*foot*(1.-body)*(.06+.23*occlusion);
    col+=vec3(1.,.53,.135)*edge*(.12+.82*lit);
    col+=vec3(.92,.24,.022)*body*(.036+.55*sediment*cloud);
    // Tiny gas inclusions. Keep each sphere inside its cell with space
    // for the AA footprint and fade populations below pixel resolution.
    vec2 cell=rot*p*.43+grad*.19;
    vec3 seed=hash32(floor(cell));
    vec2 delta=fract(cell)-mix(vec2(.32),vec2(.68),seed.xy);
    float radius=.036+.135*pow(seed.z,4.0);
    float aa=px*.26;
    float cover=(1.0-smoothstep(radius-aa,radius+aa,length(delta)))
                *smoothstep(.28,1.15,1.5*radius/px)*smoothstep(.34,.7,seed.z);
    vec2 xy=delta*rot/radius;
    vec3 sphere=normalize(vec3(xy,sqrt(max(.001,1.0-dot(xy,xy)))));
    float caustic=pow(max(dot(sphere,vec3(.38,-.48,.79)),0.0),7.0);
    float glint=pow(max(dot(sphere,vec3(-.38,.48,.79)),0.0),14.0);
    col=mix(col,col*(.28+1.7*caustic)+vec3(glint*1.4),cover*(.56-.36*foot+.68*body)*smoothstep(.25,.72,cloud));
    col+=vec3(1.,.75,.32)*smoothstep(.78,.98,sediment)*(.03+.28*body)*fine;
    // Softbox in reflection space and cyan grazing strip.
    vec3 axis=normalize(vec3(-.51,.54,.68));
    vec3 wide=normalize(cross(axis,vec3(0,0,1)));
    vec3 narrow=cross(wide,axis);
    vec2 q=vec2(dot(r,wide),dot(r,narrow));
    float box=exp(-3.6*q.x*q.x-45.*q.y*q.y)*smoothstep(.35,.75,dot(axis,r));
    float sheen=pow(max(dot(axis,r),0.),8.);
    float rim=pow(max(dot(r,normalize(vec3(.7,-.41,.18))),0.),26.);
    col+=(vec3(1.,.947,.82)*(3.25*box+.48*sheen)*occlusion*(.32+pool)
         +vec3(.31,.81,1.)*.83*rim)*(.008+.992*smoothstep(.06,.21,b));
    fragColor=vec4(linearToSrgb(tonemapNeutral(col))+ditherTPDF(fragCoord,0),1.);
}
