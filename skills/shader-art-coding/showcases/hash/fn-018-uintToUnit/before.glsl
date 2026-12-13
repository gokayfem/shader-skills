// New baseline. Each column shows one PCG triple as three bar heights.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float x = uv.x * 12.0;
    uvec3 h = pcg3d(uvec3(uint(x), 17u, 93u));
    vec3 values = uintToUnit(h);
    float lane = fract(x)*3.0;
    vec3 rgb = vec3(0.025);
    int k = int(lane);
    float sweep = 0.5 + 0.48*sin(6.2831853*fract(iTime/3.0));
    if (fract(lane) > 0.12 && uv.y < values[k])
        rgb[k] = mix(0.45,1.0,step(sweep,values[k]));
    if (abs(uv.y-sweep)*iResolution.y < 1.0) rgb = vec3(0.9);
    fragColor = vec4(rgb,1.0);
}
