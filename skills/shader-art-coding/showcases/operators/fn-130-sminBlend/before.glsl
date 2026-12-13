// New baseline — two ink swatches. Left is a, right is b.
// @render time=1.2
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float gap=0.62+0.13*cos(6.2831853*fract(iTime/3.0));
    float a=length(p+vec2(gap,0.0))-0.62;
    float b=length(p-vec2(gap,0.0))-0.62;
    vec2 join=sminBlend(a,b,0.65);
    vec3 dye=mix(vec3(1.0,0.045,0.12),vec3(0.01,0.65,0.85),join.y);
    float px=1.0/iResolution.y;
    vec3 c=mix(dye,vec3(0.012,0.018,0.025),smoothstep(-px,px,join.x));
    fragColor=vec4(linearToSrgb(c),1.0);
}
