// New baseline — constant lower radius, variable cap, fixed equator.
// @render time=1.5
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    p.y+=.17;
    float ra=.55, rb=ra*(.60+.40*cos(6.2831853*iTime/3.0));
    float d=sdEgg(p,ra,rb);
    float w=1.5/iResolution.y;
    vec3 col=mix(vec3(.93,.68,.32),vec3(.045,.10,.14),smoothstep(-w,w,d));
    col=mix(col,vec3(1.),1.-smoothstep(w,2.*w,abs(d)));
    fragColor=vec4(col,1.);
}
