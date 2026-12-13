// New baseline — a cutaway view through a lattice of ceramic blocks.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    float a = 6.2831853*fract(iTime/3.0);
    vec3 s = vec3(1.5,1.15,2.0);
    vec3 ro = vec3(0.64+0.22*cos(a),0.48+0.12*sin(a),-2.9);
    vec3 rd = normalize(vec3(uv,2.1));
    float t = 2.0;
    vec3 col = vec3(0.02);
    for(int i=0;i<100;i++) {
        vec3 p = ro + rd*t;
        vec3 q = domRepeat(p,s);
        vec3 b = abs(q)-vec3(0.33,0.29,0.42);
        float d = length(max(b,0.0))-0.055;
        if(d<0.001) {
            vec3 n = normalize(max(b,0.0)*sign(q));
            col = vec3(0.24,0.66,0.82)*(0.28+max(dot(n,normalize(vec3(-1,2,-1))),0.0))*exp(-0.14*t);
            break;
        }
        t+=d;
        if(t>16.0) break;
    }
    fragColor = vec4(linearToSrgb(col),1);
}
