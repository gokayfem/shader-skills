// New baseline • striped light panel above a planar mirror
void mainImage(out vec4 color, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase = 6.2831853*fract(iTime/3.0);
    vec3 ro = vec3(0.7*sin(phase),1.5,4.0);
    vec3 rd = normalize(vec3(uv.x-0.5*ro.x,uv.y-0.75,-2.0));
    vec3 p = ro-rd*(ro.z/rd.z);
    bool mirror = p.y < 0.0;
    vec3 c = vec3(0.025,0.045,0.08);
    if(mirror){
        vec3 h = ro-rd*(ro.y/rd.y);
        float travel = -h.z/rd.z; // reflected ray to z = 0
        vec3 imagePoint = temporalVirtualReflectionHit(ro,h,travel);
        p = vec3(imagePoint.x,-imagePoint.y,imagePoint.z);
        c = vec3(0.08,0.14,0.19)+0.035*cos(12.0*h.z);
    }
    p.x -= 0.48*cos(phase);
    if(abs(p.x)<0.85 && abs(p.y-0.85)<0.59){
        c = mix(vec3(0.1,0.82,1.0),vec3(1.0,0.48,0.09),step(0.92,p.y+0.36*p.x));
        if(mirror) c *= 0.52;
    }
    color = vec4(c,1.0);
}
