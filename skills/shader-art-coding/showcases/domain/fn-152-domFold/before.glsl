// New baseline. A single ring and dot reflected across the moving pale line.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a=.45*sin(TAU*iTime/3.);
    vec3 n=vec3(cos(a),sin(a),0.);
    vec3 p=vec3(uv,0.);
    vec3 q=domFold(p,n);
    vec2 v=vec2(dot(q,n),dot(q.xy,vec2(-n.y,n.x)));
    float d=length(v-vec2(.67,.13));
    float aa=2./iResolution.y;
    vec3 c=mix(vec3(.09,.13,.19),vec3(.14,.2,.26),smoothstep(-aa,aa,dot(p,n)));
    c+=.45*(1.-smoothstep(.003,.003+aa,v.x));
    float band=abs(d-.36)-.054;
    band=min(band,length(v-vec2(.43,-.4))-.085);
    c=mix(c,vec3(1.,.66,.22),1.-smoothstep(-aa,aa,band));
    fragColor=vec4(c,1.);
}
