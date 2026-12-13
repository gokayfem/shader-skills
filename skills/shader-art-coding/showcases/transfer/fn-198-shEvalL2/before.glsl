// New baseline. A folded paper sample under a moving soft light.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a=6.2831853*fract(iTime/3.0);
    vec3 d=normalize(vec3(cos(a),sin(a),0.42));
    vec3 n=normalize(vec3(1.2*sin(14.0*p.x),p.y,1.0));
    vec4 c0,c1; float c2;
    shProjectLambertL2(n,c0,c1,c2);
    float transfer=shEvalL2(d,c0,c1,c2);
    vec3 col=vec3(.02,.027,.046);
    if(abs(p.x)<1.35 && abs(p.y)<.67+.05*cos(14.0*p.x))
        col=vec3(1.,.32,.07)*(.06+max(0.,transfer));
    fragColor=vec4(linearToSrgb(col),1.);
}
