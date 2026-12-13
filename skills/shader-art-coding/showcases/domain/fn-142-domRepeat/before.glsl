// New baseline — a traveling pulse on a row of reeds.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float pitch=0.26;
    float x=domRepeat(p.x,pitch);
    float lane=domRepeatId(p.x,pitch);
    float pulse=pow(0.5+0.5*cos(TAU*fract(iTime/3.0)-lane*0.65),5.0);
    float h=0.34+0.32*pulse;
    float d=sdRoundBox(vec3(x,p.y+0.68-h,0.0),vec3(0.097,h,0.1),0.035);
    float aa=1.25/iResolution.y;
    vec3 color=mix(vec3(0.05,0.09,0.13),mix(vec3(0.32,0.62,0.68),vec3(1.0,0.74,0.3),pulse),1.0-smoothstep(-aa,aa,d));
    fragColor=vec4(color,1.0);
}
