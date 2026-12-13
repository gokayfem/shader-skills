// New baseline — one curved enamel strip, increasingly rough from left to right.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    float roughness=clamp(.44+.24*p.x,.06,.82);
    float y=clamp(p.y/.62,-1.,1.);
    vec3 n=vec3(0.,y,sqrt(max(0.,1.-y*y)));
    vec3 r=reflect(vec3(0,0,-1),n);
    float w=.07+roughness*roughness;
    float band=(r.y-.59*sin(t))/w;
    vec3 sky=vec3(.24,.44,.63)+vec3(3.,2.7,2.2)*exp(-band*band)*.13/w;
    vec3 f0=vec3(.08,.32,.42);
    vec3 spec=sky*envBRDFApprox(f0,n.z,roughness);
    vec3 col=mix(vec3(.012),spec,fillAA(abs(p.y)-.62,2./iResolution.y));
    fragColor=vec4(linearToSrgb(tonemapAgX(col)),1.);
}
