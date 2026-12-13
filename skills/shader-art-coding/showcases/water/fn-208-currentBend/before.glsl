// New baseline — one flexible blade against its resting axis.
// @render time=0.75
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(fragCoord-.5*iResolution.xy)/iResolution.y;
    float px=1./iResolution.y;
    float h=clamp((p.y+.38)/.76,0.,1.);
    float phase=2.4+1.5*sin(6.2831853*iTime/3.);
    float x=p.x-currentBend(h,.30,phase);
    vec3 c=vec3(.045,.10,.15);
    c+=.15*(1.-smoothstep(0.,2.*px,abs(p.x)));
    float d=max(abs(x)-.034*(1.-h*h),abs(p.y)-.38);
    c=mix(c,mix(vec3(.05,.54,.5),vec3(.85,1.,.58),h),1.-smoothstep(-px,px,d));
    c=mix(c,vec3(.14,.25,.3),1.-smoothstep(-px,px,p.y+.38));
    fragColor=vec4(c,1.);
}
