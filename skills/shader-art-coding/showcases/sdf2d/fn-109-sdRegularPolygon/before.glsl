// New baseline • circumcircle and signed distance to a point-up hexagon
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float r=0.68+0.115*sin(2.0*PI*iTime/3.0);
    float d=sdRegularPolygon(p,r,6);
    float w=1.5/iResolution.y;
    vec3 c=mix(vec3(0.07,0.48,0.61),vec3(0.035,0.065,0.115),smoothstep(-w,w,d));
    c+=0.28*(1.0-smoothstep(w,2.0*w,abs(length(p)-r)));
    c=mix(c,vec3(1.0),1.0-smoothstep(w,2.0*w,abs(d)));
    fragColor=vec4(c,1.0);
}
