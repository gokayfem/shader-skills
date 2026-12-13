// New baseline — solar aureole in a homogeneous aerosol layer.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (fragCoord - .5*iResolution.xy)/iResolution.y;
    float a = 2.0*PI*fract(iTime/3.0);
    vec2 sun = vec2(.34*cos(a), .12+.08*sin(a));
    float mu = dot(normalize(vec3(p,1.)),normalize(vec3(sun,1.)));
    float mie = phaseCornetteShanks(clamp(mu,-1.,1.), .8);
    vec3 c = vec3(.022,.065,.14)+vec3(1.,.56,.22)*mie;
    c += 20.*(1.-smoothstep(.014,.017,length(p-sun)));
    fragColor = vec4(linearToSrgb(tonemapAgX(c)),1.);
}
