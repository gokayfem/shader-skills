// New baseline — a single magnetic cusp under a moving strip light.
#define DEBUG_MODE 0 // 2 shows the unit normal
vec2 map(vec3 p) {
    float cone = (length(vec3(p.xz,0.06)) + 0.5*p.y - 0.52)*0.89;
    float h = max(0.25-abs(cone-p.y),0.0);
    return vec2(min(cone,p.y)-h*h,1.0);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro = vec3(0,1.85,3.3);
    vec3 rd = cameraRay(cameraMatrix(ro,vec3(0,.38,0),0.),uv,2.6);
    float t = raymarch(ro,rd,.1,30.,1.).x;
    vec3 col = vec3(.03,.05,.08);
    if(t>0.0){
        vec3 p = ro+t*rd;
        vec3 n = calcNormal(p,0.0005*t);
        vec3 l = normalize(vec3(sin(6.2831853*iTime/3.),.7,.5));
        col += vec3(.14,.38,.53)*max(dot(n,l),0.);
        col += vec3(pow(max(dot(reflect(rd,n),l),0.),35.));
#if DEBUG_MODE == 2
        col = .5+.5*n;
#endif
    }
    fragColor = vec4(linearToSrgb(col),1.);
}
