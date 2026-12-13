// New baseline — inspect a moving slice through the folded 3D field.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = 6.2831853*fract(iTime/3.0);
    vec3 p = vec3(3.0*uv + vec2(0.3*cos(a),0.0),0.5*sin(a));
    float t = turbulence(p,6);
    fragColor = vec4(vec3(t*2.4),1.0);
}
