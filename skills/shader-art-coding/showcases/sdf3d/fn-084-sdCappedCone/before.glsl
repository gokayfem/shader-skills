// New baseline. The top closes to a point once every three seconds.
// @render time=0.55
float shape(vec3 p){
    return sdCappedCone(p, .83, .94, .33+.33*cos(6.2831853*iTime/3.));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=normalize(vec3(0,-.42,-1));
    vec3 ro=-rd*4.+1.38*vec3(uv.x,-rd.z*uv.y,rd.y*uv.y);
    vec3 p=ro;
    vec3 col=vec3(.028,.047,.068);
    for(int i=0;i<90;i++){
        float d=shape(p);
        if(d<.0003){
            vec2 e=vec2(.0002,0);
            vec3 n=normalize(vec3(shape(p+e.xyy),shape(p+e.yxy),shape(p+e.yyx))-d);
            col=vec3(.14,.58,.64)*(.22+max(dot(n,normalize(vec3(-.7,1,.4))),0.));
            break;
        }
        p+=rd*d;
        if(length(p)>6.)break;
    }
    fragColor=vec4(linearToSrgb(col),1);
}
