// New baseline — asymmetric cells, stable IDs and a traveling pulse.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(fragCoord-0.5*iResolution.xy)*5.0/iResolution.y;
    vec2 s=vec2(1.0,0.7);
    vec2 id=domRepeatId(p,s);
    vec2 local=p-id*s;
    float wave=0.5+0.5*cos(dot(id,vec2(0.9,1.2))-6.2831853*fract(iTime/3.0));
    vec3 ink=mix(vec3(0.1,0.6,0.7),vec3(1.0,0.66,0.21),hash12(id));
    float edge=max(abs(local.x)-0.47,abs(local.y)-0.32);
    fragColor=vec4(mix(ink*(0.48+0.52*wave),vec3(0.04),smoothstep(-0.01,0.01,edge)),1.0);
}
