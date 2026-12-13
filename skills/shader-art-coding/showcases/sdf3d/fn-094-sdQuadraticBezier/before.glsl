// New baseline — one flexing tube, orthographic view.
float tube(vec3 p) {
    float phase = 6.2831853 * fract(iTime / 3.0);
    vec3 A = vec3(-1.24,-0.50,0.0);
    vec3 B = vec3(0.0,1.30+0.45*sin(phase),0.65*cos(phase));
    vec3 C = vec3(1.24,-0.50,0.1);
    return sdQuadraticBezier(p,A,B,C)-0.105;
}
void mainImage(out vec4 color, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 p = vec3(uv,1.0);
    vec3 rgb = vec3(0.025,0.045,0.055);
    for(int i=0;i<64;i++){
        float d = tube(p);
        if(d<0.0005){
            vec2 e = vec2(0.001,0.0);
            vec3 n = normalize(vec3(tube(p+e.xyy),tube(p+e.yxy),tube(p+e.yyx))-d);
            rgb = vec3(0.95,0.12,0.17)*(0.18+max(dot(n,normalize(vec3(-1,2,1))),0.0));
            break;
        }
        p.z -= d;
        if(p.z < -1.0) break;
    }
    color = vec4(linearToSrgb(rgb),1);
}
