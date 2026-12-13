// New baseline — drag the apex with a three-second oscillation.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.0);
    vec2 a=vec2(-1.12,-.52), b=vec2(.95,-.36), c=vec2(.48*sin(t),.68+.1*cos(t));
    float d=sdTriangle(p,a,b,c);
    float px=2.0/iResolution.y;
    vec3 col=mix(vec3(.87,.28,.15),vec3(.04,.16,.21),smoothstep(-px,px,d));
    col+=.075*cos(55.0*d);
    col=mix(vec3(1.,.93,.77),col,smoothstep(px,2.0*px,abs(d)));
    fragColor=vec4(col,1.);
}
