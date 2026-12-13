// New baseline — moving straight-edge penumbra, in display values.
// @render time=0.75
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float x = fragCoord.x / iResolution.x;
    float edge = 0.5 + 0.19 * cos(6.2831853 * iTime / 3.0);
    float mask = linearstep(edge - 0.24, edge + 0.24, x);
    fragColor = vec4(vec3(mask), 1.0);
}
