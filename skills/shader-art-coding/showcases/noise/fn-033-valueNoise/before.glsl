// New baseline — a moving section through a 3D scalar field.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float phase = 6.2831853 * fract(iTime / 3.0);
    vec3 p = vec3(uv * 4.0, 1.5 * sin(phase));
    p.x += 0.65 * cos(phase);
    fragColor = vec4(vec3(valueNoise(p)), 1.0);
}
