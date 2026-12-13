// New baseline — three radiance ramps, common exposure sweep.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec3 primary = uv.y > 0.666667 ? vec3(0.,0.,1.) :
                   uv.y > 0.333333 ? vec3(1.) : vec3(1.,.24,.012);
    float stops = mix(-6.,5.,uv.x) + sin(6.2831853 * fract(iTime / 3.));
    vec3 hdr = primary * exp2(stops);
    vec3 mapped = tonemapACES(1.6 * hdr);
    fragColor = vec4(linearToSrgb(mapped) + ditherTPDF(fragCoord,0),1.);
}
