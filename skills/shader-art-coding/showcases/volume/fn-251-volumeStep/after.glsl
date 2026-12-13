// Chrysalis — a variable star behind an expanding bipolar outflow
// @render time=0.25
// @variant DEBUG_MODE=5
#define DEBUG_MODE 0 // 5 RGB opacity
const int SAMPLES = 288;
const float DUST = 1.0;
const float ECHO = 0.82;

float bell(float x) { return exp(-x*x); }
float turbulence(vec3 p) {
    const mat3 m = mat3(0.0,0.8,0.6,-0.8,0.36,-0.48,-0.6,-0.48,0.64);
    float sum = 0.0, weight = 1.0;
    for(int i=0;i<5;i++){
        sum += weight*(valueNoise(p)-0.5);
        p = m*p*2.09+7.1;
        weight *= 0.64;
    }
    return sum;
}
vec3 stars(vec2 p, float scale, float seed) {
    vec2 g = p * scale + seed;
    vec3 h = hash32(floor(g));
    vec2 d = (fract(g)-0.19-0.62*h.xy)/scale;
    float r = length(d);
    float b = pow(h.z,18.0);
    float w = max(0.0023,1.28/iResolution.y);
    b *= min(1.0,0.0025/w);
    return mix(vec3(0.44,0.68,1.0),vec3(1.0,0.67,0.36),h.x) *
        b * (bell(r/w)*1.5 + 0.026*bell(r/0.008));
}
float pulse(float phase) {
    float peak = 0.5+0.5*cos(phase);
    return 1.0+ECHO*(2.5*peak*peak*peak-0.7);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 q = mat2(0.979,-0.204,0.204,0.979)*uv*1.065;
    float t = 6.2831853*fract(iTime/3.0);
    vec3 L = vec3(0.0), T = vec3(1.0);
    float ds = 2.0/float(SAMPLES);
    float jitter = 0.3+0.4*hash12(fragCoord);
    for(int i=0;i<SAMPLES;i++){
        float z = (float(i)+jitter)*ds-1.0;
        vec3 p = vec3(q.x*0.966+z*0.259,q.y,z*0.966-q.x*0.259);
        float d = length(p);
        float x = abs(p.x);
        // Precession gently offsets successive ejections.
        p.y -= 0.095*p.x*sin(3.8*x+0.4);
        float r = length(p.yz);
        if(x>1.75 || r>0.86) continue;
        vec3 dir = p/max(d,0.08);
        float n = turbulence(p*5.1+3.1);
        float f = turbulence(dir*(5.0+6.0*smoothstep(0.1,0.55,d))+0.31*n+1.2*p);
        float knots = turbulence(p*23.0+0.52*f);
        // Flaring outer wall and a nested pair of closed shock fronts.
        float shape = 0.045+0.49*sin(1.68*x);
        float u = r/shape - 0.17*n - 0.18*f;
        float edge = bell((u-1.0)*(9.0+13.0*smoothstep(0.15,0.62,d)));
        float plume = bell((u-0.79)*3.8);
        float fall = 1.0-smoothstep(0.96,1.59,x+0.28*f+0.22*n);
        float front = length(vec2((x-0.57)*1.78,r*3.26))-0.16*n-0.12*f-0.044*knots;
        float arcs = bell((front-1.0)*24.0)+0.42*bell((front-0.84)*33.0);
        float density = exp(3.0*knots+2.0*f+1.4*n);
        float gas = (edge+0.1*plume)*density*fall;
        float dust = DUST*32.0*bell((p.x+0.068*n)/0.054)*bell((r-0.24)/0.15)*exp(3.6*n+1.6*knots);
        // Dense inclusions extinguish background filaments preferentially in blue.
        dust += DUST*54.0*plume*fall*smoothstep(0.32,0.95,knots-0.63*n-0.38*f);
        // Observer at negative z sees an excess light path of d + z.
        float wave = pulse(t-5.2*(d+z));
        vec3 light = mix(vec3(0.06,0.68,1.0),vec3(1.0,0.24,0.054),smoothstep(0.04,0.67,x+0.32*f+0.29*n));
        float shadow = smoothstep(-0.32,0.18,f+0.36*n);
        vec3 source = gas*light*(0.07+shadow*wave)*2.5;
        source += arcs*exp(2.2*knots-1.7*n)*vec3(0.025,0.5,0.98)*0.74*pulse(t-5.2*(d+z)-0.55);
        source += dust*vec3(0.0021,0.00061,0.00014)*wave;
        source /= 0.13+d*d;
        if(i==SAMPLES/2) {
            source += vec3(240.0)*pulse(t)*bell(length(q)/0.01)/ds;
        }
        volumeStep(L,T,gas*2.3+dust*vec3(0.56,0.93,1.4),source,ds);
    }
    vec3 sky = vec3(0.0008,0.0013,0.003)+stars(uv,10.0,11.0)+stars(uv,33.0,29.0)*0.12;
    vec3 col = L + T*sky;
    float rad = length(q);
    col += vec3(1.0,0.55,0.23)*pulse(t)*(2.3*bell(rad/0.031)+0.21*bell(rad/0.094)
        +1.65*bell(min(abs(uv.x),abs(uv.y))/0.0029)*bell(rad/0.17));
#if DEBUG_MODE == 5
    col = 1.0-T;
#endif
    fragColor = vec4(linearToSrgb(tonemapAgX(col))+ditherTPDF(fragCoord,0),1.0);
}
