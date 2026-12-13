// New baseline — vary height while keeping the base disk fixed.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float h = 1.35 + 0.2*sin(6.2831853*iTime/3.0);
    float r = 0.68;
    vec3 rd = vec3(0.0,-0.28,-0.96);
    vec3 p = vec3(uv.x,0.65+0.96*uv.y,-0.28*uv.y)-3.0*rd;
    for(int i=0;i<80;i++){
        float d = sdCone(p,h,r);
        if(d<0.0002 || p.y<0.0) break;
        p += rd*d;
    }
    vec3 col = vec3(0.09,0.13,0.17);
    if(sdCone(p,h,r)<0.0002){
        vec2 e = vec2(0.0001,0.0);
        vec3 n = normalize(vec3(sdCone(p+e.xyy,h,r)-sdCone(p-e.xyy,h,r),
                                sdCone(p+e.yxy,h,r)-sdCone(p-e.yxy,h,r),
                                sdCone(p+e.yyx,h,r)-sdCone(p-e.yyx,h,r)));
        col = vec3(0.95,0.36,0.13)*(0.18+max(0.0,dot(n,normalize(vec3(-1,1,1)))));
    }
    fragColor = vec4(linearToSrgb(col),1.0);
}
