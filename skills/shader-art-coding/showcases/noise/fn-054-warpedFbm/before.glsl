// New baseline — the warp grows from zero and returns in three seconds.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = 2.0*(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float strength = 0.75*(1.0-cos(6.2831853*fract(iTime/3.0)));
    vec2 q,r;
    float f = warpedFbm(p,strength,4,q,r);
    fragColor = vec4(clamp(vec3(0.5)+vec3(q.x,r.y,f),0.0,1.0),1.0);
}
