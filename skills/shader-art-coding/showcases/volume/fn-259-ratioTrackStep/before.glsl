// New baseline. Each successive pane adds one null event to the light path.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 q = vec2((p.x+1.5)*2.0,p.y);
    float T=1.0;
    int events=0, violations=0;
    float density=0.34+0.18*sin(6.2831853*fract(iTime/3.0)+p.y*2.0);
    for(int i=0;i<6;i++){
        if(float(i)>q.x) break;
        ratioTrackStep(T,density,1.0,events,violations);
    }
    float mask=1.0-smoothstep(0.94,0.95,max(abs(fract(q.x)*2.0-1.0),abs(q.y)*1.6));
    vec3 col=vec3(0.008,0.013,0.021);
    if(events>0 && q.x<6.0) col+=vec3(0.98,0.48,0.13)*T*mask;
    if(violations>0) col=vec3(1,0,1);
    fragColor=vec4(linearToSrgb(col),1);
}
