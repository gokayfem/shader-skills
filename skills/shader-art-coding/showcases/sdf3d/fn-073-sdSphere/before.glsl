// New baseline — orthographic sphere with a breathing radius.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float r = 0.61 + 0.12 * sin(6.2831853 * iTime / 3.0);
    float d = sdSphere(vec3(uv, 0.0), r);
    // Half chord at the closest point on this viewing ray.
    float z = sqrt(max(0.0, -d * (2.0*r + d)));
    vec3 n = vec3(uv,z) / r;
    float light = max(dot(n,normalize(vec3(-0.6,0.8,0.55))),0.0);
    vec3 c = mix(vec3(0.018,0.028,0.04),vec3(0.16,0.57,0.63)*(0.12+light),
                 1.0-smoothstep(-1.0,1.0,d*iResolution.y));
    fragColor = vec4(linearToSrgb(c),1.0);
}
