// New baseline — seven independent filaments, each with one pixel of edge coverage.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float px = 2.0 / iResolution.y;
    float phase = 6.2831853 * fract(iTime / 3.0);
    vec3 col = vec3(0.025, 0.075, 0.14);
    for(int i=0; i<7; ++i){
        float f=float(i)/6.0;
        float a=3.0*p.x-phase+4.0*f;
        float y=p.y-1.32*(f-0.5)-0.085*sin(a);
        float d=length(vec2(max(abs(p.x)-1.33,0.0),y))-mix(0.003,0.055,f);
        col=mix(col,mix(vec3(0.19,0.94,1.0),vec3(1.0,0.44,0.23),f),fillAA(d,px));
    }
    fragColor=vec4(col,1.0);
}
