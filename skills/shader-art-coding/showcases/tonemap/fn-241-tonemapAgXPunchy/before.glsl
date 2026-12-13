// New baseline — five matte pigment strips under a travelling HDR light.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = fragCoord / iResolution.xy;
    float x = floor(5.0*p.x);
    vec3 pigment = x < 1.0 ? vec3(0.008,0.12,0.8) :
                   x < 2.0 ? vec3(0.01,0.65,0.46) :
                   x < 3.0 ? vec3(0.18) :
                   x < 4.0 ? vec3(1.0,0.32,0.008) : vec3(0.74,0.025,0.04);
    float dy = p.y - 0.5 - 0.32*sin(6.2831853*iTime/3.0);
    vec3 hdr = pigment * (0.06 + 8.0*exp(-42.0*dy*dy));
    vec3 mapped = tonemapAgXPunchy(hdr);
    fragColor = vec4(linearToSrgb(mapped) + ditherTPDF(fragCoord,0),1.0);
}
