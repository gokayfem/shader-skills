// New baseline — seven floating swatches. Each column keeps its integer ID.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y * 2.2;
    float id = floor(p.x + 3.5);
    p.x -= id - 3.0;
    p.y -= 0.42 * sin(TAU * (fract(iTime / 3.0) - id / 7.0));
    float edge = max(abs(p.x) - 0.45, abs(p.y) - 0.94);
    float mask = 1.0 - smoothstep(-2.2/iResolution.y, 2.2/iResolution.y, edge);
    vec3 ink = debugIdColor(id);
    fragColor = vec4(mix(vec3(0.075), ink, mask * step(0.0,id)*step(id,6.0)), 1.0);
}
