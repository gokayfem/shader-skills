// New baseline — scroll a 7 by 5 seed atlas through signed world space.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float a = 6.28318530718 * fract(iTime / 3.0);
    vec2 p = (fragCoord - 0.5*iResolution.xy)*9.0/iResolution.y + vec2(7.0*a/6.28318530718, sin(a));
    ivec2 cell = ivec2(floor(p));
    ivec2 slot = foliageToroidalTexel(cell, ivec2(7,5));
    vec2 q = fract(p)-0.5;
    vec3 col = vec3(0.06,0.09,0.13);
    vec3 ink = vec3(0.25+0.12*float(slot.x),0.25+0.16*float(slot.y),0.42);
    float aa = 9.0/iResolution.y;
    float r = length(q*vec2(1.4,1.0));
    col = mix(col, ink, 1.0-smoothstep(0.36-aa,0.36+aa,r));
    if(slot.x==0 && slot.y==0) col += vec3(0.95,0.6,0.2)*(1.0-smoothstep(0.03,0.03+aa,abs(r-0.43)));
    fragColor = vec4(col,1.0);
}
