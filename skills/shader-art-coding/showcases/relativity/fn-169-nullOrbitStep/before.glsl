// New baseline — a moving luminous stripe behind a Schwarzschild lens.
// At infinity u=0 and du/dphi=1/b for impact parameter b in Schwarzschild radii.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 5.0 * (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float b = max(length(p), 0.001);
    vec2 state = vec2(0.0, 1.0/b);
    vec3 light = vec3(0.0);
    const float h = 0.06;
    for (int i=0; i<232; ++i) {
        vec2 next = nullOrbitStep(state, h);
        if (next.x >= 1.0) break; // capture
        if (next.x <= 0.0) {
            float phi = h * (float(i) + state.x/(state.x-next.x));
            float y = sin(phi) * p.y/b;
            float offset = 0.24*sin(2.0*PI*iTime/3.0);
            light = vec3(0.025,0.07,0.12) + vec3(1.0,0.62,0.18)
                  * (1.0-smoothstep(0.035,0.055,abs(y-offset)));
            break;
        }
        state = next;
    }
    fragColor = vec4(linearToSrgb(light),1.0);
}
