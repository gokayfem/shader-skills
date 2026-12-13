// New baseline • a sliding punch
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = length(p) - 0.78;
    float b = length(p - vec2(0.48 + 0.4*sin(6.2831853*iTime/3.0),0.1)) - 0.36;
    float cut = opSubtract(a,b);
    float px = 1.0/iResolution.y;
    fragColor = vec4(mix(vec3(.06,.13,.16),vec3(.63,.91,.52),1.0-smoothstep(-px,px,cut)),1.);
}
