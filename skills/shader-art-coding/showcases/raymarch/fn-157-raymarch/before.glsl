// New baseline — an unlit match. Set DEBUG_MODE to 4 for step cost.
#define DEBUG_MODE 0
vec2 map(vec3 p) {
    float head = length(p - vec3(-0.73,0.,0.)) - 0.34;
    float stem = sdRoundBox(p-vec3(0.27,0.,0.),vec3(0.95,0.14,0.14),0.025);
    return head < stem ? vec2(head,1.) : vec2(stem,2.);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.*fragCoord-iResolution.xy)/iResolution.y;
    float angle = 0.28*sin(6.2831853*iTime/3.);
    vec3 ro = vec3(uv,3.);
    ro.yz = rot2(angle)*ro.yz;
    vec3 rd = vec3(0.,rot2(angle)*vec2(0.,-1.));
    vec3 hit = raymarch(ro,rd,0.,4.,1.);
    vec3 c = vec3(.025,.04,.06);
    if(hit.x >= 0.) {
        vec3 n = calcNormal(ro+rd*hit.x,.001);
        vec3 pigment = hit.y < 1.5 ? vec3(.65,.04,.02) : vec3(.9,.62,.32);
        c = pigment*(.12+max(dot(n,normalize(vec3(-1.,2.,2.))),0.));
    }
#if DEBUG_MODE == 4
    c = debugHeat(hit.z/64.);
#endif
    fragColor = vec4(linearToSrgb(c),1.);
}
