// New baseline — a backlit blade with a thick midrib.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    p.y-=0.16*p.x;
    float edge=0.56*(1.0-p.x*p.x/1.96)-abs(p.y);
    float rib=1.0-smoothstep(0.0,0.044,abs(p.y));
    float vein=1.0-smoothstep(0.0,0.07,abs(fract(3.0*(p.x-abs(p.y)))-0.5));
    float mask=clamp(0.13+0.87*rib+0.36*vein,0.0,1.0);
    vec3 trans=leafBeerTransmittance(vec3(0.42,0.76,0.08),vec3(3.0,2.3,3.7),mask);
    float sun=0.32+0.96*exp(-2.0*pow(abs(p.x-0.8*sin(t)),2.0));
    vec3 c=mix(vec3(0.012,0.025,0.023),sun*trans,smoothstep(-0.005,0.005,edge));
    fragColor=vec4(linearToSrgb(c),1.0);
}
