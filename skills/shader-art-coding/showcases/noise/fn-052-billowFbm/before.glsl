// New baseline — raw billow height in display gray.
// @render time=0.0
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = 6.2831853 * fract(iTime / 3.0);
    vec2 p = 2.4 * uv + vec2(4.2, 7.1) + 0.16 * vec2(cos(a), sin(a));
    float height = billowFbm(p, 5);
    fragColor = vec4(vec3(height), 1.0);
}
