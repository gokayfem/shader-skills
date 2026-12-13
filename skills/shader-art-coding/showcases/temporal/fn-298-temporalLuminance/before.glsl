// New baseline — linear primaries above, measured luminance below.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord/iResolution.xy;
    vec3 rgb = uv.x < 1.0/3.0 ? vec3(1,0,0) :
               uv.x < 2.0/3.0 ? vec3(0,1,0) : vec3(0,0,1);
    rgb *= 0.6+0.4*cos(6.2831853*iTime/3.0);
    float Y = temporalLuminance(rgb);
    fragColor = vec4(linearToSrgb(uv.y < 0.5 ? vec3(Y) : rgb),1.0);
}
