// New baseline | open frame, fixed outer size, breathing rail width
vec2 map(vec3 p) {
    float e = .085 + .035*cos(6.2831853*iTime/3.);
    return vec2(sdBoxFrame(p, vec3(1.12,.73,.62), e), 1.);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(2.7,2.,4.6), f=normalize(-ro);
    vec3 r=normalize(cross(f,vec3(0,1,0)));
    vec3 rd=normalize(3.95*f+uv.x*r+uv.y*cross(r,f));
    float t=3.7;
    vec3 c=vec3(.024,.043,.07);
    for(int i=0;i<100;i++){
        vec3 p=ro+t*rd;
        float d=map(p).x;
        if(d<.0004){
            vec2 h=vec2(.001,0);
            vec3 n=normalize(vec3(map(p+h.xyy).x,map(p+h.yxy).x,map(p+h.yyx).x)-d);
            c=vec3(.32,.74,.84)*(.55+dot(n,vec3(-.32,.45,.16)));
            break;
        }
        t+=d;
        if(t>7.5) break;
    }
    fragColor=vec4(linearToSrgb(c),1);
}
