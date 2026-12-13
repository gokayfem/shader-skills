// New baseline — a pupil responding to a three-second light cycle.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float px = 2.0 / iResolution.y;
    float phase = 6.2831853 * fract(iTime / 3.0);
    float r = 0.36 - 0.12 * sin(phase);
    float pupil = sdCircle(p, r);
    vec3 c = mix(vec3(0.025,0.09,0.085),vec3(1.0,0.51,0.08),
                 fillAA(sdCircle(p,0.73), px));
    fragColor = vec4(mix(c,vec3(0.01),fillAA(pupil,px)),1.0);
}
