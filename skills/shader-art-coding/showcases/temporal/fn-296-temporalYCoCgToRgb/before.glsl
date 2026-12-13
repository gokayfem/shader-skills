// New baseline | Constant luminance, rotating Co and Cg
// @render time=0.25
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = 6.2831853 * fract(iTime / 3.0);
    vec2 axis = vec2(cos(a), sin(a));
    vec2 chroma = 0.54 * vec2(dot(axis, uv), dot(vec2(-axis.y,axis.x), uv));
    // The neutral center stays fixed. Fade the disc into a dark surround.
    vec3 rgb = temporalYCoCgToRgb(vec3(0.4, chroma));
    float disc = 1.0 - smoothstep(0.86, 0.86 + 2.0/iResolution.y, length(uv));
    fragColor = vec4(linearToSrgb(mix(vec3(0.012), rgb, disc)), 1.0);
}
