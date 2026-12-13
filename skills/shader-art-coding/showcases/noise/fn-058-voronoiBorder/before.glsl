// New baseline — cyan site markers and a breathing ivory stroke.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 3.5*(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 cell = voronoiBorder(p, 0.83);
    float w = 0.043+0.023*cos(6.2831853*fract(iTime/3.0));
    float aa = 4.0/iResolution.y;
    float ink = 1.0-smoothstep(w-aa,w+aa,cell.x);
    float site = 1.0-smoothstep(0.047-aa,0.047+aa,length(cell.yz));
    vec3 col = mix(vec3(0.009,0.027,0.052),vec3(1.0,0.84,0.51),ink);
    fragColor = vec4(linearToSrgb(mix(col,vec3(0.03,0.8,0.95),site)),1.0);
}
