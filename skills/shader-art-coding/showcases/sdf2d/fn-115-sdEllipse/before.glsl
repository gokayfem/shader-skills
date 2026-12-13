// New baseline. The two semi-axes change independently.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec2 r=vec2(0.88+0.12*cos(t),0.57+0.08*sin(t));
    float d=sdEllipse(p,r);
    float aa=1.2/iResolution.y;
    vec3 color=mix(vec3(0.03,0.09,0.14),vec3(0.04,0.65,0.67),1.0-smoothstep(-aa,aa,d));
    color=mix(color,vec3(0.95,0.83,0.47),1.0-smoothstep(0.012-aa,0.012+aa,abs(d)));
    fragColor=vec4(color,1.0);
}
