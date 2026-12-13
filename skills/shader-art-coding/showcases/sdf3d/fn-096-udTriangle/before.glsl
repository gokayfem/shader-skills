// New baseline — a single rounded triangular plate.
// @render time=0.7
vec2 map(vec3 p){
    vec3 a=vec3(-1.12,-.59,0.), b=vec3(1.06,-.4,.2);
    vec3 c=vec3(.13,.78,.38*sin(6.2831853*iTime/3.));
    return vec2(udTriangle(p,a,b,c)-.055,1.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 p=vec3(uv,2.);
    vec3 col=vec3(.024,.039,.058);
    for(int i=0;i<64;i++){
        float d=map(p).x;
        if(d<.0003){
            vec3 n=calcNormal(p,.0002);
            col=vec3(.9,.19,.055)*(.16+max(0.,dot(n,normalize(vec3(-1.,2.,2.)))));
            break;
        }
        p.z-=d;
        if(p.z< -1.)break;
    }
    fragColor=vec4(linearToSrgb(col),1.);
}
