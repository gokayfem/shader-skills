// New baseline | A convex wax wafer, thin at the edge.
// @render time=0.25
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase=6.2831853*fract(iTime/3.0);
    vec3 l=normalize(vec3(0.67*sin(phase),0.19*cos(phase),-1.0));
    vec3 n=normalize(vec3(p,0.7));
    float thickness=clamp(1.0-dot(p,p)/0.64,0.0,1.0);
    float through=translucency(n,vec3(0,0,1),l,0.38,5.0,thickness);
    vec3 wax=vec3(1.0,0.27,0.045)*(0.055+1.25*through);
    vec3 col=mix(wax,vec3(0.016,0.025,0.034),smoothstep(0.798,0.802,length(p)));
    fragColor=vec4(linearToSrgb(tonemapAgX(col)),1.0);
}
