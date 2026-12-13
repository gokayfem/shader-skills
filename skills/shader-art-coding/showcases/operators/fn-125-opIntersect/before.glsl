// New baseline — the two thin rings are the inputs, gold is their intersection.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float offset=0.39+0.24*cos(6.2831853*iTime/3.0);
    float a=length(p-vec2(offset,0.0))-0.78;
    float b=length(p+vec2(offset,0.0))-0.78;
    float d=opIntersect(a,b);
    float px=2.0/iResolution.y;
    vec3 col=mix(vec3(1.0,0.62,0.14),vec3(0.045,0.08,0.12),smoothstep(-px,px,d));
    col=mix(col,vec3(0.84,0.93,1.0),1.0-smoothstep(0.0,1.5*px,min(abs(a),abs(b))));
    fragColor=vec4(col,1.0);
}
