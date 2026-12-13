// New baseline — left: valid, middle: singular, right: crossing the cap.
// @render time=0.65
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float unit = iResolution.y / 540.0;
    vec2 p = (fragCoord - 0.5*iResolution.xy)/unit;
    float phase = 6.2831853*fract(iTime/3.0);
    vec3 col = vec3(0.014,0.025,0.04);
    for(int i=0;i<3;i++){
        vec2 q = p-vec2(295.0*float(i-1),0.0);
        float major = i==2 ? 48.0 + 18.0*sin(phase) : 42.0;
        vec2 u = vec2(cos(phase),sin(phase))*major;
        vec3 C = vec3(u.x*u.x,u.x*u.y,u.y*u.y)+vec3(225,0,225);
        if(i==1) C = vec3(900.0);
        C *= unit*unit;
        bool ok = splatValidCov2D(C,2500.0*unit*unit);
        if(ok){
            vec3 K = C.zyx*vec3(1,-1,1)/(C.x*C.z-C.y*C.y);
            col += vec3(0.2,1.0,0.8)*splatEval2D(q*unit,K);
        }
        float ring = abs(length(q)-139.0);
        col += (ok ? vec3(0.06,0.45,0.35) : vec3(0.93,0.14,0.05))*
               (1.0-smoothstep(1.0,2.3,ring));
    }
    fragColor = vec4(linearToSrgb(col),1);
}
