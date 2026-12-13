// New baseline | a sphere grows a straight waist. @render time=1.2
float waist;
vec2 map(vec3 p){
    vec4 e=opElongate(p,vec3(waist,0.,0.));
    return vec2(sdSphere(e.xyz,.36)+e.w,1.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    waist=.52*(1.-cos(6.2831853*fract(iTime/3.)));
    vec3 p=vec3(uv,2.);
    for(int i=0;i<64;i++){
        float d=map(p).x;
        if(d<.0002||p.z<0.)break;
        p.z-=d;
    }
    vec3 c=vec3(.022,.04,.06);
    if(p.z>=0.){
        vec4 e=opElongate(p,vec3(waist,0.,0.));
        vec3 n=normalize(sign(p)*e.xyz);
        vec3 paint=mix(vec3(.04,.52,.64),vec3(1.,.32,.06),step(waist,abs(p.x)));
        c=paint*(.14+max(0.,dot(n,normalize(vec3(-.5,.7,.6)))));
    }
    fragColor=vec4(linearToSrgb(c),1.);
}
