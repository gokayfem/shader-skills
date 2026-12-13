// New baseline • three exposure wedges. Center of the top step is 18% grey at t=0.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float stops = floor(15.0 * uv.x) - 7.0 + 1.3 * sin(6.2831853 * iTime / 3.0);
    vec3 tint = uv.y < 0.33333 ? vec3(0.025,0.42,1.0) :
                uv.y < 0.66667 ? vec3(1.0,0.21,0.02) : vec3(1.0);
    vec3 mapped = tonemapAgX(tint * 0.18 * exp2(stops));
    fragColor = vec4(linearToSrgb(mapped) + ditherTPDF(fragCoord, 0), 1.0);
}
