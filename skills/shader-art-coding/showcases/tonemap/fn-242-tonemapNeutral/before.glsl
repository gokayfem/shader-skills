// New baseline — three pigment swatches under one traveling strip light.
// @render time=0.75
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float id = floor(p.x+0.5);
    vec3 pigment = id < -0.5 ? vec3(.64,.05,.09) :
                   id < 0.5 ? vec3(.68,.32,.04) : vec3(.04,.42,.44);
    float edge = max(abs(p.x-id)-.46,abs(p.y)-.64);
    float dx = p.x-.2*p.y-1.35*cos(6.2831853*iTime/3.0);
    vec3 lit = pigment*(1.0+7.0*exp(-22.0*dx*dx));
    vec3 hdr = mix(lit,vec3(.04,.05,.06),smoothstep(-.004,.004,edge));
    fragColor = vec4(linearToSrgb(tonemapNeutral(hdr)),1.0);
}
