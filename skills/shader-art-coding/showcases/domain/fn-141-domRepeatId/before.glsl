// New baseline — three staggered racks of colored cards.
// @render time=0.5
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 s=vec3(1.0,0.85,2.0), col=vec3(0.02);
    for(int i=2;i>=0;i--){
        float z=float(i)*s.z;
        vec3 p=vec3(uv*(1.6+0.55*z)+vec2(0.34*z,0.16*z),z);
        vec3 id=domRepeatId(p,s);
        vec3 h=hash33(id);
        vec2 q=p.xy-id.xy*s.xy;
        q.y+=0.09*sin(6.2831853*(iTime/3.0+h.z));
        float d=max(abs(q.x)-0.32,abs(q.y)-0.24);
        col=mix(col,(0.25+0.75*h)/(1.0+z*0.65),1.0-smoothstep(-0.01,0.01,d));
    }
    fragColor=vec4(linearToSrgb(col),1.0);
}
