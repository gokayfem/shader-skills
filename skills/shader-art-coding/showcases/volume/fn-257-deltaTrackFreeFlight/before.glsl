// New baseline | first collisions in a slab, one quantile per row.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = fragCoord / iResolution.xy;
    float row = floor(24.0*p.y);
    float majorant = 1.7 + 0.9*sin(6.2831853*iTime/3.0);
    float flight = deltaTrackFreeFlight(majorant,(row+0.5)/24.0);
    float x = (p.x-0.08)*3.0;
    float y = fract(p.y*24.0)-0.5;
    vec3 c = vec3(0.018,0.035,0.058);
    if(x>=0.0 && x<=2.5){
        c += vec3(0.03,0.09,0.12);
        if(x<flight) c += vec3(0.1,0.53,0.7)*exp(-80.0*y*y);
        if(flight<=2.5)
            c += vec3(1.0,0.52,0.13)*(1.0-smoothstep(0.017,0.024,length(vec2(x-flight,0.07*y))));
    }
    fragColor=vec4(c,1.0);
}
