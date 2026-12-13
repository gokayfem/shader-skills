// New baseline — one row of blades under a travelling pressure field.
// @render time=1.2
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float t = 6.2831853*fract(iTime/3.0);
    vec3 col = vec3(.018,.035,.053);
    for(int i=-6;i<=6;i++) {
        float x = float(i)*.24;
        float pressure = 1.0-smoothstep(.12,.59,abs(x-1.12*sin(t)));
        vec2 breeze = vec2(.18*sin(t*2.0+x*3.0),.06*cos(t+x));
        vec4 pose = foliageCombineWindContact(breeze,.84*sin(t+x),
                         pressure*vec2(.34,-.16),pressure);
        float h = (p.y+.52)/(1.12-.51*pose.w+pose.y);
        if(h<0.0 || h>1.0) continue;
        float u = p.x-x-pose.x*h*h;
        float width = .066*sqrt(1.0-h)*cos(.44+pose.z*h);
        vec3 leaf = mix(vec3(.15,.68,.39),vec3(1.0,.49,.08),pose.w);
        col = mix(col,leaf*(.48+.52*h+.17*step(0.0,u)),
                  1.0-smoothstep(width,width+2.0/iResolution.y,abs(u)));
    }
    fragColor = vec4(linearToSrgb(col),1.0);
}
