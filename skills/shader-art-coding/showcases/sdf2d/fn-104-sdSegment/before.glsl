// New baseline — subtract the radius to draw a round-ended stroke.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t = 6.2831853*fract(iTime/3.0);
    vec2 a = vec2(-1.05,-0.3), b = vec2(1.0,0.32+0.36*sin(t));
    float d = sdSegment(p,a,b);
    float px = 1.0/iResolution.y;
    vec3 c = mix(vec3(0.06,0.09,0.13),vec3(1.0,0.62,0.21),
                 1.0-smoothstep(-px,px,d-0.105));
    c = mix(c,vec3(0.15,0.09,0.05),1.0-smoothstep(-px,px,min(length(p-a),length(p-b))-0.026));
    fragColor=vec4(c,1.0);
}
