// New baseline — half-aperture in radians, fixed major and tube radii.
vec2 map(vec3 p) {
    float a = 1.85 + 0.8*cos(6.2831853*iTime/3.0);
    return vec2(sdCappedTorus(p,vec2(sin(a),cos(a)),0.69,0.15),1.0);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(uv,2.0), rd=vec3(0,0,-1);
    vec3 hit=raymarch(ro,rd,0.0,3.0,1.0);
    vec3 c=vec3(0.018,0.03,0.055);
    if(hit.x>0.0){
        vec3 n=calcNormal(ro+rd*hit.x,0.001);
        c=vec3(0.98,0.24,0.04)*(0.15+max(0.0,dot(n,normalize(vec3(-1,2,2)))));
    }
    fragColor=vec4(linearToSrgb(c),1);
}
