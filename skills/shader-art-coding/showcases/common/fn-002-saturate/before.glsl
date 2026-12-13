// New baseline. Each channel has its own threshold and plateau.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float sweep = 0.22 * sin(TAU * iTime / 3.0);
    vec3 response = saturate(vec3(2.4 * uv.x + sweep) - vec3(0.2,0.7,1.2));
    vec3 bars = vec3(1.0) - smoothstep(response, response + 0.008, vec3(uv.y));
    fragColor = vec4(0.035 + 0.92 * bars,1.0);
}
