// New baseline — opposite faces of a thin sample.
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float lamp=0.5+0.5*cos(6.2831853*iTime/3.0);
    vec3 a=vec3(.72,.35,.04)*(.2+lamp);
    vec3 b=vec3(.21,.44,.08)*(1.2-lamp)-vec3(0,0,.05);
    vec3 light=shThinLeafTransfer(a,b,p.x<0.,0.);
    float d=length(vec2((abs(p.x)-.57)/.56,p.y/.74));
    fragColor=vec4(linearToSrgb(mix(light,vec3(.016),smoothstep(.994,1.006,d))),1);
}
