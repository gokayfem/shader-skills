// New baseline — a moving wedge of light over a near-black staircase.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float x = floor(uv.x * 12.0) / 11.0;
    float beam = uv.x - (0.5 + 0.38 * sin(6.2831853 * iTime / 3.0));
    vec3 light = vec3(0.001 * exp2(9.0 * x));
    light += vec3(1.0, 0.23, 0.035) * exp(-55.0 * beam * beam) * smoothstep(0.25, 0.85, uv.y);
    vec3 mapped = light / (1.0 + light);
    fragColor = vec4(linearToSrgb(mapped), 1.0);
}
