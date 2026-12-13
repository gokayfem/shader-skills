// New baseline | contact comb
// @render time=0.4
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec2 brush=vec2(1.15*cos(t),0.18*sin(2.0*t));
    vec2 velocity=2.094395*vec2(-1.15*sin(t),0.36*cos(2.0*t));
    vec3 c=vec3(.018,.045,.08);
    for(int i=-9;i<=9;i++){
        vec2 tip=vec2(float(i)*.18,0.);
        float w=1.0-smoothstep(.08,.56,length(tip-brush));
        vec4 contact=vec4(vec2(0.,-.06*w),w,foliagePackVelocity(velocity*w,2.5));
        vec2 end=tip+contact.xy+.14*foliageUnpackVelocity(contact.a,2.5);
        float d=min(sdSegment(p,tip-vec2(0.,.85),end)-.009,length(p-end)-.04);
        c=mix(c,mix(vec3(.12,.62,.58),vec3(1.,.64,.15),contact.z),1.-smoothstep(-.004,.004,d));
    }
    c=mix(c,vec3(1.),1.-smoothstep(.006,.013,abs(length(p-brush)-.14)));
    fragColor=vec4(c,1.);
}
