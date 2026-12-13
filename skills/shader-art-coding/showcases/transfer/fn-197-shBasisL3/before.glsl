// New baseline — signed L3 correlation on the front hemisphere.
// @render time=0.3
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y*1.14;
    float a=6.2831853*fract(iTime/3.0);
    vec3 light=vec3(0.8*cos(a),0.8*sin(a),0.6);
    vec3 d=normalize(vec3(p,sqrt(max(0.0,1.0-dot(p,p)))));
    vec4 da,la;
    vec3 db,lb;
    shBasisL3(d,da,db);
    shBasisL3(light,la,lb);
    float response=(dot(da,la)+dot(db,lb))*12.5663706/7.0;
    vec3 c=vec3(0.02)+max(response,0.0)*vec3(0.1,0.8,1.0)
                         +max(-response,0.0)*vec3(1.0,0.32,0.05);
    fragColor=vec4(linearToSrgb(mix(c,vec3(0.006),smoothstep(0.995,1.0,length(p)))),1.0);
}
