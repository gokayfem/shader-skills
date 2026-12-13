// New baseline — vary half-aperture while keeping tangent legs and round caps.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = 1.57 + 0.28 * sin(6.2831853 * iTime / 3.0);
    float d = sdHorseshoe(p, vec2(sin(a),cos(a)), 0.56, 0.54, 0.115);
    float aa = 1.2 / iResolution.y;
    vec3 col = mix(vec3(0.04,0.09,0.14), vec3(1.0,0.46,0.19), 1.0-smoothstep(-aa,aa,d));
    fragColor = vec4(col,1.0);
}
