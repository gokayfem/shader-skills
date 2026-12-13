// New baseline. Equal-area needles under a breathing isotropic filter.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float t = 6.2831853 * fract(iTime/3.0);
    float px = iResolution.y/540.0;
    vec2 p = (fragCoord-.5*iResolution.xy)/px;
    float light = 0.0;
    for(int i=-5;i<=5;i++){
        float a = float(i)*.23+.35*sin(t);
        vec2 u = vec2(cos(a),sin(a));
        vec3 cov = px*px*(vec3(.09,0.,.09)+225.*u.xxy*u.xyy);
        float gain;
        vec4 f = splatClampFootprint(cov,.25+3.*(1.-cos(t)),1.e6,gain);
        vec2 d = px*(p-vec2(74.*float(i),76.*sin(a)));
        if(length(d)<f.w)
            light += gain*exp(-.5*dot(f.xyz,d.xxy*d.xyy*vec3(1.,2.,1.)));
    }
    fragColor = vec4(linearToSrgb(vec3(.004,.011,.023)+light*vec3(.55,1.,1.5)),1.);
}
