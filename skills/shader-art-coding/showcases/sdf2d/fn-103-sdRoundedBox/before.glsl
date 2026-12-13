// New baseline — the top-right arc breathes independently.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t = 6.2831853*iTime/3.0;
    vec4 radii = vec4(0.35+0.25*sin(t),0.1,0.17,0.54);
    float d = sdRoundedBox(p,vec2(1.25,0.68),radii);
    float aa = 1.0/iResolution.y;
    vec3 c = mix(vec3(0.04,0.09,0.14),vec3(0.12,0.65,0.69),1.0-smoothstep(-aa,aa,d));
    c = mix(c,vec3(1.0,0.83,0.51),1.0-smoothstep(0.009-aa,0.009+aa,abs(d)));
    fragColor = vec4(c,1.0);
}
