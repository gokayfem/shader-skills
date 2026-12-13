// New baseline — a slit in a standing block. Only k varies.
// @render time=0.5
vec2 map(vec3 p) {
    vec3 q = p - vec3(-0.5,0.46,0.0);
    float d = sdBox(q,vec3(0.15,0.46,0.51));
    d = max(d,-sdBox(q,vec3(0.3,0.29,0.23)));
    return d < p.y ? vec2(d,1.0) : vec2(p.y,0.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro = vec3(2.2,3.2,3.8);
    vec3 rd = cameraRay(cameraMatrix(ro,vec3(0.0,0.22,0.0),0.0),uv,4.2);
    vec3 hit = raymarch(ro,rd,0.1,12.0,1.0);
    vec3 p = ro + hit.x*rd;
    vec3 n = calcNormal(p,0.001);
    vec3 light = normalize(vec3(-1.2,1.0,-0.48));
    float k = 20.0 - 12.0*cos(6.2831853*iTime/3.0);
    float visibility = softShadow(p+0.003*n,light,0.01,5.0,k);
    vec3 paint = mix(vec3(0.75),vec3(0.68,0.21,0.07),hit.y);
    fragColor = vec4(linearToSrgb(paint*(0.16+max(dot(n,light),0.0)*visibility)),1.0);
}
