// New baseline — signed distance to a breathing parabolic segment.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    p.y += 0.52;
    float pulse = cos(6.2831853*iTime/3.0);
    float d = sdParabolaSegment(p, 1.15+0.15*pulse, 1.05-0.13*pulse);
    float aa = 2.0/iResolution.y;
    vec3 c = mix(vec3(0.05,0.62,0.73),vec3(0.04,0.09,0.16),smoothstep(-aa,aa,d));
    c *= 0.89+0.11*cos(62.83185*d);
    fragColor = vec4(mix(vec3(1.0),c,smoothstep(aa,2.0*aa,abs(d))),1.0);
}
