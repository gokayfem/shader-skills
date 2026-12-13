// New baseline — a moving pressure spot in wind over flat turf.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t = 6.2831853*fract(iTime/3.0);
    vec2 r = p-vec2(0.76*cos(t),0.33*sin(t));
    float contact = exp(-4.0*dot(r,r));
    vec2 wind = vec2(0.12*sin(4.0*p.y-t),0.06);
    vec2 bend = wind + 2.8*r*contact;
    vec3 n = foliageCoverNormal(vec3(0,1,0),bend,contact,2.6);
    float lit = max(dot(n,normalize(vec3(-1,0.55,0.25))),0.0);
    vec3 turf = vec3(0.20,0.42,0.065)*(0.72+0.5*valueNoise(p*90.0));
    fragColor = vec4(linearToSrgb(turf*(0.16+lit)),1.0);
}
