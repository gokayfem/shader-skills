// New baseline — a striped beam, straight at t=0.
float beam(vec3 p) {
    float k = 0.58*sin(6.2831853*iTime/3.0);
    vec3 q = domBend(p,k);
    return sdRoundBox(q,vec3(1.32,.12,.22),.035)/(1.0+abs(k)*1.34);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=normalize(vec3(.16,-.31,-1));
    vec3 p=vec3(uv,0)-3.0*rd;
    vec3 c=vec3(.025,.043,.063);
    for(int i=0;i<90;i++){
        float d=beam(p);
        if(d<.0004){
            vec2 e=vec2(.0003,0);
            vec3 n=normalize(vec3(beam(p+e.xyy),beam(p+e.yxy),beam(p+e.yyx))-d);
            float x=domBend(p,.58*sin(6.2831853*iTime/3.)).x;
            c=mix(vec3(.1,.42,.55),vec3(.98,.66,.19),smoothstep(.86,.93,cos(26.*x)));
            c*=.24+.85*max(dot(n,normalize(vec3(-.4,1,.62))),0.);
            break;
        }
        p+=rd*d;
        if(p.z < -.3) break;
    }
    fragColor=vec4(linearToSrgb(c),1);
}
