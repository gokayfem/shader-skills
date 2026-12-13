// New baseline • move the cut through a fixed-radius sphere.
// @render time=0.0
float cap(vec3 p) {
    float h = 0.56*sin(6.2831853*iTime/3.0);
    p.y += h; // pin the disk to world y=0
    return sdCutSphere(p,1.0,h);
}
void mainImage(out vec4 color,in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(0,2.6,4), f=normalize(vec3(0,-2,-4));
    vec3 rd=normalize(f*3.1+vec3(uv.x,-f.z*uv.y,f.y*uv.y));
    float floorT=4.6/max(0.001,-rd.y);
    float t=0.0;
    vec3 p=ro;
    for(int i=0;i<90;i++){
        p=ro+rd*t;
        float d=cap(p);
        if(d<0.0003 || t>floorT)break;
        t+=d;
    }
    vec3 c=vec3(.18,.24,.29);
    if(cap(p)<.0003 && p.y>=0.0){
        vec2 e=vec2(.001,0);
        vec3 n=normalize(vec3(cap(p+e.xyy)-cap(p-e.xyy),cap(p+e.yxy)-cap(p-e.yxy),cap(p+e.yyx)-cap(p-e.yyx)));
        c=vec3(.05,.53,.68)*(.21+.9*max(dot(n,normalize(vec3(-1,1,.6))),0.0));
    }else{
        float r=length((ro+rd*(2.6/max(.001,-rd.y))).xz);
        c*=1.0-.83*exp(-3.0*max(0.,r-.85));
    }
    color=vec4(linearToSrgb(c),1);
}
