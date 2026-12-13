// New baseline — one breathing ellipsoid. All three semi-axes are independent.
// @render time=0.5
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float breath=.09*sin(6.2831853*mod(iTime,3.)/3.);
    vec3 r=vec3(1.12-breath,.68+breath,.68);
    vec3 p=vec3(rot2(.24)*uv,2.);
    vec3 col=vec3(.025,.037,.05);
    for(int i=0;i<96;i++){
        float d=sdEllipsoid(p,r);
        if(d<.0003){
            vec3 n=normalize(p/(r*r));
            float key=max(0.,dot(n,normalize(vec3(-.5,.7,.55))));
            col=vec3(.14,.53,.49)*(.09+key);
            break;
        }
        p.z-=.75*d;
        if(p.z<0.)break;
    }
    fragColor=vec4(linearToSrgb(col),1.);
}
