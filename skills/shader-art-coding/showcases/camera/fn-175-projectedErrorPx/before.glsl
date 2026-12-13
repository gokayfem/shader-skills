// New baseline | Five split filaments, each with the same world-space gap.
// Amber marks a gap below one pixel. Cyan marks a resolved pair.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=fragCoord-0.5*iResolution.xy;
    vec3 c=vec3(0.008,0.018,0.035);
    for(int i=0;i<5;i++){
        float z=1.6+float(i)*1.35+0.42*cos(6.2831853*iTime/3.0);
        float gap=projectedErrorPx(0.008,z,2.0,iResolution.y);
        float unit=projectedErrorPx(1.0,z,2.0,iResolution.y);
        vec2 q=abs(p-vec2((float(i)-2.0)*0.32*iResolution.y,0.0));
        float split=smoothstep(0.65,1.35,gap);
        float edge=max(q.x-0.095*unit,q.y-0.42*unit);
        float body=1.0-smoothstep(-0.5,0.5,edge);
        body*=mix(1.0,smoothstep(-0.5,0.5,q.x-gap*0.5),split);
        c=mix(c,mix(vec3(1.0,0.38,0.06),vec3(0.04,0.8,0.85),split),body);
    }
    fragColor=vec4(linearToSrgb(c),1.0);
}
