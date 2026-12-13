// New baseline — signed distance, with the zero contour in cream.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a=1.48-1.04*cos(6.2831853*iTime/3.0);
    float d=sdPie(p,vec2(sin(a),cos(a)),0.82);
    float w=2.0/iResolution.y;
    vec3 c=mix(vec3(.96,.55,.14),vec3(.05,.16,.21),smoothstep(-w,w,d));
    c*=.88+.12*cos(64.0*d);
    fragColor=vec4(mix(c,vec3(1,.96,.82),1.0-smoothstep(w,2.0*w,abs(d))),1);
}
