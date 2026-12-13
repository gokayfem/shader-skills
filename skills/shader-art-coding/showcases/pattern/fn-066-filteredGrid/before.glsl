// New baseline — the same unit grid at continuously changing scale.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float zoom = exp2(3.0 + 2.5 * sin(6.2831853 * fract(iTime / 3.0)));
    vec2 p = uv * zoom;
    float line = filteredGrid(p, fwidth(p), 16.0);
    fragColor = vec4(mix(vec3(0.04,0.12,0.18), vec3(0.8,0.94,1.0), line), 1.0);
}
