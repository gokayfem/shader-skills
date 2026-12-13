// New baseline — a single rotating simplex field lit from the upper left.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 s=simplexNoiseD(2.4*p,TAU*fract(iTime/3.0));
    vec3 n=normalize(vec3(-0.1*2.4*s.yz,1.0));
    vec3 pigment=mix(vec3(.012,.07,.11),vec3(.15,.63,.68),.5+.5*s.x);
    float diffuse=max(0.0,dot(n,normalize(vec3(-.6,.8,.7))));
    fragColor=vec4(linearToSrgb(pigment*(.16+.84*diffuse)),1.);
}
