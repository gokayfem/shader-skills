// New baseline — signed sections of individual corner planes.
// Each tile uses its lower corner. Black contours mark zero projection.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 4.0*(fragCoord-0.5*iResolution.xy)/iResolution.y;
    float t = 6.2831853*fract(iTime/3.0);
    vec3 f = vec3(fract(p),0.5-0.5*cos(t));
    float v = latticeGradDot(vec3(floor(p),2.0),vec3(0.0),f);
    vec3 ink = mix(vec3(0.05,0.55,0.91),vec3(1.0,0.38,0.08),step(0.0,v));
    vec3 col = mix(vec3(0.94),ink,smoothstep(0.0,0.85,abs(v)));
    col *= 0.09+0.91*smoothstep(0.0,1.5*fwidth(v)+0.0001,abs(v));
    col *= smoothstep(0.0,0.014,min(f.x,f.y));
    fragColor = vec4(col,1.0);
}
