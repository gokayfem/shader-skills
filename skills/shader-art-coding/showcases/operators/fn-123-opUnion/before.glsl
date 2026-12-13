// New baseline — the two outlines become one as the tab enters the plate.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = sdBox(p+vec2(.43,0),vec2(.39,.35))-.06;
    float b = sdBox(p-vec2(.44+.22*cos(6.2831853*iTime/3.),0),vec2(.32,.12))-.06;
    float d = opUnion(a,b);
    float w = 1./iResolution.y;
    vec3 c = mix(vec3(.06,.11,.15),vec3(.96,.61,.22),1.-smoothstep(-w,w,d));
    fragColor = vec4(mix(vec3(1),c,smoothstep(.009-w,.009+w,abs(d))),1);
}
