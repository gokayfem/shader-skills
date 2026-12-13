// NEW BASELINE — vary the cutting plane, hold wall width fixed.
float bowl(vec3 p) {
    float h = -0.12 + 0.32*cos(6.2831853*iTime/3.0);
    return sdCutHollowSphere(p,1.0,h,0.065);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=vec3(0.0,-0.6,-0.8);
    vec3 p=-3.0*rd+1.42*vec3(uv.x,0.8*uv.y,-0.6*uv.y)-vec3(0,0.23,0);
    vec3 col=vec3(0.035,0.055,0.08);
    for(int i=0;i<96;i++){
        float d=bowl(p);
        if(d<0.0002){
            vec2 e=vec2(0.0002,0);
            vec3 n=normalize(vec3(bowl(p+e.xyy),bowl(p+e.yxy),bowl(p+e.yyx))-d);
            col=vec3(0.12,0.61,0.68)*(0.17+max(dot(n,normalize(vec3(-1,2,1))),0.0));
            break;
        }
        p+=rd*d;
        if(p.z < -1.2) break;
    }
    fragColor=vec4(linearToSrgb(col),1);
}
