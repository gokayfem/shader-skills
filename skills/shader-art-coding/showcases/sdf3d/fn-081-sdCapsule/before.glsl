// New baseline — a single pin with one moving endpoint
vec2 map(vec3 p){
    float t=6.2831853*fract(iTime/3.0);
    vec3 a=vec3(-0.82,-0.32,0.0);
    vec3 b=vec3(0.75,0.32+0.22*sin(t),0.25*cos(t));
    return vec2(sdCapsule(p,a,b,0.24),1.0);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 p=vec3((2.0*fragCoord-iResolution.xy)/iResolution.y,2.0);
    vec3 c=vec3(0.022,0.04,0.06);
    for(int i=0;i<64;i++){
        float d=map(p).x;
        if(d<0.0002){
            vec3 n=calcNormal(p,0.001);
            c=vec3(0.95,0.43,0.08)*(0.15+0.85*max(dot(n,normalize(vec3(-0.5,0.8,0.6))),0.0));
            break;
        }
        p.z-=d;
        if(p.z < -1.0) break;
    }
    fragColor=vec4(linearToSrgb(c),1.0);
}
