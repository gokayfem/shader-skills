// New baseline • unit squares on a receding plane
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float z = 4.0 / max(0.73 - uv.y, 0.005);
    vec2 p = vec2(uv.x * z, z - 2.0 * fract(iTime / 3.0));
    vec2 w = fwidth(p);
    float coverage = filteredChecker(p, w);
    fragColor = vec4(vec3(coverage), 1.0);
}
