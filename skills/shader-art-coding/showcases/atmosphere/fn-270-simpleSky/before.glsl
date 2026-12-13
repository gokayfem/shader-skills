// New baseline — unoccluded analytic daylight, one orbit every three seconds.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec3 rd=normalize(vec3(uv,1.55));
    vec3 sunDir=normalize(vec3(0.82*cos(t),0.41+0.32*sin(t),1.55));
    vec3 sky=simpleSky(rd,sunDir);
    fragColor=vec4(linearToSrgb(tonemapAgX(sky)),1.0);
}
