

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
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
vec3 hash32(vec2 p) {
    ivec2 q = ivec2(floor(p));
    return uintToUnit(pcg3d(uvec3(q.x, q.y, 0x9E37u)));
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
    vec3 n=normalize(vec3(-10.0*grad,1.0));
    vec3 ink=mix(vec3(0.008,0.033,0.045),vec3(0.013,0.36,0.34),smoothstep(0.03,0.17,b));
    ink=mix(ink,vec3(0.98,0.49,0.16),smoothstep(0.17,0.30,b));
    ink=mix(ink,vec3(0.93,0.79,0.48),smoothstep(0.31,0.40,b));
    vec3 lamp=normalize(vec3(-0.65,0.55,0.48));
    vec3 color=ink*(0.38+1.15*max(dot(n,lamp),0.0))
              +0.45*pow(max(dot(n,normalize(lamp+vec3(0,0,1))),0.0),24.0);
    fragColor=vec4(linearToSrgb(tonemapNeutral(color)),1.0);
}
