// New baseline — analytic relief. Redder crests, blue troughs.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = 6.2831853 * fract(iTime / 3.0);
    vec3 field = simplexNoiseD(2.1 * uv);
    vec3 normal = normalize(vec3(-0.27 * field.yz, 1.0));
    vec3 light = normalize(vec3(cos(a), sin(a), 0.75));
    vec3 clay = mix(vec3(0.03,0.13,0.21), vec3(0.87,0.42,0.18), 0.5+0.5*field.x);
    fragColor = vec4(linearToSrgb(clay * (0.13 + max(dot(normal,light),0.0))),1.0);
}
