// New baseline — a drifting section of vapor. Increase STEPS to resolve finer bands.
const int STEPS = 36;
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float a = 6.2831853 * fract(iTime / 3.0);
    float stepSize = 0.72 / float(STEPS);
    float footprint = 3.0 * max(2.0 / iResolution.y, stepSize);
    float mass = 0.0;
    for(int i=0; i<STEPS; i++) {
        vec3 p = vec3(uv, (float(i)+0.5)*stepSize-0.36);
        float n = fbmVolumeLod(3.0*p + vec3(cos(a),sin(a),0.0), 8, footprint);
        mass += stepSize * max(0.0, n+0.07-0.12*dot(p,p));
    }
    vec3 c = mix(vec3(0.008,0.016,0.04),vec3(0.6,0.82,1.0),1.0-exp(-16.0*mass));
    fragColor = vec4(linearToSrgb(c),1.0);
}
