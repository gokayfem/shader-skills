// New baseline — vary half thickness while the original circle stays fixed.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=0.105+0.065*sin(6.2831853*iTime/3.0);
    float shell=opOnion(sdCircle(p,0.59),t);
    float aa=1.0/iResolution.y;
    fragColor=vec4(mix(vec3(0.94,0.75,0.42),vec3(0.05,0.10,0.13),
                       smoothstep(-aa,aa,shell)),1.0);
}
