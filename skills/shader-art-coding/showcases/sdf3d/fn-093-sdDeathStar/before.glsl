// New baseline | one spherical scoop. Vary its separation over three seconds.
vec2 map(vec3 p){
    float d=1.04+0.20*cos(6.2831853*iTime/3.0+.31);
    vec3 q=vec3(dot(p,vec3(.6,0,.8)),p.y,dot(p,vec3(-.8,0,.6)));
    return vec2(sdDeathStar(q,1.0,.79,d),1.0-length(q)-.0004);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 p=vec3(uv*1.27,1.1);
    vec3 c=vec3(.026,.043,.07);
    for(int i=0;i<100;i++){
        vec2 h=map(p);
        if(h.x<.00025){
            vec2 e=vec2(.0002,0);
            vec3 n=normalize(vec3(map(p+e.xyy).x,map(p+e.yxy).x,map(p+e.yyx).x)-h.x);
            vec3 base=h.y<0.0?vec3(.15,.5,.63):vec3(.95,.38,.085);
            c=base*(.2+.8*max(0.,dot(n,normalize(vec3(.45,.8,.55)))));
            break;
        }
        p.z-=h.x;
        if(p.z< -1.1)break;
    }
    fragColor=vec4(linearToSrgb(c),1.);
}
