// New baseline — an expanding inset contour on a unit hex grid.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y*2.2;
    float edge = hexEdgeDistance(hexGrid(p).xy);
    float px = 4.4/iResolution.y;
    float inset = 0.21 + 0.18*cos(6.2831853*iTime/3.0);
    vec3 col = mix(vec3(0.045,0.1,0.16),vec3(0.21,0.55,0.68),smoothstep(0.01,0.01+px,edge));
    col += vec3(0.7,0.4,0.28)*(1.0-smoothstep(0.009,0.009+px,abs(edge-inset)));
    fragColor = vec4(col,1.0);
}
