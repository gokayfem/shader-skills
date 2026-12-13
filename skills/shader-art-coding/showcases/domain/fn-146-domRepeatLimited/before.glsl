// New baseline | 5 x 3 x 3 finite array
vec2 map(vec3 p){
    vec3 q=domRepeatLimited(p,vec3(1.0),vec3(2,1,1));
    float x=round(p.x-q.x);
    float r=.31+.09*cos(6.2831853*fract(iTime/3.0)-x);
    return vec2(sdRoundBox(q,vec3(r),.05),x);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 eye=normalize(vec3(.55,.52,1));
    vec3 right=normalize(cross(vec3(0,1,0),eye));
    vec3 p=eye*6.0+2.65*(uv.x*right+uv.y*cross(eye,right));
    vec3 c=vec3(.035,.045,.06);
    for(int i=0;i<140;i++){
        vec2 h=map(p);
        if(h.x<.001){
            vec3 n=calcNormal(p,.002);
            c=mix(vec3(.04,.52,.66),vec3(1,.39,.08),.5+.24*h.y)
                *(.24+.8*max(0.,dot(n,normalize(vec3(-.3,1,.5)))));
            break;
        }
        p-=eye*min(.09,h.x);
    }
    fragColor=vec4(linearToSrgb(c),1);
}
