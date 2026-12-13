// New baseline — each horizontal cell owns one pulse and one fixed tint.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float s=0.48;
    float id=domRepeatId(p.x,s);
    float x=p.x-id*s;
    float seed=hash12(vec2(id,17.0));
    float wave=0.5+0.5*cos(6.2831853*(iTime/3.0-id/7.0));
    float d=max(abs(x)-0.18,abs(p.y)-0.16-0.47*wave);
    vec3 tint=mix(vec3(1.0,0.28,0.08),vec3(1.0,0.85,0.42),seed);
    fragColor=vec4(mix(vec3(0.05,0.08,0.11),tint,1.0-smoothstep(0.0,2.0/iResolution.y,d)),1.0);
}
