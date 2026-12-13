// New baseline — fluted plaster, raw on left, damped on right.
// @render time=0.25
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t = 6.2831853*fract(iTime/3.0);
    float x = p.x - sign(p.x)*0.86;
    vec3 n = normalize(vec3(2.1*sin(21.0*x),0.0,1.0));
    vec3 d = normalize(vec3(cos(t),0.4*sin(t),0.14));
    vec4 c0,c1;
    float c2;
    shProjectLambertL2(n,c0,c1,c2);
    float window = p.x<0.0 ? 1.0 : 0.32;
    float E = shEvalL2Windowed(d,c0,c1,c2,window);
    vec3 col = vec3(0.012,0.022,0.032);
    if(max(abs(x),abs(p.y))<0.75)
        col = vec3(0.95,0.68,0.43)*max(E,0.0)+0.006;
    fragColor=vec4(linearToSrgb(col),1.0);
}
