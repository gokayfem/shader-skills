// New baseline — signed field, middle gray is zero.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase = 6.2831853*fract(iTime/3.0);
    vec2 p = 3.0*uv + 0.35*vec2(cos(phase),sin(phase));
    float field = fbm(p, 6);
    fragColor = vec4(vec3(0.5+0.5*field),1.0);
}
