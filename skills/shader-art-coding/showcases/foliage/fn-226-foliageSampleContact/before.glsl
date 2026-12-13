// New baseline — a travelling pressure pad on a comb of grass.
// Procedural backing for the 32-square ring. Set to 0 for a real RGBA field.
#define GENERATED_FIELD 1
#define PAD (vec2(.84,.30)*sin(6.2831853*fract(iTime/3.)))
#define DELTA(P) ((mod(vec2(P)+16.,32.)-15.5)*.08-PAD)
#if GENERATED_FIELD
#define texelFetch(F,P,L) vec4(vec3(DELTA(P),1.)*(1.-smoothstep(.1,.59,length(DELTA(P)))),0.)
#endif
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec2 root=(floor(p/.08)+.5)*.08;
    vec3 field=foliageSampleContact(iChannel0,p,ivec2(-16),.08,ivec2(32));
    vec3 grass=foliageSampleContact(iChannel0,root,ivec2(-16),.08,ivec2(32));
    vec2 blade=vec2(0.,.029)*(1.-grass.z)+.19*grass.xy;
    vec2 q=p-root;
    float t=clamp(dot(q,blade)/max(.000001,dot(blade,blade)),0.,1.);
    float d=length(q-t*blade);
    vec3 col=mix(vec3(.034,.124,.125),vec3(.83,.34,.1),field.z);
    col=mix(col,vec3(.75,1.,.68),1.-smoothstep(.004,.009,d));
    fragColor=vec4(col,1.);
}
