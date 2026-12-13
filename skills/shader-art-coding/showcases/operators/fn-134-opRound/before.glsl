// New baseline • fixed envelope, changing edge radius
// @render time=1.4
vec2 map(vec3 p){
    float r = .03 + .36*(1.0-cos(6.2831853*iTime/3.0));
    float d = sdCylinder(p, .85-r, .92-r);
    return vec2(opRound(d,r),1.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=normalize(vec3(0.,-.48,-1.));
    vec3 p=uv.x*vec3(1.5,0,0)+uv.y*1.5*cross(vec3(1,0,0),rd)-3.*rd;
    vec3 c=vec3(.03,.06,.09);
    for(int i=0;i<60;i++){
        float d=map(p).x;
        if(d<.0005){
            vec3 n=calcNormal(p,.001);
            c=vec3(.87,.53,.19)*(.16+max(dot(n,normalize(vec3(-.7,1,.4))),0.));
            break;
        }
        p+=rd*d;
        if(d>6.)break;
    }
    fragColor=vec4(linearToSrgb(c),1);
}
