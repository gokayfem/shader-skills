// New baseline — two glossy crossing rods
float joint(vec3 p){
 float a=sdCapsule(p,vec3(-1.1,-.35,0),vec3(1.1,.35,0),.23);
 float b=sdCapsule(p,vec3(-.35,.65,.18),vec3(.35,-.65,.18),.21);
 return sminCubic(a,b,.40+.33*sin(6.2831853*iTime/3.));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
 vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
 vec3 p=vec3(uv,1.),c=vec3(.025,.04,.065);
 for(int i=0;i<80;i++){
    float d=joint(p);
    if(d<.0002){
        vec2 e=vec2(.001,0);
        vec3 n=normalize(vec3(joint(p+e.xyy)-joint(p-e.xyy),joint(p+e.yxy)-joint(p-e.yxy),joint(p+e.yyx)-joint(p-e.yyx)));
        c=vec3(.03,.36,.46)*(.14+max(dot(n,normalize(vec3(-1,2,2))),0.));
        c+=vec3(.8)*pow(max(0.,dot(n,normalize(vec3(-1,2,4)))),48.);
        break;
    }
    p.z-=d;
    if(p.z<-.3)break;
 }
 fragColor=vec4(linearToSrgb(c),1);
}
