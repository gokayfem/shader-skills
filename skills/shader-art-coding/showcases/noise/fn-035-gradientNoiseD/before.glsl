// New baseline — a single noise tile field under a circling light.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 h = gradientNoiseD(3.0*p);
    vec3 n = normalize(vec3(-h.yz, 1.0));
    float t = TAU * fract(iTime/3.0);
    vec3 light = normalize(vec3(cos(t),sin(t),0.8));
    vec3 dye = mix(vec3(0.02,0.11,0.2),vec3(0.6,0.95,0.8),0.5+0.7*h.x);
    fragColor = vec4(linearToSrgb(dye*(0.2+max(dot(n,light),0.0))),1.0);
}
