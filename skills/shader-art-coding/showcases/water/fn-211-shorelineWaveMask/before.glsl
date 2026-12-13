// New baseline — a section of a gently curving bank.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float d = p.x + 0.25 + 0.21*sin(3.0*p.y);
    float depth = max(0.0, 0.32*d);
    float wl = 0.41;
    // One crest per loop even as the local dispersion changes.
    float t = TAU*fract(iTime/3.0)/waterDispersion(TAU/wl,max(depth,0.05),9.81);
    vec2 w = shorelineWaveMask(max(d,0.0), depth, t, wl, fwidth(d));
    vec3 sea = mix(vec3(0.03,0.64,0.69),vec3(0.01,0.14,0.26),smoothstep(0.0,0.6,depth));
    sea += w.x*7.0;
    vec3 c = mix(vec3(0.88,0.74,0.52),sea,smoothstep(0.0,fwidth(d),d));
    fragColor = vec4(mix(c,vec3(1.0),w.y),1.0);
}
