// New baseline — feature points, nearest IDs and the F2-F1 seam.
// @render time=1.2
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 4.0*(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float jitter = 0.42*(1.0-cos(6.2831853*iTime/3.0));
    vec4 v = voronoi(p, jitter);
    vec3 c = mix(vec3(.05,.3,.36), vec3(.35,.87,.73), hash12(v.zw));
    c *= (.98-.56*v.x)*smoothstep(.0,.065,v.y-v.x);
    c = mix(vec3(1.,.84,.43),c,smoothstep(.034,.052,v.x));
    fragColor = vec4(c,1.);
}
