// New baseline | symmetric round-ended arc, changing half-aperture
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = 1.75 - 0.95*cos(6.2831853*iTime/3.0);
    float d = sdArc(p, vec2(sin(a),cos(a)), 0.67, 0.102);
    float px = 1.0/iResolution.y;
    vec3 c = mix(vec3(0.025,0.06,0.11),vec3(0.2,0.94,0.82),1.0-smoothstep(-px,px,d));
    fragColor = vec4(c,1.0);
}
