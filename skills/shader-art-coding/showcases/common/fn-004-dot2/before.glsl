// New baseline — squared 3D distance to a pulsing source above a plane.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float phase = 6.2831853 * fract(iTime / 3.0);
    vec3 source = vec3(0.6 * sin(phase), 0.0, 0.35 + 0.2 * cos(phase));
    vec3 delta = source - vec3(uv, 0.0);
    float irradiance = 0.08 / dot2(delta);
    fragColor = vec4(linearToSrgb(vec3(0.55, 1.0, 0.12) * irradiance), 1.0);
}
