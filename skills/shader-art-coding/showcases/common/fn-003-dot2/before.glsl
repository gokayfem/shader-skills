// New baseline — a breathing disk. Compare squared quantities throughout.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float r = 0.54 + 0.18 * cos(6.2831853 * fract(iTime / 3.0));
    float edge = 2.0 * r / iResolution.y;
    float disk = 1.0 - smoothstep(r*r-edge, r*r+edge, dot2(p));
    fragColor = vec4(mix(vec3(0.04,0.09,0.13),vec3(1.0,0.67,0.22),disk),1.0);
}
