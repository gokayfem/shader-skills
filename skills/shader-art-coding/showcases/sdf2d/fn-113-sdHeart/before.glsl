// New baseline | zero contour and a moving distance probe
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5*iResolution.xy)*1.55/iResolution.y + vec2(0.0,0.55);
    float d = sdHeart(p);
    float aa = 1.55/iResolution.y;
    vec3 c = mix(vec3(0.89,0.16,0.31),vec3(0.08,0.06,0.14),smoothstep(-aa,aa,d));
    float probe = 0.21*sin(6.2831853*iTime/3.0);
    c += vec3(0.38,0.32,0.16)*(1.0-smoothstep(0.003,0.003+aa,abs(d-probe)));
    fragColor = vec4(mix(c,vec3(1.0),1.0-smoothstep(aa,2.0*aa,abs(d))),1.0);
}
