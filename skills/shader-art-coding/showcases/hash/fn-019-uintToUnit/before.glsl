// New baseline — four heights per seed. A travelling light reads each group.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float x = uv.x * 32.0;
    uint seed = uint(x / 4.0);
    vec4 heights = uintToUnit(pcg4d(uvec4(seed,19u,0u,1u)));
    int lane = int(mod(x,4.0));
    float h = heights[lane];
    vec3 ink = 0.55 + 0.4*cos(vec3(0.1,2.0,3.7)+float(lane)*1.45);
    float bar = step(abs(fract(x)-0.5),0.38)*step(0.1,uv.y)*step(uv.y,0.1+0.8*h);
    float light = 0.78+0.22*cos(6.2831853*(iTime/3.0-float(seed)/8.0));
    fragColor = vec4(mix(vec3(0.035,0.055,0.085),ink*light,bar),1.0);
}
