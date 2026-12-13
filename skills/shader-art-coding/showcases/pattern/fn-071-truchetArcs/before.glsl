// New baseline — breathing ink. Width is in cell units.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)*4.0/iResolution.y + 2.5;
    float w = 0.104 + 0.055*sin(6.283185307*iTime/3.0);
    float d = truchetArcs(p,w);
    float ink = fillAA(d,4.0/iResolution.y);
    fragColor = vec4(mix(vec3(0.98,0.92,0.79),vec3(0.06,0.21,0.24),ink),1.0);
}
