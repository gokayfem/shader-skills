// New baseline — reveal the two coordinates of one sample per cell.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 9.0 * fragCoord / iResolution.y;
    uvec2 h = pcg3d(uvec3(uvec2(p), 17u)).xy;
    vec2 sampleXY = uintToUnit(h);
    float spread = 0.5 - 0.5*cos(6.2831853*fract(iTime/3.0));
    vec2 center = 0.5 + (sampleXY-0.5)*0.76*spread;
    vec2 q = fract(p);
    float px = 9.0/iResolution.y;
    float grid = 1.0-smoothstep(0.0,px,min(q.x,q.y));
    vec3 color = vec3(0.045,0.09,0.12)+0.14*grid;
    color = mix(color,vec3(1.0,0.58,0.19),1.0-smoothstep(0.088-px,0.088+px,length(q-center)));
    fragColor = vec4(color,1.0);
}
