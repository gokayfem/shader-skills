// New baseline – exact offset contours around a changing diamond.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float t = 6.2831853 * fract(iTime / 3.0);
    vec2 b = vec2(0.92 + 0.28 * sin(t), 0.64 + 0.12 * cos(t));
    float d = sdRhombus(p, b);
    float w = 1.35 / iResolution.y;
    vec3 c = mix(vec3(0.04,0.44,0.41),vec3(0.035,0.08,0.125),smoothstep(-w,w,d));
    c += 0.14 * exp(-3.0 * abs(d)) * cos(62.83185 * d);
    fragColor = vec4(mix(c,vec3(1.0,0.84,0.51),1.0-smoothstep(0.007-w,0.007+w,abs(d))),1.0);
}
