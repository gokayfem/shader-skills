// New baseline — the shoulder of a rectangular bearing support.
// @render time=1.5
vec2 map(vec3 p){
    float base=sdRoundBox(p,vec3(1.5,.15,.79),.025);
    float post=sdRoundBox(p-vec3(0,.62,0),vec3(.44,.64,.24),.025);
    float r=.22-.2*cos(6.2831853*iTime/3.);
    float d=opChamferUnion(base,post,r);
    return vec2(d,step(d+.0001,min(base,post)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=normalize(vec3(-.45,-.55,-1.));
    vec3 rt=normalize(cross(rd,vec3(0,1,0)));
    vec3 p=vec3(0,.44,0)-4.*rd+1.32*(rt*uv.x+cross(rt,rd)*uv.y);
    vec3 col=vec3(.045,.065,.09);
    for(int i=0;i<96;i++){
        vec2 h=map(p);
        if(h.x<.0004){
            vec3 n=calcNormal(p,.001);
            col=mix(vec3(.34,.5,.65),vec3(1.,.42,.06),h.y)*(.22+.78*max(0.,dot(n,normalize(vec3(-.4,1,.6)))));
            break;
        }
        p+=rd*h.x*.7;
        if(h.x>6.)break;
    }
    fragColor=vec4(linearToSrgb(col),1);
}
