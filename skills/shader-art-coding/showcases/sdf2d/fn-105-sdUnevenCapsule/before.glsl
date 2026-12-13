// New baseline — the two generating disks and their common tangents.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    p.y += 0.42;
    float r1 = 0.39, r2 = 0.18+0.09*sin(6.2831853*iTime/3.0), h = 0.94;
    float d = sdUnevenCapsule(p,r1,r2,h);
    float disks = min(length(p)-r1,length(p-vec2(0,h))-r2);
    float px = 2.0/iResolution.y;
    vec3 c = mix(vec3(0.009,0.02,0.035),vec3(0.72,0.043,0.065),1.0-smoothstep(-px,px,d));
    c = mix(c,vec3(1.0,0.65,0.27),1.0-smoothstep(px,2.0*px,abs(disks)));
    fragColor = vec4(linearToSrgb(c),1);
}
