// New baseline | a periodic grid of rooted shoots
// @render time=0.5
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y*5.0;
    vec2 cell=floor(p), q=fract(p)-0.5;
    float phase=6.2831853*(iTime/3.0-cell.x/9.0-cell.y/5.0);
    float state=foliagePackVelocity(vec2(cos(phase),sin(phase)),1.0);
    vec2 tip=0.39*foliageUnpackVelocity(state,1.0);
    float h=clamp(dot(q,tip)/dot(tip,tip),0.0,1.0);
    float aa=6.0/iResolution.y;
    vec3 col=mix(vec3(0.035,0.095,0.12),vec3(0.25,0.77,0.57),
                 1.0-smoothstep(0.035-aa,0.035+aa,length(q-h*tip)));
    col=mix(col,vec3(1.0,0.8,0.39),1.0-smoothstep(0.07-aa,0.07+aa,length(q-tip)));
    fragColor=vec4(col,1.0);
}
