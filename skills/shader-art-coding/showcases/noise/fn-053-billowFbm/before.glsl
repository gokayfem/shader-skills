// New baseline — a moving section through the 3D scalar field.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = 6.2831853 * fract(iTime / 3.0);
    vec3 p = vec3(uv * 3.0 + vec2(0.24 * cos(a), 0.0), 1.7 + 0.24 * sin(a));
    float field = billowFbm(p, 5);
    fragColor = vec4(vec3(field), 1.0);
}
