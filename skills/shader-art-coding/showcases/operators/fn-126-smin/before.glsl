// New baseline — the cyan band marks the active part of the polynomial.
// @render time=0.6
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float k=.48;
    float gap=.62+.14*cos(6.2831853*iTime/3.0);
    float a=length(p+vec2(gap,0))-.58;
    float b=length(p-vec2(gap,0))-.58;
    float d=smin(a,b,k);
    float px=2./iResolution.y;
    vec3 ink=mix(vec3(.12,.36,.54),vec3(.21,.96,.81),max(0.,1.-abs(a-b)/k));
    vec3 col=mix(vec3(.03,.06,.10),ink,1.-smoothstep(-px,px,d));
    col=mix(col,vec3(1.),1.-smoothstep(px,2.*px,abs(d)));
    fragColor=vec4(col,1.);
}
