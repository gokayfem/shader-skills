// New baseline — gray driving force and amber spring response at n=3.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase = TAU*(mod(iTime,3.0)/3.0-p.x/3.0);
    float drive = 0.34*cos(3.0*phase);
    float response = 0.34*foliageSpringHarmonic(phase,3.0);
    float px = 2.0/iResolution.y;
    vec3 c = vec3(0.04,0.08,0.12);
    c += 0.13*(1.0-smoothstep(0.0,2.0*px,min(abs(p.x),abs(p.y))));
    c = mix(c,vec3(0.6,0.7,0.78),1.0-smoothstep(0.002,0.002+px,abs(p.y-drive)/max(1.0,length(vec2(dFdx(drive)/px,1.0)))));
    vec3 gold = vec3(1.0,0.67,0.22);
    c = mix(c,gold,1.0-smoothstep(0.004,0.004+px,abs(p.y-response)/length(vec2(dFdx(response)/px,1.0))));
    float now = 0.34*foliageSpringHarmonic(TAU*mod(iTime,3.0)/3.0,3.0);
    c = mix(c,gold,1.0-smoothstep(0.025,0.025+px,length(p-vec2(0.0,now))));
    fragColor = vec4(c,1.0);
}
