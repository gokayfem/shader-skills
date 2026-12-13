// New baseline — equal linear RGB drives, with their luminance below the moving boundary.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec3 c = uv.x < 1.0/3.0 ? vec3(1,0,0) : (uv.x < 2.0/3.0 ? vec3(0,1,0) : vec3(0,0,1));
    float y = luminance(c);
    float split = 0.5 + 0.22*sin(6.2831853*iTime/3.0);
    fragColor = vec4(linearToSrgb(mix(vec3(y),c,smoothstep(split-0.002,split+0.002,uv.y))),1);
}
