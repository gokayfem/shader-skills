// New baseline — a moving lattice recedes into its mean.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float depth = 1.0 / (1.1 - uv.y);
    vec2 p = 18.0 * vec2(uv.x, 1.0) * depth;
    p.y += 1.5 * sin(6.2831853 * iTime / 3.0);
    float footprint = max(length(dFdx(p)), length(dFdy(p)));
    float n = fbmLod(p, 8, footprint);
    fragColor = vec4(vec3(0.5 + n), 1.0);
}
