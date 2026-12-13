// New baseline. A clear sky over a dark, level horizon.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 rd = normalize(vec3(uv.x, uv.y + 0.62, 1.65));
    float phase = 6.2831853 * fract(iTime / 3.0);
    vec3 sunDir = normalize(vec3(0.38, 0.22 + 0.21*cos(phase), 1.0));
    vec3 light = atmosphereSky(rd, sunDir, 0.002, 20.0);
    if (rd.y < 0.0) light = vec3(0.004);
    fragColor = vec4(linearToSrgb(tonemapAgX(light)) + ditherTPDF(fragCoord, 0), 1.0);
}
