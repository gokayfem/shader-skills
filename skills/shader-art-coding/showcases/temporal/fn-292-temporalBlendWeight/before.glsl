// New baseline — moving signal, raw above and accumulated below.
// @render time=1.1
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=fract(iTime/3.0);
    float raw=0.0, history=0.0;
    for(int i=0;i<=32;i++){
        float s=max(0.0,t-float(32-i)/96.0);
        float x=-1.16*cos(6.2831853*s);
        raw=exp(-80.0*pow(length(vec2(p.x-x,abs(p.y)-0.45)),2.0));
        float alpha=temporalBlendWeight(float(i+1),0.115,i>0,s==0.0);
        history=mix(history,raw,alpha);
    }
    vec3 c=vec3(0.005,0.012,0.029)+vec3(0.012,0.04,0.055)*exp(-2000.0*abs(abs(p.y)-0.45)*abs(abs(p.y)-0.45));
    c+=vec3(0.31,0.95,0.78)*(p.y>0.0?raw:history);
    fragColor=vec4(linearToSrgb(c),1.0);
}
