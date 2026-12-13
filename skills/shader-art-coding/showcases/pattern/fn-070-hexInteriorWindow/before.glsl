// New baseline — a moving ripple crosses the gold joins of independent tiles.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 3.2 * (fragCoord - 0.5*iResolution.xy)/iResolution.y;
    vec4 h = hexGrid(p);
    float w = hexInteriorWindow(h.xy,0.31);
    float t = 6.2831853*iTime/3.0;
    float ripple = p.y + 0.13*sin(4.0*p.x-t);
    ripple += w * 0.19 * (valueNoise(h.xy*5.0 + h.zw*17.0 + vec2(cos(t),sin(t))) - 0.5);
    float band = smoothstep(0.4,0.8,cos(23.0*ripple-t));
    vec3 c = mix(vec3(0.035,0.11,0.2),vec3(0.08,0.62,0.63),w);
    c += band*vec3(0.42,0.33,0.28);
    c = mix(vec3(1.0,0.72,0.32),c,smoothstep(0.0,0.012,hexEdgeDistance(h.xy)));
    fragColor = vec4(c,1.0);
}
