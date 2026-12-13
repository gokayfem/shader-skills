// New baseline — a moving occluder over a history-age strip.
// @render time=0.85
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 p = fragCoord / iResolution.xy;
    float frame = floor(mod(iTime,3.0)*60.0);
    float age = 48.0;
    bool covered = false;
    for(int i=47;i>=0;--i){
        float f = mod(frame-float(i),180.0);
        covered = abs(p.x-(1.2*f/180.0-0.1)) < 0.045;
        age = temporalHistoryAge(age,!covered,f==0.0,48.0);
    }
    vec3 c = mix(vec3(1.0,0.32,0.04),vec3(0.05,0.28,0.42),(age-1.0)/47.0);
    if(covered) c=vec3(0.93);
    if(abs(p.y-0.5)>0.28) c=vec3(0.025,0.05,0.09);
    fragColor=vec4(c,1.0);
}
