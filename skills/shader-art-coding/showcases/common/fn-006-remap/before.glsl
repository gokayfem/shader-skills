// New baseline — a signal on [-1,1] drives a much shorter stroke.
// @render time=0.4
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float wave=sin(6.2831853*mod(iTime,3.0)/3.0);
    vec3 col=vec3(.045,.085,.12);
    for(int i=0;i<2;i++){
        float span=i==0?1.0:.42;
        float x=i==0?wave:remap(wave,-1.0,1.0,-.42,.42);
        vec2 q=p-vec2(0.,i==0?.28:-.28);
        float aa=2./iResolution.y;
        float rail=length(vec2(max(0.,abs(q.x)-span),q.y));
        col=mix(col,vec3(.38,.49,.51),1.-smoothstep(.009,.009+aa,rail));
        col=mix(col,i==0?vec3(.36,.86,.83):vec3(1.,.68,.24),
                1.-smoothstep(.074,.074+aa,length(q-vec2(x,0.))));
    }
    fragColor=vec4(col,1.);
}
