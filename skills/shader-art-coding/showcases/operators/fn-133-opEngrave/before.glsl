// New baseline — section through a V cut. The depth cycles over three seconds.
float section(vec3 p) {
    float a = sdRoundBox(p, vec3(1.28,0.73,0.36),0.035);
    float b = p.x - 0.25*sin(3.0*p.y);
    float r = 0.18 + 0.10*cos(6.2831853*iTime/3.0);
    return opEngrave(a,b,r);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=normalize(vec3(-0.38,1.0,-0.68));
    vec3 right=normalize(cross(rd,vec3(0,0,1)));
    vec3 p=uv.x*right+uv.y*cross(right,rd)-3.0*rd;
    vec3 col=vec3(0.085,0.11,0.15);
    for(int i=0;i<100;i++){
        float d=section(p);
        if(d<0.0002){
            vec2 e=vec2(0.002,0);
            vec3 n=normalize(vec3(section(p+e.xyy)-section(p-e.xyy),
                section(p+e.yxy)-section(p-e.yxy),section(p+e.yyx)-section(p-e.yyx)));
            col=vec3(0.21,0.61,0.74)*(0.22+0.78*max(dot(n,normalize(vec3(-1,-0.35,1))),0.0));
            break;
        }
        p+=rd*d*0.72;
    }
    fragColor=vec4(linearToSrgb(col),1);
}
