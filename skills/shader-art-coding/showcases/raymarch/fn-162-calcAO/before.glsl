// New baseline — contact under a moving key. Ambient light only.
vec2 map(vec3 p) {
    float lift = 0.075*(1.0-cos(6.2831853*iTime/3.0));
    float key = sdRoundBox(p-vec3(0,0.1+lift,0),vec3(.48,.1,.19),.028);
    return vec2(min(p.y,key),float(key<p.y));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(.85,1.1,1.8);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(0,.12,0),0.),uv,4.);
    vec3 hit=raymarch(ro,rd,.1,8.,1.);
    vec3 p=ro+rd*hit.x;
    vec3 n=calcNormal(p,.0005);
    float ao=calcAO(p,n,.22);
    vec3 base=mix(vec3(.53,.58,.62),vec3(.84,.62,.34),hit.y);
    fragColor=vec4(linearToSrgb(base*(.48+.52*n.y)*ao),1.);
}
