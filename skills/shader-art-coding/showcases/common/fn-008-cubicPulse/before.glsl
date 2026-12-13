// New baseline • a travelling bump and its grayscale footprint.
// @render time=1.2
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float c = mix(-2.4, 2.4, fract(iTime / 3.0));
    float bump = cubicPulse(c, 0.56, p.x);
    float y = -0.25 + bump;
    float line = 1.0 - smoothstep(0.008, 0.018, abs(p.y - y));
    vec3 col = vec3(0.035, 0.065, 0.08);
    if (abs(p.y + 0.61) < 0.14) col += vec3(bump);
    fragColor = vec4(mix(col, vec3(0.65, 1.0, 0.32), line), 1.0);
}
