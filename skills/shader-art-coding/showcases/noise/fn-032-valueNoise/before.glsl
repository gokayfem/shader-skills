// New baseline — one octave, displayed directly as gray.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase = 6.2831853*fract(iTime/3.0);
    float gray = valueNoise(3.0*uv+0.35*vec2(cos(phase),sin(phase)));
    fragColor = vec4(vec3(gray),1.0);
}
