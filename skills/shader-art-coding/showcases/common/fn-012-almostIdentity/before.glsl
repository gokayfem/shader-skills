// New baseline • raw neck (left), softly limited neck (right)
// @render time=0.0
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float x = 0.62*p.y*p.y + 0.09*(1.0-cos(6.2831853*iTime/3.0));
    float radius = p.x < 0.0 ? x : almostIdentity(x,0.32,0.12);
    float edge = abs(abs(p.x)-0.83)-radius;
    float w = 1.4/iResolution.y;
    vec3 ink = p.x<0.0 ? vec3(0.52,0.61,0.67) : vec3(1.0,0.66,0.15);
    fragColor = vec4(mix(ink,vec3(0.045,0.072,0.11),smoothstep(-w,w,edge)),1.0);
}
