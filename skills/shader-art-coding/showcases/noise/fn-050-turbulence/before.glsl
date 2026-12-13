// New baseline | Six octaves of folded gradient noise
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = 6.2831853 * fract(iTime / 3.0);
    float v = turbulence(2.4*p + 0.35*vec2(cos(a),sin(a)), 6);
    fragColor = vec4(vec3(v),1.0);
}
