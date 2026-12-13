// New baseline — one regular octahedron under a moving light.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 eye = vec3(1.35,0.83,3.3);
    vec3 f = normalize(-eye);
    vec3 r = normalize(cross(f,vec3(0,1,0)));
    vec3 ray = normalize(3.0*f + uv.x*r + uv.y*cross(r,f));
    vec3 col = vec3(.03,.05,.08);
    float s = 1.0;
    float a = 6.2831853*fract(iTime/3.0);
    float t = 0.0;
    for(int i=0;i<90;i++){
        vec3 p = eye+t*ray;
        float d = sdOctahedron(p,s);
        if(d < .0002){
            vec3 n = normalize(sign(p));
            vec3 light = normalize(vec3(cos(a),.8+.3*sin(a),.7));
            col = vec3(.12,.6,.75)*(.15+.85*max(dot(n,light),0.0));
            break;
        }
        t += d;
        if(t>6.0) break;
    }
    fragColor=vec4(linearToSrgb(col),1);
}
