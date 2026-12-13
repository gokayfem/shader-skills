// New baseline — a bounded sheet. One slow thickness cycle.
// @render time=0.3
vec2 map(vec3 p){
    float t=0.063+0.024*sin(6.2831853*iTime/3.0);
    return vec2(max(sdGyroid(p,6.0,t),sdRoundBox(p,vec3(1.15,.74,.73),.08)),1.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=normalize(vec3(-.48,-.38,-1.));
    vec3 x=normalize(cross(rd,vec3(0,1,0)));
    vec3 p=1.5*(uv.x*x+uv.y*cross(x,rd))-rd*3.;
    vec3 col=vec3(.035,.052,.074);
    for(int i=0;i<145;i++){
        float d=map(p).x;
        if(d<.0006){
            vec2 e=vec2(.001,0);
            vec3 n=normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
            col=vec3(.29,.68,.72)*(.16+.84*max(0.,dot(n,normalize(vec3(.3,1,.5)))))*clamp(map(p+n*.13).x*10.,.21,1.);
            break;
        }
        p+=rd*d;
        if(d>5.)break;
    }
    fragColor=vec4(linearToSrgb(col),1.);
}
