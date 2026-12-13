// New baseline — one exact signed distance, in image-height units of two.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float d = length(p) - (0.57 + 0.11 * cos(TAU * iTime / 3.0));
    fragColor = vec4(debugDistance(d), 1.0);
}
