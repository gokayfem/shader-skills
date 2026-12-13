// New baseline. The raw ramp overshoots both ends of the color interval.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float x = 2.0 * uv.x - 0.5 + 0.28 * sin(TAU * fract(iTime / 3.0));
    float weight = saturate(x);
    fragColor = vec4(mix(vec3(0.015,0.06,0.09),vec3(0.86,1.0,0.26),weight),1.0);
}
