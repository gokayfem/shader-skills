// New baseline — one elliptical scale per rectangular cell.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 pitch=vec2(1.0,1.4);
    vec2 local=domRepeat(4.0*uv-pitch*fract(iTime/3.0),pitch);
    float d=length(local/vec2(0.41,0.6));
    float aa=16.0/iResolution.y;
    vec3 c=mix(vec3(0.23,0.82,0.87),vec3(0.035,0.09,0.16),smoothstep(1.0-aa,1.0+aa,d));
    fragColor=vec4(c,1.0);
}
