// New baseline • stable ID per filament, animated by a travelling breeze
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p = fragCoord / iResolution.xy;
    float row = 32.0*p.x;
    float r = uintToUnit(pcgHash(uint(floor(row))));
    float y = p.y - 0.1;
    float bend = y*y*sin(6.2831853*fract(iTime/3.0)+p.x*5.0);
    float d = abs(fract(row)-0.5-0.35*bend);
    float mask = (1.0-smoothstep(0.13,0.18,d))*smoothstep(-0.005,0.0,y)
               * (1.0-smoothstep(0.2+0.6*r,0.21+0.6*r,y));
    fragColor = vec4(mix(vec3(0.035,0.08,0.1),mix(vec3(0.0,0.65,0.7),vec3(1.0,0.74,0.25),r),mask),1.0);
}
