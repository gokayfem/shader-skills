// New baseline — a collimated light behind a thin uniform mist.
// Sweep g through zero. The halo concentrates toward the light as g rises.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float g = 0.42 - 0.4*cos(TAU*iTime/3.0);
    float mu = dot(normalize(vec3(uv,1.25)),vec3(0,0,1));
    float scatter = phaseHG(mu,g);
    float source = 1.0-smoothstep(.066,.074,length(uv));
    vec3 light = vec3(1,.61,.32)*(scatter*.82+source*12.0);
    fragColor = vec4(linearToSrgb(tonemapAgX(light)),1);
}
