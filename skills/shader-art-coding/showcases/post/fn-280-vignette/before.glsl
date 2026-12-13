// New baseline — evenly lit calibration card. One three-second focal sweep.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float focal = 1.85 - 0.85 * cos(6.2831853 * iTime / 3.0);
    vec2 cell = abs(fract(uv * 4.0 + 0.5) - 0.5);
    float grid = smoothstep(0.47, 0.5, max(cell.x,cell.y));
    vec3 hdr = vec3(0.65,0.78,0.86) * (1.0 - 0.35 * grid);
    hdr *= vignette(uv, focal);
    fragColor = vec4(linearToSrgb(tonemapAgX(hdr)) + ditherTPDF(fragCoord,0),1.0);
}
