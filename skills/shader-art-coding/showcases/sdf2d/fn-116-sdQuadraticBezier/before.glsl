// New baseline — the middle handle pulls the strand through a straight line.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec2 A = vec2(-1.28,0.0), B = vec2(0.0,0.84*cos(6.2831853*iTime/3.0)), C = -A;
    float w = 1.0/iResolution.y;
    float d = sdQuadraticBezier(p,A,B,C);
    float guide = min(sdSegment(p,A,B),sdSegment(p,B,C));
    vec3 col = mix(vec3(0.045,0.077,0.13),vec3(0.29,0.44,0.56),1.0-smoothstep(0.003-w,0.003+w,guide));
    col = mix(col,vec3(0.35,0.91,1.0),1.0-smoothstep(0.019-w,0.019+w,d));
    float handle = min(length(p-B),min(length(p-A),length(p-C)));
    fragColor = vec4(mix(col,vec3(1.0,0.68,0.26),1.0-smoothstep(0.044-w,0.044+w,handle)),1.0);
}
