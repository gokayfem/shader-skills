// New baseline — local edge distance, center dots and ID-driven wave.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)*8.0/iResolution.y;
    vec4 h = hexGrid(p);
    float px = 8.0/iResolution.y;
    float pulse = 0.5 + 0.5*cos(2.0943951*iTime - length(h.zw*vec2(0.5,0.8660254)));
    vec3 tile = mix(vec3(0.03,0.19,0.27),vec3(0.32,0.89,0.72),pulse);
    tile += 0.48*(1.0-smoothstep(0.04-px,0.04+px,length(h.xy)));
    fragColor = vec4(mix(vec3(0.02,0.05,0.09),tile,smoothstep(0.018-px,0.018+px,hexEdgeDistance(h.xy))),1.);
}
