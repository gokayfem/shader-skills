// New baseline | Left: midpoint samples. Right: one IGN offset per ray.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float offset = interleavedGradientNoise(floor(fragCoord));
    if (uv.x < 0.0) offset = 0.5;
    float t = 6.2831853 * fract(iTime / 3.0);
    float depth = 0.5 + 0.26 * uv.y + 0.1 * sin(5.0 * abs(uv.x) + t);
    float light = 0.0;
    for (int i = 0; i < 10; ++i) {
        float z = (float(i) + offset) / 10.0;
        float d = (z - depth) / 0.045;
        light += exp(-d*d) * exp(-2.0*z);
    }
    fragColor = vec4(linearToSrgb(light * vec3(0.08, 1.0, 0.74)), 1.0);
}
