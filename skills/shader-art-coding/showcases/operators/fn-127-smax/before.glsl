// New baseline — two disc fields, hard intersection left, smooth right.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    bool rounded=p.x>0.0;
    p.x=abs(p.x)-0.87;
    float offset=0.48+0.15*cos(6.2831853*mod(iTime,3.0)/3.0);
    float a=length(p-vec2(0,offset))-0.91;
    float b=length(p+vec2(0,offset))-0.91;
    float d=rounded?smax(a,b,0.43):max(a,b);
    float aa=1.2/iResolution.y;
    vec3 col=vec3(0.013,0.024,0.04);
    col+=0.14*(1.0-smoothstep(0.003,0.003+aa,min(abs(a),abs(b))));
    col=mix(col,rounded?vec3(1,0.52,0.1):vec3(0.1,0.65,0.72),1.0-smoothstep(-aa,aa,d));
    fragColor=vec4(linearToSrgb(col),1);
}
