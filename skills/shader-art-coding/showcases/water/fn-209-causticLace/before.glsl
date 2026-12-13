// New baseline — sunlight on a flat blue receiving plane.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase = 6.2831853*fract(iTime/3.0);
    vec2 p = 3.0*uv + 0.12*vec2(cos(phase),sin(phase));
    float lace = causticLace(p,0.8*sin(phase),6.0/iResolution.y);
    vec3 light = vec3(0.013,0.12,0.16)+lace*vec3(0.48,0.84,0.82);
    fragColor = vec4(linearToSrgb(light),1.0);
}
