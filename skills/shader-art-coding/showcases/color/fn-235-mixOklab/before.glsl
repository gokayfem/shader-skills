// New baseline. A traveling sample of the continuous ramp fills the lower strip.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec3 a = srgbToLinear(vec3(0.08,0.99,0.63));
    vec3 b = srgbToLinear(vec3(0.68,0.22,0.99));
    float probe = 0.5 - 0.5*cos(6.2831853*fract(iTime/3.0));
    float t = uv.y < 0.2 ? probe : uv.x;
    vec3 col = mixOklab(a,b,t);
    if(uv.y >= 0.2 && uv.y < 0.23 && abs(uv.x-probe)<0.008) col=vec3(1);
    fragColor = vec4(linearToSrgb(col),1.0);
}
