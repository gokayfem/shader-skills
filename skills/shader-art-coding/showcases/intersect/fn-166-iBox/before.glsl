// New baseline — optical thickness of a rectangular filter.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a=0.55+0.32*sin(6.2831853*iTime/3.0);
    vec3 ro=vec3(4.0*sin(a),1.6,4.0*cos(a));
    vec3 f=normalize(-ro), r=normalize(cross(f,vec3(0,1,0)));
    vec3 rd=normalize(3.0*f+r*uv.x+cross(r,f)*uv.y);
    vec2 interval=iBox(ro,rd,vec3(1.4,0.81,0.56));
    vec3 color=vec3(0.93,0.95,1.0);
    if(interval.y>=0.0){
        float path=interval.y-max(0.0,interval.x);
        color*=exp(-path*vec3(0.16,1.1,2.5));
    }
    fragColor=vec4(linearToSrgb(color),1);
}
