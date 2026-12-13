// New baseline — a folded plaster strip under one moving light.
// @render time=0.4
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec3 l=normalize(vec3(cos(t),sin(t),0.45));
    vec3 n=normalize(vec3(1.6*sin(8.0*p.x),p.y,1.0));
    vec4 a,b,c,d;
    float e,f;
    shBasisL2(l,a,b,e);
    shBasisL2(n,c,d,f);
    // Cosine convolution factors for degrees 0, 1, 2.
    float E=3.14159265*(a.x*c.x+2.0*dot(a.yzw,c.yzw)/3.0+0.25*(dot(b,d)+e*f));
    vec3 rgb=vec3(0.94,0.76,0.56)*(0.04+max(E,0.0));
    if(abs(p.y)>0.65 || abs(p.x)>1.57) rgb=vec3(0.018,0.03,0.04);
    fragColor=vec4(linearToSrgb(rgb),1.0);
}
