// New baseline — one candidate per pixel through a moving density ramp.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase=6.2831853*fract(iTime/3.0);
    float sigmaT=clamp(1.1+p.x+0.32*sin(phase+4.0*p.y),0.0,2.4);
    int boundViolations=0;
    float weight=ratioTrackNullWeight(sigmaT,2.0,boundViolations);
    vec3 c=vec3(weight);
    if(boundViolations>0)c=vec3(1.0,0.0,0.3);
    fragColor=vec4(c,1.0);
}
