// New baseline — the darker the dye, the longer the ray inside.
// @render time=0.5
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float s=1.0+0.17*sin(6.2831853*iTime/3.0);
    vec3 radii=vec3(0.98*s,0.64/(s*s),0.72*s);
    vec3 ro=vec3(uv,2.0), rd=vec3(0,0,-1);
    vec2 hit=iEllipsoid(ro,rd,radii);
    vec3 col=vec3(0.87,0.95,1.0);
    if(hit.y>0.0){
        vec3 n=normalize((ro+hit.x*rd)/(radii*radii));
        col*=exp(-vec3(3.4,0.96,0.45)*(hit.y-hit.x));
        col+=0.6*pow(max(dot(n,normalize(vec3(-0.4,0.5,1))),0.0),64.0);
    }
    fragColor=vec4(linearToSrgb(col),1.0);
}
