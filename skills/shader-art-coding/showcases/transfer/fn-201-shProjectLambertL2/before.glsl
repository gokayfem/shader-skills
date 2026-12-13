// New baseline | pleated diffuse swatch. Left exact, right L2.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float phase=6.2831853*fract(iTime/3.0);
    vec3 lamp=normalize(vec3(cos(phase),0.6,sin(phase)));
    vec2 q=vec2(abs(p.x)-0.83,p.y);
    vec3 n=normalize(vec3(1.6*sin(11.0*q.x),1.3*q.y,1.0));
    vec4 a,b; float c;
    shProjectLambertL2(n,a,b,c);
    float y=p.x<0.0?max(dot(n,lamp),0.0):max(shEvalL2(lamp,a,b,c),0.0);
    vec3 rgb=vec3(0.009,0.015,0.023);
    if(max(abs(q.x),abs(q.y))<0.77) rgb=vec3(0.14,0.66,0.72)*(0.012+y);
    fragColor=vec4(linearToSrgb(rgb),1.0);
}
