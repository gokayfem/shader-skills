// New baseline — four levels above, same levels with R2 below.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    float ramp = clamp(uv.x + 0.1*sin(6.2831853*fract(iTime/3.0)),0.0,1.0);
    float mask = r2Dither(floor(fragCoord));
    float level = ramp*3.0;
    float up = uv.y < 0.5 ? float(fract(level)>mask) : step(0.5,fract(level));
    fragColor = vec4(vec3((floor(level)+up)/3.0),1.0);
}
