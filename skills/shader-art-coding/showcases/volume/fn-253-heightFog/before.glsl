// New baseline — identical dark ridges seen through lifting ground mist.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(0.0,1.4,0.0), rd=normalize(vec3(uv.x,uv.y-0.25,4.0));
    vec3 air=vec3(0.67,0.82,0.94);
    vec3 col=air*(1.0-0.35*max(uv.y,0.0));
    float a=0.24+0.12*sin(6.2831853*iTime/3.0);
    for(int i=4;i>0;i--){
        float z=4.0*float(i), t=z/rd.z;
        vec3 p=ro+t*rd;
        float h=0.1*z+0.5*cos(p.x*1.4+z)+0.14*sin(4.0*p.x+z);
        if(p.y<h) col=mix(vec3(0.015,0.045,0.08),air,heightFog(ro,rd,t,a,1.7));
    }
    fragColor=vec4(linearToSrgb(col),1.0);
}
