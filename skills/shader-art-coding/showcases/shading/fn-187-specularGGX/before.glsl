// New baseline. Three finishes on one curved gold sample.
// @render time=0.25
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c = vec3(0.025);
    if(abs(p.x)<1.45 && abs(p.y)<0.64){
        float y = p.y/0.72;
        vec3 n = vec3(0.0,y,sqrt(1.0-y*y));
        float phase = 6.2831853*fract(iTime/3.0);
        vec3 l = normalize(vec3(0.0,1.4*sin(phase),1.0));
        float roughness = p.x < -0.48 ? 0.18 : (p.x < 0.48 ? 0.36 : 0.6);
        vec3 f0 = vec3(0.98,0.54,0.17);
        c = 0.045*f0 + 0.42*specularGGX(n,vec3(0,0,1),l,roughness,f0);
    }
    fragColor = vec4(linearToSrgb(tonemapAgX(c)),1.0);
}
