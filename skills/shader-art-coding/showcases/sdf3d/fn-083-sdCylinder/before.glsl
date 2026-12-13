// New baseline — hold the lower cap on the plane while varying half-height.
vec2 map(vec3 p){
    float h=.75+.29*sin(6.2831853*iTime/3.);
    float d=sdCylinder(p-vec3(0,h,0),h,.82);
    return d<p.y?vec2(d,1):vec2(p.y,0);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=normalize(vec3(uv.x,.866*uv.y-1.5,-.5*uv.y-2.598));
    vec3 eye=vec3(0,3.35,4.33);
    vec3 hit=raymarch(eye,rd,0.,40.,1.);
    vec3 p=eye+rd*hit.x,n=calcNormal(p,.002),l=normalize(vec3(-1,2,1));
    vec3 c=mix(vec3(.16,.22,.28),vec3(.77,.21,.055),hit.y);
    c*=.22+max(0.,dot(l,n))*softShadow(p+n*.004,l,.01,4.,10.);
    fragColor=vec4(linearToSrgb(c),1);
}
