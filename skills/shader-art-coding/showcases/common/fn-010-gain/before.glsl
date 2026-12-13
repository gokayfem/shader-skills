// New baseline • contrast ramp and transfer curve
// @render time=1.4
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = fragCoord / iResolution.xy;
    float k = exp2(-1.5*cos(6.2831853*(iTime/3.0+0.06)));
    float y = gain(p.x, k);
    float w = 1.5/iResolution.y;
    vec3 c = mix(vec3(.06,.09,.14),vec3(.26,.46,.52),y);
    if (p.y<.16) c = vec3(y);
    else {
        float d = abs((p.y-.19)/.78-y);
        c = mix(c,vec3(1.,.77,.28),1.-smoothstep(w,2.*w,d));
        c += .15*(1.-smoothstep(0.,w,abs(p.x-.5)));
    }
    fragColor = vec4(c,1.);
}
