// New baseline | a single pliable reed. Local Z runs from root to tip.
vec2 pose;
float reed(vec3 p){
    vec3 q=foliageRestPoint(p,vec3(0),mat3(1),1.65,pose,0.0);
    float w=.19-.16*abs(q.z-.825);
    return max(abs(q.z-.825)-.825,length(vec2(q.x,max(abs(q.y)-w,0.0)))-.029)*.98;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase=6.2831853*fract(iTime/3.0);
    pose=vec2(.58*sin(phase),1.15*sin(phase-.7));
    vec3 col=vec3(.035,.055,.07)+.02*uv.y;
    if(abs(uv.x)<.95){
        float k=foliageMarchScale(1.2,1.65,pose,0.0);
        vec3 p=vec3(.7,uv.x,uv.y+.825);
        for(int i=0;i<100;i++){
            float d=reed(p);
            if(d<.0004){
                vec2 e=vec2(.0003,0);
                vec3 n=normalize(vec3(reed(p+e.xyy),reed(p+e.yxy),reed(p+e.yyx))-d);
                col=vec3(.34,.73,.14)*(.17+.83*max(dot(n,normalize(vec3(.75,-.6,.45))),0.0));
                break;
            }
            p.x-=d*k;
            if(p.x<-.7)break;
        }
    }
    fragColor=vec4(linearToSrgb(col),1);
}
