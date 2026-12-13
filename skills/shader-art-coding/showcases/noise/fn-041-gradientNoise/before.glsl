// New baseline — a moving slice of one 3D gradient field.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = 6.2831853*fract(iTime/3.0);
    vec3 p = vec3(3.0*uv, 0.0) + 0.7*vec3(cos(a),0.0,sin(a));
    float n = gradientNoise(p);
    fragColor = vec4(vec3(0.5+0.85*n),1.0);
}
