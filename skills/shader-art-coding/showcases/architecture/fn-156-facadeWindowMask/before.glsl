// New baseline — a receding wall, one opening per integer lattice point.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=fragCoord/iResolution.xy;
    float phase=6.2831853*fract(iTime/3.0);
    float depth=1.03-p.x;
    vec2 uv=vec2(11.0*p.x,6.0*(p.y-0.54))/depth;
    uv.x+=2.0*sin(phase);
    vec2 fill=vec2(0.62,0.73);
    float window=facadeWindowMask(uv,fill,fwidth(uv));
    fragColor=vec4(mix(vec3(0.06,0.12,0.18),vec3(1.0,0.8,0.48),window),1.0);
}
