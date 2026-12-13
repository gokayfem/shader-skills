// New baseline — one flexible rib, with a reversed patch on its right.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = 2.0943951*iTime-2.2*p.x;
    float y = (p.y-0.15*sin(a))/0.53;
    vec3 n = normalize(vec3(0.33*cos(a)*y,y,sqrt(max(0.0,1.0-y*y))));
    if(p.x>0.54 && p.x<0.86) n=-n;
    vec3 col = debugNormal(n);
    fragColor=vec4(abs(y)<1.0 && abs(p.x)<1.48 ? col : vec3(0.055,0.07,0.1),1.0);
}
