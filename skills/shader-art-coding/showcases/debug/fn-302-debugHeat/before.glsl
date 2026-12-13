// New baseline — normalized horizontal ramp and moving sample.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p=fragCoord/iResolution.xy;
    float x=0.5+0.5*sin(TAU*iTime/3.0);
    float t=clamp((p.x-0.1)/0.8,0.0,1.0);
    vec3 c=debugHeat(t);
    if(abs(p.y-0.5)>0.16) {
        c=vec3(0.045);
        if(abs(p.x-0.1-0.8*x)<0.002 && abs(p.y-0.5)<0.21) c=vec3(1.0);
        if(p.y<0.26 && p.y>0.19 && abs(p.x-0.5)<0.08) c=debugHeat(x);
    }
    fragColor=vec4(c,1.0);
}
