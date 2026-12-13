// New baseline. A constant-density ellipsoidal cloud with analytic sun paths.
// @render time=0.25
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 radius = vec3(1.22,0.63,0.7);
    vec2 q = uv/radius.xy;
    float phase = 6.2831853 * fract(iTime/3.0);
    vec3 sun = normalize(vec3(cos(phase),0.45,sin(phase))) / radius;
    float z = sqrt(max(0.0,1.0-dot(q,q)));
    float ds = 2.0*z*radius.z/64.0;
    vec3 col = vec3(0.0), tr = vec3(1.0);
    const float sigma = 4.0;
    for(int i=0;i<64;i++) {
        vec3 p = vec3(q,z*(1.0-(float(i)+0.5)/32.0));
        float b = dot(p,sun), a = dot(sun,sun);
        float path = (sqrt(max(0.0,b*b+a*(1.0-dot(p,p))))-b)/a;
        float d = sigma*max(path,0.0);
        vec3 direct = vec3(2.1,1.5,0.9)*beerPowder(d);
        volumeStep(col,tr,vec3(sigma),sigma*(direct+vec3(0.08,0.13,0.22)),ds);
    }
    col += tr*vec3(0.016,0.037,0.08);
    fragColor = vec4(linearToSrgb(tonemapAgX(col)),1.0);
}
