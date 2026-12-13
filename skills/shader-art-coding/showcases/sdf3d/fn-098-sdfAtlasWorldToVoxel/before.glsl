// New baseline — a moving section through a toroidal volume.
float sampleRing(vec3 index) {
    vec3 p = (index - vec3(24,16,8)) / 16.0;
    return length(vec2(length(p.xy)-0.62,p.z))-0.29;
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 halfBox = vec3(1.5,1,0.5);
    vec3 p = vec3(uv*1.15,0.28*cos(6.2831853*iTime/3.0));
    vec3 v = sdfAtlasWorldToVoxel(p,-halfBox,halfBox,vec3(49,33,17));
    vec3 k = floor(v+0.5);
    float d = sampleRing(k);
    float line = smoothstep(0.42,0.49,max(abs(v.x-k.x),abs(v.y-k.y)));
    vec3 c = mix(vec3(0.05,0.12,0.18),vec3(0.2,0.85,0.75),step(d,0.0));
    c += 0.3*exp(-40.0*abs(d));
    c *= 1.0-0.55*line;
    if(any(greaterThan(abs(p),halfBox))) c=vec3(0.025);
    fragColor=vec4(c,1);
}
