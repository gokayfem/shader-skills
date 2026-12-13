// New baseline. Offset seeds straddle the faint sector boundaries.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float n = 9.0, aa = 2.0/iResolution.y;
    vec2 ids = domPolarPair(p,n);
    float d = 10.0, winner = 0.0;
    for(int i=0;i<2;i++) {
        float id = ids[i];
        vec2 q = domPolarSector(p,id,n);
        float wave = sin(TAU*(iTime/3.0-id/n));
        q -= vec2(0.59+0.1*wave,0.18);
        float seed = length(vec2(q.x*0.56,q.y))-0.099;
        if(seed<d){ d=seed; winner=id; }
    }
    vec2 u = domPolarSector(p,ids.x,n);
    float edge = abs(dot(vec2(u.x,abs(u.y)),vec2(sin(PI/n),-cos(PI/n))));
    vec3 col = vec3(0.05,0.09,0.13)+0.16*(1.0-smoothstep(0.0,aa,edge));
    col = mix(col,mix(vec3(1.0,0.27,0.15),vec3(1.0,0.85,0.4),winner/n),
              1.0-smoothstep(-aa,aa,d));
    fragColor=vec4(col,1.0);
}
