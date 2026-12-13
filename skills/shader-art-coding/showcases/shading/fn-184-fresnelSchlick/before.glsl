// New baseline — water ridge under a moving skylight.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float t = 6.2831853 * fract(iTime / 3.0);
    float x = (p.y + 0.21*p.x) / 0.53;
    vec3 c = vec3(0.012,0.036,0.047);
    if(abs(x)<1.0){
        vec3 n = vec3(normalize(vec2(0.21,1.0))*x,sqrt(1.0-x*x));
        vec3 r = reflect(vec3(0,0,-1),n);
        vec3 sky = vec3(1.0,1.6,2.2) + 8.0*exp(-18.0*pow(abs(r.y-0.75*sin(t)),2.0));
        vec3 F = fresnelSchlick(n.z, vec3(0.02));
        c = mix(c,sky,F);
    }
    fragColor = vec4(linearToSrgb(c/(1.0+c)),1.0);
}
