// New baseline — fixed hexagonal cross-section, breathing half-length.
float field(vec3 p){
    return sdHexPrism(p,vec2(0.68,0.83+0.21*sin(6.2831853*iTime/3.0)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 eye=normalize(vec3(1.7,-2.5,2.2));
    vec3 right=normalize(cross(vec3(0,0,1),eye));
    vec3 p=3.0*eye+1.52*(right*uv.x+cross(eye,right)*uv.y);
    vec3 c=vec3(0.044,0.062,0.088);
    for(int i=0;i<72;i++){
        float d=field(p);
        if(d<0.0002){
            vec2 e=vec2(0.001,0);
            vec3 n=normalize(vec3(field(p+e.xyy)-field(p-e.xyy),
                field(p+e.yxy)-field(p-e.yxy),field(p+e.yyx)-field(p-e.yyx)));
            c=vec3(0.94,0.24,0.055)*(0.19+max(0.0,dot(n,normalize(vec3(-0.4,-0.6,1)))));
            break;
        }
        if(d>5.0)break;
        p-=eye*d;
    }
    fragColor=vec4(linearToSrgb(c),1);
}
