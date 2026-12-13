// New baseline — fixed span and peak, changing shoulders.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float x = clamp(0.5 + p.x / 2.8, 0.0, 1.0);
    float k = 1.6 - 1.1 * cos(6.2831853 * iTime / 3.0);
    float width = 0.54 * parabola(x, k);
    float d = max(abs(p.y) - width, abs(p.x) - 1.4);
    float aa = max(fwidth(d), 0.001);
    vec3 col = mix(vec3(0.034,0.09,0.12), vec3(0.27,0.87,0.75),
                   1.0 - smoothstep(-0.5*aa,0.5*aa,d));
    fragColor = vec4(col,1.0);
}
