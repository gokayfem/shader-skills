// New baseline — temporal coverage of an opacity ramp.
// Each enlarged square represents one logical pixel.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 pixel = floor(fragCoord / 5.0);
    int frame = int(floor(fract(iTime / 3.0) * 64.0));
    float threshold = interleavedGradientNoise(pixel, frame);
    float coverage = (pixel.x + 0.5) * 5.0 / iResolution.x;
    fragColor = vec4(vec3(1.0 - step(coverage, threshold)), 1.0);
}
