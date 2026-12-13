// New baseline — five equal backlights behind increasing thicknesses.
// The left window is the unattenuated reference.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float pane = clamp(floor(p.x / 0.6 + 2.5), 0.0, 4.0);
    float sigmaT = 1.25 + 0.7 * sin(6.2831853 * iTime / 3.0);
    float thickness = 0.55 * pane;
    float T = slabTransmittance(sigmaT, thickness);
    vec2 d = abs(p - vec2((pane - 2.0) * 0.6, 0.0)) - vec2(0.272, 0.59);
    float window = 1.0 - smoothstep(-0.004, 0.004, max(d.x, d.y));
    vec3 light = mix(vec3(0.006, 0.01, 0.018), vec3(1.0, 0.69, 0.32) * T, window);
    fragColor = vec4(linearToSrgb(light), 1.0);
}
