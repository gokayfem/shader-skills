// New baseline. One spherical scoop in a block, variable fillet only.
float field(vec3 p){
    float a=sdRoundBox(p,vec3(1.12,.36,.79),.065);
    float b=length(p-vec3(0,.49,0))-.54;
    float k=.16-.145*cos(6.2831853*iTime/3.);
    return smoothSubtract(a,b,k);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 v=normalize(vec3(.36,.97,1)),x=normalize(cross(vec3(0,1,0),v));
    vec3 p=3.*v+1.14*(x*uv.x+cross(v,x)*uv.y);
    vec3 c=vec3(.055,.08,.12);
    for(int i=0;i<96;i++){
        float d=field(p);
        if(d<.0003){
            vec2 e=vec2(.0005,0);
            vec3 n=normalize(vec3(field(p+e.xyy),field(p+e.yxy),field(p+e.yyx))-d);
            vec3 l=normalize(vec3(-.7,1,.18));
            c=vec3(.16,.56,.61)*(.18+.78*max(dot(n,l),0.))+
              .42*pow(max(dot(n,normalize(v+l)),0.),40.);
            break;
        }
        p-=v*d;
        if(d>5.)break;
    }
    fragColor=vec4(linearToSrgb(c),1);
}
