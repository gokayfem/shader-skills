// New baseline — one sample per lane, each inside [0,1).
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = fragCoord / iResolution.xy;
    float lane = floor(16.0*p.y);
    uint h = pcgHash(uint(lane));
    if (lane == 0.0) h = 0u;
    if (lane == 15.0) h = 0xffffffffu;
    float u = uintToUnit(h);
    float x = (p.x-0.055)/0.89;
    float y = abs(fract(p.y*16.0)-0.5);
    float bar = (1.0-smoothstep(0.18,0.21,y))*step(0.0,x)*step(x,1.0);
    float scan = 0.5-0.5*cos(6.2831853*iTime/3.0);
    vec3 c = vec3(0.025,0.045,0.08)+bar*mix(vec3(0.09),vec3(0.04,0.55,0.62),step(x,u));
    c += vec3(1.0,0.64,0.22)*(1.0-smoothstep(0.20,0.25,length(vec2(26.0*(x-u),y))))
       *(0.7+0.3*exp(-50.0*(scan-u)*(scan-u)));
    fragColor = vec4(c,1.0);
}
