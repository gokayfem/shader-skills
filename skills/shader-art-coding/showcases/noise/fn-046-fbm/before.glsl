// New baseline — a moving slice through a 3D gradient field.
// A circle in xz returns to the initial point with matching velocity.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = 6.2831853 * fract(iTime / 3.0);
    vec3 p = vec3(uv * 3.0, 1.7) + 0.45 * vec3(cos(a), 0.0, sin(a));
    float f = fbm(p, 6, 2.02, 0.53);
    fragColor = vec4(vec3(clamp(0.5 + 1.65 * f, 0.0, 1.0)), 1.0);
}
