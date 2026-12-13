// New baseline — upper stripe field admits all history, lower field checks IDs.
// @render time=0.25
vec4 stripe(float x,float t){
    float id=step(abs(x-.81*sin(t)),.19);
    return vec4(mix(vec3(.035,.09,.16),vec3(1.,.52,.12),id),id);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    vec4 a=stripe(p.x,t),b=stripe(p.x,t-.44);
    bool valid=temporalFeatureValid(a.a,b.a+.125);
    vec3 c=mix(a.rgb,b.rgb,(p.y>0.||valid)?.48:0.);
    fragColor=vec4(c*smoothstep(.004,.012,abs(p.y)),1.);
}
