// New baseline | offset a circular cut across a fixed disk.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float d = 0.51 + 0.27 * cos(6.2831853 * iTime / 3.0);
    float field = sdMoon(p, d, 0.78, 0.81);
    float aa = 1.0 / iResolution.y;
    float ink = 1.0 - smoothstep(-aa, aa, field);
    fragColor = vec4(mix(vec3(0.031, 0.059, 0.12), vec3(1.0, 0.85, 0.52), ink), 1.0);
}
