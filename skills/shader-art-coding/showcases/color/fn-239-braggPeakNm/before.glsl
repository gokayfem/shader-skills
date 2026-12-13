// New baseline — a bowed strip of multilayer film rocking under white light.
// @render time=0.25
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float tilt=0.46*sin(TAU*iTime/3.0);
    float incidence=cos(0.67*p.x+tilt);
    float peak=braggPeakNm(200.0,1.5,incidence);
    vec3 band=(peak-vec3(610.0,540.0,460.0))/41.0;
    vec3 film=exp(-0.5*band*band);
    float edge=max(abs(p.x)-1.48,abs(p.y)-0.47);
    vec3 rgb=mix(film,vec3(0.009,0.014,0.023),smoothstep(-0.003,0.003,edge));
    fragColor=vec4(linearToSrgb(rgb),1.0);
}
