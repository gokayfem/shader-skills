// New baseline — upper strip is a perceptual gradient, lower strip its L channel.
// @render time=0.5
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord/iResolution.xy;
    vec3 a = linearSrgbToOklab(srgbToLinear(vec3(0.11,0.34,0.85)));
    vec3 b = linearSrgbToOklab(srgbToLinear(vec3(1.0,0.78,0.18)));
    float u = uv.x + 0.14*sin(6.2831853*fract(iTime/3.0))*sin(3.14159265*uv.x);
    vec3 lab = mix(a,b,u);
    if (uv.y<0.25) lab.yz=vec2(0.0);
    fragColor = vec4(linearToSrgb(max(vec3(0),oklabToLinearSrgb(lab))),1);
}
