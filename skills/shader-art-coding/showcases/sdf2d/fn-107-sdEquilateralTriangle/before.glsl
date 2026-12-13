// New baseline — zero contour, interior and a traveling offset.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float d = sdEquilateralTriangle(p+vec2(0.0,0.21),0.76);
    float aa = 1.5/iResolution.y;
    vec3 c = mix(vec3(0.02,0.34,0.37),vec3(0.008,0.02,0.04),smoothstep(-aa,aa,d));
    float offset = 0.29*cos(6.2831853*iTime/3.0);
    c += vec3(0.95,0.42,0.08)*(1.0-smoothstep(0.004,0.004+aa,abs(d-offset)));
    c += vec3(0.85)*(1.0-smoothstep(0.004,0.004+aa,abs(d)));
    fragColor=vec4(linearToSrgb(c),1.0);
}
