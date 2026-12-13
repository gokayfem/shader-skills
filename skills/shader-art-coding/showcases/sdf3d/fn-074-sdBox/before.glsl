// New baseline — one box. Its base stays on the floor as b.y changes.
vec2 map(vec3 p){
    vec3 b=vec3(1.15,0.64+0.22*sin(TAU*iTime/3.0),0.77);
    float d=sdBox(p-vec3(0,b.y,0),b);
    return d<p.y?vec2(d,1):vec2(p.y,0);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(3,3,4);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(0,.65,0),0.),uv,2.7);
    vec3 h=raymarch(ro,rd,0.,50.,1.);
    vec3 p=ro+rd*h.x,n=calcNormal(p,.002),l=normalize(vec3(-2,4,3));
    vec3 c=mix(vec3(.13,.18,.22),vec3(.92,.44,.13),h.y);
    c*=.24+max(0.,dot(l,n))*softShadow(p+.004*n,l,.01,6.,6.);
    fragColor=vec4(linearToSrgb(c),1.);
}
