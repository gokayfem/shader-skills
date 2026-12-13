// New baseline — one counter-clockwise turn every three seconds.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float px = 2.0 / iResolution.y;
    vec2 tip = rot2(TAU * fract(iTime / 3.0)) * vec2(0.72, 0.0);
    vec3 col = vec3(0.055,0.085,0.13);
    float track = abs(length(p) - 0.72) - 0.006;
    col = mix(col, vec3(0.4,0.5,0.6), 1.0-smoothstep(-px,px,track));
    float arm = sdSegment(p,vec2(0.0),tip) - 0.016;
    col = mix(col,vec3(0.95),1.0-smoothstep(-px,px,arm));
    col = mix(col,vec3(1.0,0.33,0.12),1.0-smoothstep(-px,px,length(p-tip)-0.065));
    fragColor = vec4(col,1.0);
}
