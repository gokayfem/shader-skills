// New baseline — a comb of hard-edged, tapered filaments.
// Set SAMPLES to 1 to inspect center-only coverage.
#define SAMPLES 13
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 total = vec3(0.0);
    float sway = sin(6.2831853 * fract(iTime / 3.0));
    for (int i = 0; i < SAMPLES; ++i) {
        vec2 o = aaOffset(i);
        vec2 p = (2.0 * (fragCoord + o) - iResolution.xy) / iResolution.y;
        float u = (p.x + 1.42) / 2.84;
        float row = (p.y - 0.18 * sin(4.2*u + sway) - 0.13*u*sway) / (0.006 + 0.023*u);
        bool strand = u > 0.0 && u < 1.0 && abs(row)<22.5 &&
                      abs(row-floor(row+0.5)) < 0.33 - 0.29*u;
        total += strand ? vec3(0.35,0.94,0.91) : vec3(0.004,0.012,0.024);
    }
    fragColor = vec4(linearToSrgb(total / float(SAMPLES)), 1.0);
}
