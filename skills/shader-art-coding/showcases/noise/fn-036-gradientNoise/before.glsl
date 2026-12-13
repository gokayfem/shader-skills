// New baseline — one signed field, middle gray at every lattice point.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = TAU * fract(iTime / 3.0);
    vec2 p = 3.5 * uv + 0.55 * vec2(cos(a), sin(a));
    float n = gradientNoise(p);
    fragColor = vec4(vec3(0.5 + 0.7 * n), 1.0);
}
