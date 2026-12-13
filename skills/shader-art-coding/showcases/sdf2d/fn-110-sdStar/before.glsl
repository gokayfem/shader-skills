// New baseline — five points, fixed outer radius, variable valleys.
// Installed sdStar uses the angle divisor directly (see notes.md).
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float m = 2.85 - 0.85 * cos(6.28318530718 * fract(iTime / 3.0));
    float d = sdStar(p, 0.82, 5, m);
    float aa = 1.2 / iResolution.y;
    vec3 ink = mix(vec3(0.035,0.12,0.17), vec3(1.0,0.49,0.22),
                   1.0 - smoothstep(-aa,aa,d));
    fragColor = vec4(ink,1.0);
}
