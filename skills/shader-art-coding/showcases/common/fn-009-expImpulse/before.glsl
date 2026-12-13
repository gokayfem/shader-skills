// New baseline · one pulse, three seconds
// @render time=0.25
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t = mod(iTime,3.0);
    float amplitude = expImpulse(t,4.0);
    float r = length(p);
    float disc = 1.0-smoothstep(0.0,2.0/iResolution.y,r-0.18-0.55*amplitude);
    vec3 color = vec3(0.02,0.05,0.08)+vec3(0.3,0.94,0.82)*disc*(0.15+0.85*amplitude);
    fragColor = vec4(color,1.0);
}
