// New baseline — path length in a uniform absorbing block.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(2.1,1.4,4.0);
    vec3 f=normalize(-ro), r=normalize(cross(f,vec3(0,1,0)));
    vec3 rd=normalize(f*2.35+r*uv.x+cross(r,f)*uv.y);
    float tMax=5.0+1.4*cos(6.2831853*iTime/3.0);
    vec2 span=volumeBoxBounds(ro,rd,vec3(-1.35,-0.93,-1),vec3(1.35,0.93,1),tMax);
    vec3 light=vec3(0.86,0.93,1);
    if(span.x>=0.0) light*=exp(-vec3(2.1,0.7,0.25)*(span.y-span.x));
    fragColor=vec4(linearToSrgb(light),1);
}
