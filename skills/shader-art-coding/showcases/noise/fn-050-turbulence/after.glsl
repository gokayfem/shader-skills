// Sentinel | sun through the mangroves
// @render time=1.2
const float TURN = 6.283185307;
const float FIBERS = 155.;
float bell(float x){return exp(-x*x);}
float rim(vec2 p){
    vec2 q=p*vec2(.96,1.39);
    return length(q)+.095*q.x*q.x*abs(q.y)-1.+.032*fbm(p*4.,4);
}
// Smaller circumorbital plates grow into larger cheek scales.
vec3 scute(vec2 p){
    float d=rim(p);
    float angle=atan(p.y*1.4,p.x+1e-7);
    vec2 q=vec2(44.*angle/TURN+1.7*d,log(1.+4.*max(0.,d-.046))*3.2);
    q+=.32*vec2(gradientNoise(6.*p),gradientNoise(8.*p+8.));
    vec2 id=floor(q);
    float a=8., b=8., seed=0.;
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 c=id+vec2(i,j);
        vec2 key=vec2(mod(c.x,44.),c.y);
        vec2 v=q-c-.5-.71*(hash22(key)-.5);
        float f=length(v);
        if(f<a){b=a;a=f;seed=hash12(key+16.);}
        else b=min(b,f);
    }
    float h=(1.-exp(-8.*(b-a)))*(.94-.64*a*a);
    float edge=smoothstep(.045,.094,d);
    float skin= .046*h*edge + .058*bell((d-.045)*21.) + .074*bell((d-.16)*7.);
    skin+=.004*fbm(p*45.,4)+.006*fbm(p*15.,3);
    return vec3(skin, mix(.38,seed,edge), mix(.8,h,edge));
}
vec3 hideColor(vec2 p,vec3 l,float d,float sun){
    vec2 k=vec2(.003,0.);
    vec3 s=scute(p);
    vec3 n=normalize(vec3(scute(p-k).x-scute(p+k).x,scute(p-k.yx).x-scute(p+k.yx).x,.006));
    float pigment=fbm(p*2.5,5)+.27*s.y+.14*gradientNoise(30.*p);
    vec3 al=mix(vec3(.009,.029,.039),vec3(.073,.26,.21),smoothstep(-.26,.42,pigment));
    al=mix(al,vec3(.58,.33,.105),smoothstep(.4,.63,pigment+.21*bell((d-.14)*9.)));
    float shine=max(0.,dot(n,normalize(l+vec3(0,0,1))));
    float ao=.17+.83*smoothstep(.0,.69,s.z);
    float key=(.42+.92*sun)*(.68+.38*p.y);
    vec3 lit=al*(vec3(.16,.24,.31)+key*max(dot(n,l),0.)*vec3(1.3,1.,.68));
    lit+=vec3(.65,.85,1.)*(.25*pow(shine,14.)+.88*pow(shine,95.))*key;
    // Trace the brow height along the key for a short soft cast shadow.
    float block=0.;
    for(int j=1;j<=4;j++){
        float stepLen=.029*float(j);
        float rise=scute(p+l.xy*stepLen).x-s.x;
        block=max(block,smoothstep(-.24,.29,rise/stepLen-l.z));
    }
    lit*=1.-.69*block;
    return ao*lit*(.36+.64*smoothstep(.0,.048,d));
}
// Crossfade the angular chart away from its branch cut.
float folds(float x,float u,float freq){
    float t=turbulence(vec2(freq*x,u),5);
    if(x>.8)t=mix(t,turbulence(vec2(freq*(x-1.),u),5),smoothstep(.8,1.,x));
    return t;
}
vec3 iris(vec2 p,float aperture,float sun){
    float r=length(p);
    vec2 axes=vec2(aperture,.605);
    float edge=length(p/axes)-1.;
    vec3 black=vec3(.001,.0016,.0022);
    if(edge<-.04||r>1.04)return black;
    // Follow material points on nested ellipses between sphincter and limbus.
    float lo=0.,hi=1.;
    for(int i=0;i<13;i++){
        float mid=.5*(lo+hi);
        if(length(p/mix(axes,vec2(1.),mid))>1.)lo=mid;else hi=mid;
    }
    float u=.5*(lo+hi);
    vec2 v=p/mix(axes,vec2(1.),u);
    float x=.5+atan(v.y,v.x+1e-7)/TURN;
    vec2 tissue=vec2(v.x,v.y)*(.56+u);
    float m=fbm(tissue*6.,4);
    x=fract(x+.005*m);
    float t=folds(x,u*3.,36.);
    float f=folds(fract(x+.0015*t),u*2.2,FIBERS);
    float ring=u+.24*t+.11*m;
    float spots=fbm(tissue*23.,4);
    float cord=bell((ring-.42)*25.);
    float density=.24+1.22*t+1.65*f+spots*.42;
    density*=1.-.82*smoothstep(.27,.5,spots+.38*m);
    density*=1.-.76*cord;
    density+=.88*bell((ring-.462)*53.)+.48*bell((ring-.22)*42.);
    vec3 col=mix(vec3(.26,.058,.014),vec3(1.,.53,.122),smoothstep(.1,.58,ring+.3*m));
    col=mix(col,vec3(.09,.25,.21),smoothstep(.58,1.,ring+.33*m));
    col*=density*density*(.36+.77*sun)*(.58-.39*p.y+.22*p.x);
    col*=smoothstep(.0,.085,u+.012*spots)*(1.-smoothstep(.77,1.,r+.06*m));
    return black+col;
}
vec3 glassLight(vec2 p,float sun,float sway){
    vec3 n=normalize(vec3(p*.81,sqrt(max(.01,1.-.6561*dot(p,p)))));
    vec3 ray=reflect(vec3(0,0,-1),n);
    vec2 q=ray.xy+vec2(.05*sway,0.);
    float leaves=fbm(q*5.+ray.z,6);
    float sky=smoothstep(.18,.54,q.y+.49*leaves-.12*q.x);
    float gap=smoothstep(-.19,.02,leaves+.17*ray.z);
    vec2 h=q-vec2(-.48,.55);
    float light=length(h);
    vec3 env=vec3(.35,.62,.87)*(.035+.35*gap)*sky*(.54+.46*q.y);
    env+=vec3(1.,.86,.65)*(.32*bell(light*4.)+6.*bell(light*15.)+22.*bell(light*42.))*(.12+gap);
    float glitter=smoothstep(.21,.42,leaves+.2*gradientNoise(q*21.));
    env+=vec3(.85,.95,1.)*sky*glitter*(.23+4.*bell(light*3.8));
    return env*(.22+.68*sun)*(.48+2.*pow(1.-n.z,2.));
}
vec3 scene(vec2 p,float phase){
    float sun=.5-.5*cos(phase);
    vec3 l=normalize(vec3(-.7+.14*sin(phase),.85,.62));
    p=mat2(.985,-.173,.173,.985)*p;
    p.x+=.09;
    float d=rim(p);
    vec3 col=vec3(0.);
    if(d>-.008)col=hideColor(p,l,d,sun);
    if(d<.008){
        vec2 q=(p-vec2(.052*sin(phase),.014*cos(phase)))*.993;
        vec3 eye=iris(q,.225+.106*cos(phase-.37),sun);
        eye*=1.-.93*smoothstep(-.26,.0,d+.11*p.y);
        eye+=glassLight(q,sun,sin(phase))*(1.-smoothstep(-.16,.01,d));
        col=mix(eye,col,smoothstep(-.004,.004,d));
    }
    col+=vec3(.65,.79,.84)*bell((d+.009)*311.)*smoothstep(.21,.73,-p.y+.56*gradientNoise(p*17.));
    return tonemapAgXPunchy(col*2.1*exp(-.52*dot(p,p)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 color=vec3(0.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float blur=.017*smoothstep(1.08,1.95,length(uv+vec2(.16,0.)));
    int samples=blur>.0003 ? 16 : 4;
    for(int i=0;i<16;i++){
        if(i>=samples)break;
        vec2 offset=vec2(i%2,(i/2)%2)*.5-.25;
        float theta=float(i)*2.399963;
        vec2 disk=sqrt((float(i)+.5)/float(samples))*vec2(cos(theta),sin(theta));
        color+=scene(uv+2.*offset/iResolution.y+disk*blur,TURN*fract(iTime/3.))/float(samples);
    }
    fragColor=vec4(linearToSrgb(color)+ditherTPDF(fragCoord,0),1.);
}
