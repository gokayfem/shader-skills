// New baseline — a section through two perpendicular half-spaces.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y + 0.65;
    float r = 1.30 + 0.18*sin(6.2831853*iTime/3.0);
    float d = opStairsUnion(p.x, p.y, r, 6.0);
    float pixel = 2.0/iResolution.y;
    vec3 ink = mix(vec3(0.08,0.54,0.63),vec3(0.06,0.10,0.16),smoothstep(-pixel,pixel,d));
    ink = mix(ink,vec3(1.0,0.82,0.43),1.0-smoothstep(pixel,3.0*pixel,abs(d)));
    fragColor = vec4(ink,1.0);
}
