// New baseline — four lanes per cell. Continuous interpolation between six seeds.
// @render time=1.2
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = fragCoord * 18.0 / iResolution.y;
    float t = mod(iTime,3.0)*2.0;
    uvec2 cell = uvec2(p);
    vec4 a = uintToUnit(pcg4d(uvec4(cell,uint(t),1u)));
    vec4 b = uintToUnit(pcg4d(uvec4(cell,(uint(t)+1u)%6u,1u)));
    vec4 r = mix(a,b,smoothstep(0.0,1.0,fract(t)));
    float d = length(fract(p)-0.5-(r.xy-0.5)*0.5);
    float w = 10.0/iResolution.y;
    float radius = 0.06+0.17*r.z;
    vec3 ink = mix(vec3(0.1,0.7,0.95),vec3(1.0,0.6,0.1),r.w);
    fragColor = vec4(mix(ink,vec3(0.035,0.06,0.1),smoothstep(radius-w,radius+w,d)),1.0);
}
