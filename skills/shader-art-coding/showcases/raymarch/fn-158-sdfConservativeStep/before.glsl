// New baseline • a thin ceramic sleeve sampled on a cubic lattice.
// @render time=1.2
#define DEBUG_MODE 0 // 4 shows accumulated near-band visits
const float H = .032;
float sleeve(vec3 p){
    vec2 q=abs(vec2(length(p.xz)-.76,p.y))-vec2(.029,.58);
    return length(max(q,0.))+min(max(q.x,q.y),0.)-.009;
}
float volume(vec3 p){
    vec3 cell=floor(p/H), f=fract(p/H);
    float d=0.;
    for(int i=0;i<8;i++){
        vec3 b=vec3(i&1,(i>>1)&1,i>>2);
        vec3 w=mix(1.-f,f,b);
        d+=w.x*w.y*w.z*sleeve((cell+b)*H);
    }
    return d;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float a=.46+.4*sin(6.2831853*iTime/3.);
    vec3 up=vec3(0,cos(a),sin(a)), rd=vec3(0,sin(a),-cos(a));
    vec3 ro=(vec3(uv.x,0,0)+up*uv.y)*1.24-2.*rd;
    float t=.8, visits=0.;
    vec3 col=vec3(.021,.031,.052);
    for(int i=0;i<150;i++){
        vec3 p=ro+t*rd;
        float d=volume(p);
        float advance=sdfConservativeStep(d,.84,H,.0004);
        if(advance==0.){
            vec2 e=vec2(.007,0);
            vec3 n=normalize(vec3(volume(p+e.xyy)-volume(p-e.xyy),
                                  volume(p+e.yxy)-volume(p-e.yxy),
                                  volume(p+e.yyx)-volume(p-e.yyx)));
            col=vec3(.12,.62,.8)*(.13+max(dot(n,normalize(vec3(-.5,.8,-.4))),0.));
            if(DEBUG_MODE==4) col=mix(vec3(.02,.1,.4),vec3(1,.4,.05),min(visits/12.,1.));
            break;
        }
        if(d<1.5*H) visits++;
        t+=advance;
        if(t>3.2) break;
    }
    fragColor=vec4(linearToSrgb(col),1);
}
