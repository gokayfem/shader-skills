// New baseline • equal dark ramps. Upper strip raw, lower strip dithered.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord/iResolution.xy;
    float phase = mod(iTime,3.0)/3.0;
    float level = mix(0.002,0.012,uv.x)+0.0006*sin(6.2831853*phase);
    vec3 code = linearToSrgb(vec3(level));
    if (uv.y < 0.5) code += ditherTPDF(fragCoord, int(phase*180.0));
    fragColor = vec4(code,1.0);
}
