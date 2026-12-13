// New baseline • exposure wedge. Upper half clean, lower half grain.
// Equal horizontal distances correspond to equal stops.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec3 col = vec3(exp2(11.0 * uv.x - 8.0));
    float n = hash13(vec3(fragCoord, floor(mod(iTime, 3.0) * 24.0))) * 2.0 - 1.0;
    if (uv.y < 0.5) col = filmGrain(col, 0.085, n);
    fragColor = vec4(linearToSrgb(tonemapAgX(col)), 1.0);
}
