// New baseline — one circle, constant radius, varying half-width.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float px = 2.0 / iResolution.y;
    float d = length(uv) - 0.56;
    float hw = 0.035 + 0.032 * sin(6.2831853 * fract(iTime / 3.0));
    float coverage = strokeAA(d, hw, px);
    fragColor = vec4(mix(vec3(0.025,0.055,0.09), vec3(0.18,0.92,0.89), coverage),1.0);
}
