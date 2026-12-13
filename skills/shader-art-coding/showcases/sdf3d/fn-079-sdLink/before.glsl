// New baseline. Move the semicircular ends apart without changing the bore.
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float le=.43+.19*cos(6.2831853*iTime/3.);
    vec3 ray=normalize(vec3(.12,.32,-1.));
    vec3 p=vec3(uv.yx,0.)-ray*2.;
    vec3 col=vec3(.025,.042,.06);
    for(int i=0;i<80;i++){
        float d=sdLink(p,le,.55,.145);
        if(d<.0004){
            vec3 c=vec3(0.,clamp(p.y,-le,le),0.);
            c.xy+=.55*normalize(p.xy-c.xy);
            vec3 n=normalize(p-c);
            col=vec3(.13,.57,.71)*(.15+.85*max(0.,dot(n,normalize(vec3(.6,-.5,1.)))))+
                .32*pow(max(0.,dot(n,normalize(vec3(.2,-.45,1.)))),28.);
            break;
        }
        if(d>4.)break;
        p+=ray*d;
    }
    fragColor=vec4(linearToSrgb(col),1.);
}
