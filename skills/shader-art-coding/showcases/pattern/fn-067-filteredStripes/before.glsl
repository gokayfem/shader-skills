// New baseline • equal-width bands compressed from left to right.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float x = exp2(9.0 * uv.x) - fract(iTime / 3.0);
    float coverage = filteredStripes(x, fwidth(x));
    fragColor = vec4(vec3(coverage), 1.0);
}
