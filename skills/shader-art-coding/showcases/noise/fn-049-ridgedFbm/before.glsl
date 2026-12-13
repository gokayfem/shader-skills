// New baseline — grayscale ridges on a small circular camera path.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
    float phase = 6.2831853 * fract(iTime / 3.0);
    float h = ridgedFbm(4.0 * p + 0.16 * vec2(cos(phase), sin(phase)), 5);
    fragColor = vec4(vec3(h), 1.0);
}
