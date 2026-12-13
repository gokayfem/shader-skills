// New baseline • fixed feature points, varying sharpness
// @render time=0.3
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float k = 20.0 - 12.0 * cos(6.2831853 * fract(iTime / 3.0));
    float d = smoothVoronoi(p * 3.5, k);
    vec3 color = mix(vec3(0.94,0.68,0.32), vec3(0.025,0.13,0.16), smoothstep(0.14,0.52,d));
    fragColor = vec4(color,1.0);
}
