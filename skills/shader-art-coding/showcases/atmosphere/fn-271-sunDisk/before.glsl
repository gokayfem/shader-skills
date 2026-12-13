// New baseline — a slow pointing sweep across a neutral field.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float phase = 6.2831853 * fract(iTime / 3.0);
    float focal = 16.0;
    vec3 rd = normalize(vec3(uv, focal));
    vec3 sunDir = normalize(vec3(0.42 * sin(phase), 0.08 * cos(phase), focal));
    float pixelAngle = 2.0 / (iResolution.y * focal);
    vec3 shape = sunDisk(rd, sunDir, 0.036, pixelAngle);
    vec3 light = vec3(0.08,0.13,0.23) + 16.0 * vec3(1.0,0.74,0.49) * shape;
    fragColor = vec4(linearToSrgb(light / 18.0), 1.0);
}
