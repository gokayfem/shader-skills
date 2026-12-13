// New baseline — a moving waterline on a fixed height map.
// @render time=0.75
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float h = hybridTerrainHeight(uv * 2.0, 5);
    float level = 0.48 + 0.08 * sin(TAU * fract(iTime / 3.0));
    float edge = max(fwidth(h), 0.001);
    vec3 land = vec3(h);
    vec3 water = vec3(0.04, 0.48, 0.78) * h * 1.8;
    fragColor = vec4(mix(water, land, smoothstep(-edge, edge, h-level)), 1.0);
}
