// New baseline — one candidate per cell. Amber is real, slate is null.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=fragCoord/iResolution.y*36.;
    vec2 cell=floor(p);
    float phase=6.2831853*fract(iTime/3.);
    float sigmaT=clamp((cell.x+.5)/64.+.16*sin(phase+cell.y*.22),0.,1.);
    int events=0, violations=0;
    bool realHit=deltaTrackAccept(sigmaT,1.,hash12(cell),events,violations);
    vec3 c=realHit?vec3(1.,.64,.2):vec3(.19,.31,.4);
    if(events!=1 || violations!=0)c=vec3(1.,0.,1.);
    fragColor=vec4(mix(vec3(.03,.06,.09),c,1.-smoothstep(.30,.39,length(fract(p)-.5))),1.);
}
