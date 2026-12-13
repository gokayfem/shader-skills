// New baseline | Exposure wedges. Top neutral, middle amber, bottom cyan.
// The moving hairline marks the input white luminance.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float white = exp2(1.5 + sin(6.2831853 * fract(iTime / 3.0)));
    float stops = 8.0 * uv.x - 5.0;
    vec3 tint = uv.y > 0.66667 ? vec3(1.0) :
                uv.y > 0.33333 ? vec3(1.0,0.48,0.12) : vec3(0.13,0.72,1.0);
    vec3 c = tint * exp2(stops) / dot(tint, vec3(0.2126,0.7152,0.0722));
    vec3 mapped = tonemapReinhard(c, white);
    if (abs(stops-log2(white)) < 6.0/iResolution.x) mapped *= 0.14;
    fragColor = vec4(linearToSrgb(mapped) + ditherTPDF(fragCoord,0),1.0);
}
