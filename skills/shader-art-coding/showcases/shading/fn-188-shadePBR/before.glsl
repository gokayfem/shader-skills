// New baseline — two halves of a cambered material sample.
// Same linear pigment, dielectric on the left, metal on the right.
// Roughness increases from bottom to top.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase=6.2831853*fract(iTime/3.0);
    vec3 n=normalize(vec3(uv.x*.55,uv.y*.32,1.0));
    vec3 v=vec3(0,0,1);
    vec3 l=normalize(vec3(1.2*cos(phase),.3*sin(phase),1.0));
    vec3 albedo=vec3(.68,.32,.095);
    float roughness=.49+.31*uv.y;
    float metallic=step(0.0,uv.x);
    float shadow=smoothstep(.002,.012,abs(uv.x));
    vec3 radiance=shadePBR(n,v,l,albedo,roughness,metallic)*vec3(1.8,1.7,1.6)*shadow;
    fragColor=vec4(linearToSrgb(tonemapAgX(radiance)),1.0);
}
