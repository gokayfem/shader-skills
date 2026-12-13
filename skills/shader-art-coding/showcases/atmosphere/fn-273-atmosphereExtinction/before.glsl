// New baseline — white light through a uniform column of air.
// The path grows from 0 to 120 km across the image.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float phase = 6.2831853 * fract(iTime / 3.0);
    vec3 density = vec3(1.0, 1.0 + 0.7*sin(phase), 0.0);
    vec3 transmission = exp(-120.0 * uv.x * atmosphereExtinction(density));
    fragColor = vec4(linearToSrgb(transmission), 1.0);
}
