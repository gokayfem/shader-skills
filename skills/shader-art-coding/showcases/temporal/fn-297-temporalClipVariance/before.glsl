// New baseline — two moving vanes. Top retains stale color, bottom clips it.
// @render time=0.24
vec3 vane(vec2 p,float t){
    float dx=p.x-0.95*sin(t)-0.14*sin(5.0*p.y+t);
    float d=max(abs(dx)-0.09,abs(p.y)-0.31);
    return mix(vec3(0.007,0.02,0.034),vec3(1.0,0.46,0.07),fillAA(d,2.0/iResolution.y));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    bool clipIt=p.y<0.0;
    p.y=mod(p.y,1.0)-0.5;
    float t=6.2831853*fract(iTime/3.0);
    vec3 m=vec3(0),s=vec3(0);
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
        vec3 c=vane(p+vec2(x,y)*2.0/iResolution.y,t);
        m+=c/9.0;
        s+=c*c/9.0;
    }
    vec3 h=vane(p,t-0.26);
    vec3 clean=temporalClipVariance(h,m,sqrt(max(s-m*m,vec3(0))),1.0);
    fragColor=vec4(linearToSrgb(mix(vane(p,t),clipIt?clean:h,0.65)),1);
}
