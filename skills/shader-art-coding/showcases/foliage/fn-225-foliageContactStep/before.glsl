// New baseline — one traveling comb, fixed 1/20 second samples.
// @render time=1.55
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(.018,.045,.049);
    float tick=mod(iTime,3.)*20.;
    for(int j=-2;j<=1;j++)for(int i=-2;i<=2;i++){
        vec2 r=(floor(p/.16)+vec2(i,j)+.5)*.16;
        vec4 s=vec4(0.),last=s;
        for(int k=18;k>=0;k--){
            float t=mod(floor(tick)+1.-float(k),60.)/20.;
            float m=(1.-smoothstep(.04,.26,abs(r.x+2.2-1.47*t)))
                   *(1.-smoothstep(.18,.68,abs(r.y)));
            last=s;
            s=foliageContactStep(s,vec2(.19,-.10),m,m,.05,8.,4.,.22,2.);
        }
        vec3 bend=mix(last.xyz,s.xyz,fract(tick));
        vec2 v=vec2(.012,.131)+bend.xy;
        float u=clamp(dot(p-r,v)/dot(v,v),0.,1.);
        float d=length(p-r-u*v)-mix(.016,.003,u);
        c=mix(c,mix(vec3(.20,.76,.53),vec3(1.,.64,.15),bend.z)*(.55+.45*u),
              1.-smoothstep(-.002,.002,d));
    }
    fragColor=vec4(c,1.);
}
