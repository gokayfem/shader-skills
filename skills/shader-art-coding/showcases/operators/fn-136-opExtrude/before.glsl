// New baseline — a notched piano key blank. Only the half-length changes.
vec2 map(vec3 p) {
    float d2 = sdBox(p.xy, vec2(.65,1.22));
    d2 = max(d2, -sdBox(vec2(abs(p.x)-.65,p.y-.85),vec2(.23,1.0)));
    return vec2(opExtrude(p,d2,.32+.23*cos(6.2831853*iTime/3.0)),1.);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 rd=normalize(vec3(-.6,1.,-1.2));
    vec3 right=normalize(cross(rd,vec3(0,0,1)));
    vec3 ro=1.65*(right*uv.x+cross(right,rd)*uv.y)-rd*3.;
    vec3 col=vec3(.033,.043,.059);
    vec3 hit=raymarch(ro,rd,1.,6.,1.);
    if(hit.x>0.) {
        vec3 n=calcNormal(ro+hit.x*rd,.003);
        col=vec3(.92,.64,.28)*(.21+.85*max(dot(n,normalize(vec3(-.2,-.5,1))),0.));
    }
    fragColor=vec4(linearToSrgb(col),1.);
}
