// New baseline — moving hue ramp with twelve matched samples.
// @render time=0.0
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float u = clamp(p.x/3.0+0.5,0.0,1.0);
    float h = p.y>0.0 ? u : (floor(u*12.0)+0.5)/12.0;
    vec3 pigment = oklchToLinearSrgb(vec3(0.72,0.12,TAU*(h+fract(iTime/3.0))));
    float d = max(abs(p.x)-1.5,abs(abs(p.y)-0.30)-0.28);
    vec3 col = mix(pigment,vec3(0.013),smoothstep(-0.002,0.002,d));
    fragColor=vec4(linearToSrgb(col),1.0);
}
