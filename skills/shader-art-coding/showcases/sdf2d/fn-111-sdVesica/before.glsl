// New baseline — the bright intersection follows both construction circles.
// @render time=1.2
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float px=2.0/iResolution.y;
    float r=0.8, d=0.41+0.19*cos(6.2831853*iTime/3.0);
    float lens=sdVesica(p,r,d);
    float ring=abs(length(vec2(abs(p.x)-d,p.y))-r);
    vec3 c=mix(vec3(0.008,0.019,0.04),vec3(0.025,0.56,0.45),1.0-smoothstep(-px,px,lens));
    c=mix(c,vec3(0.95,0.82,0.52),1.0-smoothstep(0.5*px,1.6*px,ring));
    fragColor=vec4(linearToSrgb(c),1.0);
}
