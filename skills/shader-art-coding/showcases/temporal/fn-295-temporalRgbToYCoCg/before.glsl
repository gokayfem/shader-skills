// New baseline. Top: unbounded history. Bottom: YCoCg neighborhood clipping.
vec3 swatch(vec2 p,float t){
    float x=p.x-.78*sin(t)-.3*p.y;
    return mix(vec3(.01,.46,.58),vec3(.95,.09,.02),
               1.-smoothstep(.26,.27,abs(x)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    vec2 q=vec2(p.x,abs(p.y)-.5);
    vec3 current=swatch(q,t);
    vec3 old=temporalRgbToYCoCg(swatch(q,t-.23));
    vec3 a=temporalRgbToYCoCg(swatch(q-vec2(2./iResolution.y,0),t));
    vec3 b=temporalRgbToYCoCg(swatch(q+vec2(2./iResolution.y,0),t));
    if(p.y<0.) old=clamp(old,min(a,b),max(a,b));
    vec3 c=mix(current,temporalYCoCgToRgb(old),.6);
    fragColor=vec4(linearToSrgb(max(c,vec3(0.)))*smoothstep(.006,.01,abs(p.y)),1.);
}
