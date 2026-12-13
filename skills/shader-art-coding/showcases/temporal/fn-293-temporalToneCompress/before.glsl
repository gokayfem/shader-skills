// New baseline. Same moving HDR reflection twice.
// Above uses raw moments. Below uses max-channel compression.
vec3 strip(vec2 p,float a){
    float x=p.x-1.22*sin(a);
    float v=max(0.,1.-6.25*p.y*p.y);
    return v*(vec3(.03,.13,.2)+vec3(1.,.56,.16)*
        (80.*exp(-3400.*x*x)+.8*exp(-14.*x*x)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    bool bounded=p.y<0.;
    p.y=abs(p.y)-.5;
    float t=6.2831853*fract(iTime/3.);
    vec3 mean=vec3(0.),sq=mean;
    for(int i=-3;i<=3;i++){
        vec3 c=strip(p+vec2(.022*float(i),0.),t);
        if(bounded)c=temporalToneCompress(c);
        mean+=c/7.;sq+=c*c/7.;
    }
    vec3 h=strip(p,t-.058);
    if(bounded)h=temporalToneCompress(h);
    h=temporalClipVariance(h,mean,sqrt(max(vec3(0.),sq-mean*mean)),1.);
    if(bounded)h=temporalToneExpand(h);
    vec3 rgb=mix(strip(p,t),h,.68);
    fragColor=vec4(linearToSrgb(rgb/(1.+rgb)),1.);
}
