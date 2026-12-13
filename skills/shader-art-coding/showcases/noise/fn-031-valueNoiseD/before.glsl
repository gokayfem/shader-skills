// New baseline — a single height field under a revolving key.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 h=valueNoiseD(p*3.0);
    vec3 n=normalize(vec3(-h.yz,1.0));
    float a=6.2831853*fract(iTime/3.0);
    vec3 l=normalize(vec3(cos(a),sin(a),0.65));
    vec3 c=mix(vec3(0.025,0.09,0.19),vec3(0.6,0.89,0.95),h.x);
    fragColor=vec4(linearToSrgb(c*(0.16+0.84*max(dot(n,l),0.0))),1.0);
}
