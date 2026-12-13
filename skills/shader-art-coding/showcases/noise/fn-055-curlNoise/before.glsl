// New baseline — two dye colors in an oscillating incompressible current.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y * 1.5;
    float dt = 0.026 * sin(TAU * fract(iTime / 3.0));
    for(int i=0; i<10; ++i) {
        vec2 v = curlNoise(p);
        p -= dt * curlNoise(p - 0.5 * dt * v);
    }
    vec2 cell = floor(p * 9.0);
    float d = length(fract(p * 9.0) - 0.5);
    float aa = max(0.01, 0.5*fwidth(d));
    vec3 ink = mix(vec3(0.14,0.85,0.94),vec3(1.0,0.62,0.24),step(0.5,hash12(cell)));
    fragColor = vec4(mix(vec3(0.025,0.06,0.1),ink,1.0-smoothstep(0.2-aa,0.2+aa,d)),1.0);
}
