// New baseline — one stable random value per cell.
// @render time=1.2
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)*8.0/iResolution.y;
    float h = hash12(floor(p));
    float phase = 6.2831853*(fract(iTime/3.0) + h);
    float radius = 0.11 + 0.25*h + 0.045*cos(phase);
    float disc = 1.0-smoothstep(radius-4.0/iResolution.y,radius+4.0/iResolution.y,length(fract(p)-0.5));
    fragColor = vec4(mix(vec3(0.09,0.02,0.04),mix(vec3(0.61,0.03,0.11),vec3(1.0,0.81,0.32),h),disc),1.0);
}
