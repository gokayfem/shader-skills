// New baseline — lattice values and their C2 reconstruction.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p=(2.0*fragCoord-iResolution.xy)/iResolution.y*2.5;
    float phase=6.2831853*fract(iTime/3.0);
    p+=0.48*vec2(cos(phase),sin(phase));
    vec2 i=floor(p), f=fract(p);
    vec2 w=quinticFade(f);
    float lower=mix(hash12(i),hash12(i+vec2(1,0)),w.x);
    float upper=mix(hash12(i+vec2(0,1)),hash12(i+vec2(1)),w.x);
    float field=mix(lower,upper,w.y);
    vec2 d=min(f,1.0-f);
    float px=5.0/iResolution.y;
    vec3 c=mix(vec3(.015,.055,.15),vec3(.96,.67,.23),field);
    c*=.75+.25*smoothstep(0.,1.4*px,min(d.x,d.y));
    c=mix(vec3(1),c,smoothstep(.026,.026+px,length(d)));
    fragColor=vec4(c,1);
}
