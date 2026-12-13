// New baseline | orthographic phase study
// @render time=0.9
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 xy=(2.0*fragCoord-iResolution.xy)/(0.72*iResolution.y);
    float t=TAU*fract(iTime/3.0);
    float direct=lunarDiskLight(xy,vec3(sin(t),0.0,-cos(t)));
    float mask=1.0-smoothstep(0.994,1.0,length(xy));
    vec3 c=mix(vec3(0.004,0.008,0.016),vec3(0.025+0.96*direct),mask);
    fragColor=vec4(linearToSrgb(c),1.0);
}
