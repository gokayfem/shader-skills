// New baseline | a rounded bar with a fixed central cross section.
// @render time=0.7
float bar(vec3 p){
    float k=2.4*sin(6.2831853*iTime/3.);
    float a=abs(k)*length(vec2(.34,.16));
    return sdRoundBox(domTwist(p,k),vec3(.34,1.25,.16),.045)
           /(.5*a+sqrt(1.+.25*a*a));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 p=vec3(rot2(1.12)*uv*1.14,2.);
    p.yz=rot2(.24)*p.yz;
    vec3 rd=vec3(0.,sin(.24),-cos(.24));
    vec3 col=vec3(.024,.037,.052);
    for(int i=0;i<128;i++){
        float d=bar(p);
        if(d<.0003){
            vec2 e=vec2(.0003,0.);
            vec3 n=normalize(vec3(bar(p+e.xyy),bar(p+e.yxy),bar(p+e.yyx))-d);
            col=vec3(.86,.24,.06)*(.13+max(0.,dot(n,normalize(vec3(-.6,.85,.45)))));
            break;
        }
        p+=rd*d;
        if(p.z< -1.)break;
    }
    fragColor=vec4(linearToSrgb(col),1.);
}
