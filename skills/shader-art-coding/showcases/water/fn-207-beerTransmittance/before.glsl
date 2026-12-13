// New baseline — a rocking amber filter over a white test card.
// The four steps have increasing thickness measured normal to the faces.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float tilt=0.81*sin(6.2831853*iTime/3.0);
    vec3 n=vec3(sin(tilt),0.0,cos(tilt));
    vec3 ray=refract(vec3(0,0,-1),n,1.0/1.49);
    float x=p.x/n.z;
    float thickness=0.12+0.44*floor((x+1.4)/0.7);
    float path=thickness/dot(-ray,n);
    vec3 col=vec3(0.94);
    if(abs(x)<1.4 && abs(p.y)<0.65)
        col*=beerTransmittance(vec3(0.28,2.0,7.5),path);
    fragColor=vec4(linearToSrgb(col),1.0);
}
