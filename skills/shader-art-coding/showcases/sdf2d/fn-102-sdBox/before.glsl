// New baseline — signed distance to an animated rectangle.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 b = vec2(0.82+0.28*sin(6.2831853*iTime/3.0),0.36);
    float d = sdBox(p,b);
    float aa = 1.0/iResolution.y;
    vec3 c = mix(vec3(0.06,0.12,0.17), vec3(0.08,0.72,0.63), 1.0-smoothstep(-aa,aa,d));
    c += 0.16*exp(-12.0*abs(d))*cos(90.0*d);
    fragColor = vec4(c,1.0);
}
