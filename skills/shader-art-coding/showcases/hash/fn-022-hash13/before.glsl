// New baseline — step through six slices of a random voxel field.
// @render time=1.2
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 cell = floor((fragCoord - 0.5*iResolution.xy)*18.0/iResolution.y);
    float slice = floor(mod(iTime,3.0)*2.0);
    float value = hash13(vec3(cell,slice));
    fragColor = vec4(vec3(value),1.0);
}
