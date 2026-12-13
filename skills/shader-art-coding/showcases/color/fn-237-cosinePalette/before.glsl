// New baseline. One period across the frame, one period every three seconds.
// Direct display of the ramp, with equal-width samples underneath.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float x = uv.y < 0.24 ? (floor(12.0*uv.x)+0.5)/12.0 : uv.x;
    float t = x - fract(iTime/3.0);
    vec3 rgb = cosinePalette(t, vec3(0.52), vec3(0.46), vec3(1.0), vec3(0.0,0.67,0.34));
    fragColor = vec4(rgb,1.0);
}
