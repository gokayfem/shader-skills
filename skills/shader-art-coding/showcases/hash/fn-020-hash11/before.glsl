// New baseline — one stable sample per strand interval.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float id=floor(p.x*5.0+0.5);
    float r=hash11(id);
    p.y-=0.12*p.x*p.x-0.18+0.07*sin(6.2831853*iTime/3.0+p.x);
    float px=2.0/iResolution.y;
    float line=1.0-smoothstep(0.0,px,abs(p.y));
    float d=length(p-vec2(id/5.0,0.0))-(0.014+0.078*r);
    fragColor=vec4(mix(vec3(0.03,0.08,0.12),vec3(1.0,0.8,0.47),
                       max(line,1.0-smoothstep(-0.5*px,0.5*px,d))),1.0);
}
