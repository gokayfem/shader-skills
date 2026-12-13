// New baseline — a small parcel study. Roof color encodes style 0, 1, 2.
vec2 map(vec3 p){
    vec2 id=clamp(floor(p.xz/2.0+0.5),vec2(-3,-1),vec2(3,1));
    vec4 b=buildingProfile(id,vec2(0.8,3.5),vec2(0.45,0.85));
    float d=sdBox(p-vec3(id.x*2.0,b.x*0.5,id.y*2.0),vec3(b.y,b.x*0.5,b.z));
    return vec2(d,b.w);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase=6.2831853*fract(iTime/3.0);
    vec3 rd=normalize(vec3(-0.35,-0.62,-1.0));
    vec3 right=normalize(cross(rd,vec3(0,1,0)));
    vec3 p=vec3(0,1.3,0)+4.8*(uv.x*right+uv.y*cross(right,rd))-rd*12.0;
    vec3 c=vec3(0.1,0.14,0.18);
    for(int i=0;i<170;i++){
        vec2 hit=map(p);
        if(hit.x<0.001){
            vec3 n=calcNormal(p,0.001);
            vec3 roof=hit.y<0.5?vec3(0.9,0.35,0.15):hit.y<1.5?vec3(0.25,0.85,0.8):vec3(1,0.8,0.3);
            c=mix(vec3(0.7),roof,max(n.y,0.0))*(0.26+0.74*max(0.0,dot(n,normalize(vec3(cos(phase),1,sin(phase))))));
            break;
        }
        p+=rd*min(hit.x,0.15);
        if(p.y<0.0)break;
    }
    fragColor=vec4(linearToSrgb(c),1);
}
