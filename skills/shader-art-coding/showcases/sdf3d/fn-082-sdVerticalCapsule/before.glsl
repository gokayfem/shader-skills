// New baseline — a fixed lower pole and a moving upper hemisphere.
float heightNow;
vec2 map(vec3 p) {
    return vec2(sdVerticalCapsule(p, heightNow, 0.42), 1.0);
}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    heightNow = 1.2 + 0.43*sin(6.2831853*mod(iTime,3.0)/3.0);
    vec3 p = vec3(1.42*uv + vec2(0,0.78),2);
    vec3 col = vec3(0.018,0.026,0.04);
    for(int i=0;i<80;i++){
        float d=map(p).x;
        if(d<0.0002){
            vec3 n=normalize(p-vec3(0,clamp(p.y,0.0,heightNow),0));
            col=vec3(0.04,0.48,0.61)*(0.15+max(0.0,dot(n,normalize(vec3(-1,1,1)))));
            break;
        }
        p.z-=d;
        if(p.z<0.0)break;
    }
    fragColor=vec4(linearToSrgb(col),1);
}
