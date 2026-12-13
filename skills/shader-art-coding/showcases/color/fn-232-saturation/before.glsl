// New baseline — upper strip stays at s=1, lower strip cycles through grey to boosted.
// @render time=1.0
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec3 c = 0.48 + 0.29*cos(6.2831853*uv.x + vec3(0.0,2.1,4.2));
    float s = uv.y > 0.7 ? 1.0 : 0.75*(1.0-cos(6.2831853*iTime/3.0));
    fragColor = vec4(linearToSrgb(saturation(c,s)),1.0);
}
