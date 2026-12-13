// Pele's skin — a pressure surge along the edge of a basalt raft.
// @render time=0.6
const float RELIEF = .29;
const float WIDTH = .33;
const float APERTURE = .013;
const int SAMPLES = 20;
float phase;

float channel(vec2 p) {
    return p.y-.58*p.x+.18*sin(3.4*p.x+.6)+.07*sin(6.*p.x)-.11;
}
float surge(vec2 p) {
    return sin(phase+2.6*p.x+.5*sin(p.y*4.-phase));
}
// The field returns altitude, crust thickness proxy and local pressure.
vec3 bank(vec2 p) {
    float wave = surge(p);
    float d = channel(p);
    vec2 q = p+vec2(4.2,7.1);
    q += .145*vec2(gradientNoise(q*2.),gradientNoise(q*2.+13.));
    q += .032*vec2(gradientNoise(q*11.),gradientNoise(q*11.+13.));
    float b = billowFbm(q,5);
    float edge = abs(d)+.28*(b-.35)+.043*gradientNoise(9.*p);
    float solid = smoothstep(.025,WIDTH+.065*wave,edge);
    float h = (.028+.017*wave)*(1.-solid)+solid*(.04+RELIEF*b);
    return vec3(h,solid*b,wave);
}
// Two advected patches exchange places at zero opacity.
float current(vec2 p) {
    float t=phase/6.2831853;
    vec2 q=vec2(p.x*3.8,channel(p)*15.);
    q.y+=1.24*gradientNoise(q*.39);
    float a=fbm(q+vec2(2.8*t,0.),4);
    float b=fbm(q+vec2(2.8*fract(t+.5),0.),4);
    return mix(a,b,.5+.5*cos(phase));
}
float detail(vec2 p,float rock,float px) {
    vec2 q = p*22.;
    float scoria = fbmLod(q,4,px*22.);
    float folds = abs(gradientNoise(q*.53+.61*scoria));
    return mix(.018*current(p),.022*scoria+.028*folds,rock);
}
float altitude(vec2 p,float rock,float px) {
    return bank(p).x+detail(p,rock,px);
}
vec3 exposeRock(vec2 uv,vec2 lens) {
    vec2 base = uv*vec2(1.13,2.24)/(1.-.47*uv.y);
    vec2 slope = (base+vec2(0.,3.95))/2.2;
    base += lens*(base.y-.14);
    slope += lens;
    float px = 2.3/iResolution.y/(1.-.47*uv.y);
    float z=.39, high=z;
    vec2 p;
    vec3 s;
    // Project the first raised lip in front of the channel.
    for(int i=0;i<90;i++) {
        p=base-z*slope;
        s=bank(p);
        float gap=z-s.x;
        if(gap<.00035) break;
        high=z;
        z-=clamp(gap*.22,.0006,.012);
    }
    // Refine crossings on steep, backlit silhouettes.
    if(z<s.x){
        for(int i=0;i<5;i++){
            float mid=.5*(z+high);
            if(mid>bank(base-mid*slope).x) high=mid;
            else z=mid;
        }
        p=base-z*slope;
        s=bank(p);
    }
    float rock=smoothstep(.04,.21,s.y);
    vec2 e=vec2(px*.73,0.);
    vec3 n=normalize(vec3(altitude(p-e,rock,px)-altitude(p+e,rock,px),
                          altitude(p-e.yx,rock,px)-altitude(p+e.yx,rock,px),2.*e.x));
    vec3 v=normalize(vec3(-slope,1.));
    vec3 l=normalize(vec3(-.68,.88,.46));
    float shadow=1.,ao=0.,bounce=0.;
    for(int j=0;j<8;j++){
        float r=.022*exp2(.68*float(j));
        float delta=bank(p+l.xy*r).x-s.x;
        shadow=min(shadow,smoothstep(.14,.72,l.z-delta/r+.19));
        vec2 dir=vec2(cos(float(j)*2.4),sin(float(j)*2.4));
        vec3 o=bank(p+dir*r);
        ao+=clamp((o.x-s.x)/r,0.,1.);
        bounce+=max(.0,dot(n,normalize(vec3(dir,(o.x-s.x)/r)))+.12)
                *exp(-14.*o.y-2.*r);
    }
    float grain=fbmLod(p*62.,3,px*62.);
    float clinker=detail(p,1.,px);
    float flow=current(p);
    float skin=smoothstep(.025,.29,flow+.12*grain);
    float heat=clamp(.83+.13*s.z-.67*skin-.18*flow-6.7*s.y-13.*clinker*rock+.1*grain,0.,1.);
    float split=abs(gradientNoise(p*5.+clinker*8.+grain*.042));
    heat=max(heat,.52*exp(-85.*split-3.*s.y));
    vec3 ember=vec3(18.*heat*heat,4.9*pow(heat,5.6),.21*pow(heat,9.));
    float spec=pow(max(.0,dot(n,normalize(v+l))),48.);
    float ash=clamp(.45+grain+.5*fbm(p*4.,3)+14.*clinker,.08,1.);
    vec3 sky=vec3(.18,.235,.31)*(.05+.17*n.z*n.z+shadow*(max(.0,dot(n,l))*ash+6.*spec));
    vec3 fire=vec3(1.1,.096,.01)*(.56*bounce+.08*exp(-5.*abs(channel(p))));
    // Warm scatter from the exposed strip, strongest over the open flow.
    float veil=exp(-5.8*abs(channel(p)))*(.76+.24*s.z);
    vec3 col=(sky+fire)*exp(-.84*ao)+ember+vec3(.32,.048,.004)*veil;
    return col+vec3(.045,.021,.018)*smoothstep(.6,4.,base.y);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    phase=6.2831853*fract(iTime/3.);
    vec3 col=vec3(0.);
    for(int i=0;i<SAMPLES;i++){
        float a=float(i)*2.4+6.2831853*hash12(fragCoord);
        vec2 disc=vec2(cos(a),sin(a))*sqrt((float(i)+.5)/float(SAMPLES));
        vec2 uv=(2.*(fragCoord+.59*disc)-iResolution.xy)/iResolution.y;
        vec3 c=exposeRock(uv,APERTURE*disc);
        c*=.81/(1.+.36*dot(uv,uv));
        col+=mix(tonemapAgX(c),1.-exp(-c),.72);
    }
    fragColor=vec4(linearToSrgb(col/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
