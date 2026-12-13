// New baseline — diffuse transfer on a fluted tile.
// @render time=0.4
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec3 light=normalize(vec3(cos(t),sin(t),0.35));
    vec3 n=normalize(vec3(1.6*sin(14.0*p.x),p.y,1.0));
    vec4 transfer=shBasisL1(n)*vec4(3.141593,vec3(2.094395));
    float E=max(0.0,dot(transfer,shBasisL1(light)));
    vec3 c=vec3(0.014);
    if(abs(p.x)<1.35 && abs(p.y)<0.72) c=vec3(1.0,0.55,0.26)*E+0.035;
    fragColor=vec4(linearToSrgb(c),1.0);
}
