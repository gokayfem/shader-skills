// New baseline · five columns, three rows. The pulse stops at the last lamp.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)*3.6/iResolution.y;
    vec2 q = domRepeatLimited(p, vec2(1.0), vec2(2.0,1.0));
    vec2 id = p-q;
    float phase = fract(iTime/3.0 - (id.x+abs(id.y))/7.0 + 0.5)-0.5;
    float on = exp(-80.0*phase*phase);
    float mask = 1.0-smoothstep(0.34,0.34+3.6/iResolution.y,length(q));
    vec3 lamp = mix(vec3(0.20,0.41,0.46),vec3(1.0,0.76,0.25),on);
    fragColor = vec4(mix(vec3(0.045,0.09,0.12),lamp,mask),1.0);
}
