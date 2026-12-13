// New baseline — one field, from smooth to rough and back.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase = 6.2831853*fract(iTime/3.0);
    float persistence = 0.5 - 0.24*cos(phase);
    float h = fbm(3.0*p + 0.16*vec2(cos(phase),sin(phase)),6,2.01,persistence);
    fragColor = vec4(vec3(0.5+h),1.0);
}
