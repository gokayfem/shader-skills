// New baseline — uneven lamellae. The blue halo extends across sector edges.
float mark(vec2 p, float id, float n, float phase) {
    vec2 q = domPolarSector(p,id,n);
    float tip = .72 + .11*sin(phase+id*TAU*3.0/n);
    q.y -= .085*(q.x-.25)*cos(id*2.0);
    q.x -= clamp(q.x,.29,tip);
    return length(q)-.042;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float n = 14.0;
    vec2 ids = domPolarPair(p,n);
    float t = TAU*fract(iTime/3.0);
    float d = min(mark(p,ids.x,n,t),mark(p,ids.y,n,t));
    float aa = 1.0/iResolution.y;
    vec3 col = vec3(.025,.05,.1)+vec3(.02,.41,.58)*exp(-17.0*abs(d));
    fragColor = vec4(mix(vec3(1.0,.86,.55),col,smoothstep(-aa,aa,d)),1.0);
}
