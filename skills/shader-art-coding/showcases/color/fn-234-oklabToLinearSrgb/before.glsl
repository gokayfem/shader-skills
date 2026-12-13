// New baseline • three constant-lightness hue strips
// @render time=0.5
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float row = floor(p.y*2.0+0.5);
    float h = p.x*1.8 + 6.2831853*fract(iTime/3.0);
    vec3 lab = vec3(0.68+0.13*row, 0.105*vec2(cos(h),sin(h)));
    vec3 rgb = oklabToLinearSrgb(lab);
    float edge = max(abs(p.x)-1.49,abs(p.y-0.5*row)-0.21);
    vec3 c = mix(rgb,vec3(0.012),smoothstep(-0.003,0.003,edge));
    fragColor = vec4(linearToSrgb(clamp(c/(1.0+c),0.0,1.0)),1.0);
}
