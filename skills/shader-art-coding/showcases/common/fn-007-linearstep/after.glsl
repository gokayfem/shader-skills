// AFTER THE SQUALL — barred cover feather on wet slate
// @render time=1.15
#define DEBUG_MODE 0  // 5 source visibility
#define AA 3
const float PERIOD = 3.0;
const float HALF_WIDTH = .36;
const float SWEEP = .87;
const float TURN = 6.2831853;

float grain(float x){return valueNoise(vec2(x,18.7));}
float sqK(float x){return x*x;}
float arc(float x){return .066-.074*x*x+.018*sin(3.*x);}
float breadth(float x,float side){
    float u=clamp((x+1.19)/2.82,0.,1.);
    return (.51+.07*side)*pow(max(0.,4.*u*(1.-u)),.64)*(1.08-.24*u);
}
// Projected visible fraction of a uniform strip behind a straight edge.
float visibleKey(vec2 p,float phase){
    float s=p.x-.42*p.y-SWEEP*cos(phase);
    return linearstep(-HALF_WIDTH,HALF_WIDTH,s);
}
vec3 slate(vec2 p,float phase){
    vec2 q=mat2(.76,.65,-.65,.76)*p;
    q.y+=.027*fbm(q*3.,4);
    float strata=fbm(q*vec2(4.,28.),5);
    float rough=fbm(q*vec2(78.,145.),3);
    float chips=valueNoise(q*vec2(147.,321.));
    float mica=smoothstep(.78,.98,chips)*smoothstep(.05,.45,rough);
    vec3 bed=mix(vec3(.008,.014,.021),vec3(.052,.061,.063),.53+strata);
    bed*=exp(rough*.81+.54*fbm(q*3.,4));
    bed+=mica*.14;
    // Vane rises off stone toward the tip. Shadow penumbra grows with height.
    float h=.035+.08*smoothstep(-1.1,1.3,p.x);
    vec2 k=p-vec2(.56,-.95)*h;
    float y=k.y-arc(k.x);
    float d=max(abs(y)-breadth(k.x,sign(y))+.02,max(-1.11-k.x,k.x-1.63));
    float shaft=length(vec2(p.x-clamp(p.x,-1.6,1.59),p.y-arc(p.x)+.028))-.025;
    float occ=(.13+.87*smoothstep(-h,h,d))*(.23+.77*smoothstep(-.02,.055,shaft));
    float pool=exp(-.46*dot(p-vec2(-.3,.6),p-vec2(-.3,.6)));
    return bed*(vec3(.21,.36,.5)+visibleKey(p,phase)*vec3(1.9,1.45,1.05)*occ)*(.21+pool)*sqrt(occ);
}
// Loose down. Each strand has its own root, length, curl and lag.
vec4 fluff(vec2 p,float phase,float px){
    vec4 sum=vec4(0.);
    for(int i=0;i<96;i++){
        vec3 seed=hash33(vec3(float(i),4.,7.));
        float side=i%2==0?1.:-1.;
        float base=-1.28+.52*seed.x;
        float span=.22+.53*seed.z;
        float t=(p.x-base)/span;
        if(t<=0.||t>=1.)continue;
        float curl=sin(6.*t+seed.x*8.+.32*sin(phase-3.*t));
        float path=(.25+.43*seed.y)*sqrt(t)*(.8+.23*curl)+.018*t*sin(phase-4.*t+seed.z);
        float d=abs(p.y-arc(base)-side*path);
        float a=(1.-smoothstep(.0,px+.0034*(1.-t),d))*(1.-t*t);
        sum=mix(sum,vec4(mix(vec3(.045,.039,.038),vec3(.61,.46,.32),seed.z),1.),a);
    }
    return sum;
}
vec3 plumage(vec2 p,vec3 bed,float phase,float px){
    float x=p.x,y=p.y-arc(x),r=abs(y),side=sign(y);
    float w=breadth(x,side);
    float f=r/max(.005,w);
    float root=x-r*(.56+.39*r+.22*x)+.012*sin(12.*r+3.*x)*r;
    float id=111.*root+side*42.;
    id+=.84*grain(id*.12)+.25*grain(id*.42)+.2*sin(r*33.+root*7.);
    float hair=floor(id+.5);
    float seed=grain(hair*5.1);
    float comb=grain(.11*id);
    float rag=.034*grain(id)+.05*comb+.011*grain(id*2.);
    float gap=pow(grain(id*.35),10.)*.17;
    gap+=.18*exp(-sqK((id-93.)/1.4))+.22*exp(-sqK((id+117.)/1.1));
    float edge=r-w+.04-rag+gap;
    float vane=(1.-smoothstep(-px,px,edge))*smoothstep(-1.14,-.69,root+.18*seed+.11*comb-.08*grain(id*.36))*step(x,1.63);
    // Uneven transverse pigment bars, with an unpigmented terminal fringe.
    float stripe=root+.026*comb+.018*seed+.12*r*r;
    float bar=sin(15.*stripe+1.5*sin(3.*stripe)+side*.49+2.3*r*r+.41*sin(9.*stripe+3.*r));
    bar+=.14*grain(id*.3)-.19*sin(4.*stripe-6.*r);
    float blue=smoothstep(-.65,-.16,bar);
    float copper=smoothstep(.69,.76,stripe+.24*r);
    float sheen=exp(-sqK((r-.26+.15*x+.12*sin(x*4.+side)+.034*comb)*6.));
    vec3 black=vec3(.003,.005,.009);
    vec3 ink=mix(vec3(.009,.045,.21),vec3(.007,.455,.52),sheen);
    ink=mix(ink,vec3(.035,.21,.13),smoothstep(.57,1.,f));
    vec3 hue=mix(black,ink,blue);
    hue+=vec3(.28,.18,.07)*exp(-sqK((bar+.52)*7.))*smoothstep(.33,.78,comb);
    hue=mix(hue,vec3(.63,.147,.018)*(.54+.73*comb),copper);
    hue=mix(hue,vec3(.74,.56,.32),smoothstep(1.24,1.31,x-.45*r+.038*seed));
    hue=mix(vec3(.072,.048,.033),hue,smoothstep(-1.,-.55,stripe));
    float ridge=.5+.5*cos(TURN*id);
    float glint=pow(.5+.5*cos(TURN*(id-.19*side)),6.);
    float barbules=valueNoise(vec2(hair,r*193.+seed*31.));
    vec3 feather=hue*(.29+.86*ridge)*(.41+.87*seed+.42*barbules);
    feather+=vec3(.49,.74,.93)*(.012+.48*sheen)*glint*(.18+barbules);
    feather*= (.54+.44*smoothstep(.0,.16,r))*(1.-.38*side)*(.74+.46*comb);
    feather*=1.-.67*smoothstep(.68,1.04,f);
    feather*=.42+.77*smoothstep(.03,.37,f);
    feather*=.74+.35*grain(22.*root+3.*r)+.16*sin(11.*r+4.*x);
    feather+=vec3(.17,.22,.21)*smoothstep(.93,1.02,f)*seed*ridge;
    if(x<0.){
        vec4 down=fluff(p,phase,px);
        bed=bed*(1.-down.a)+down.rgb;
    }
    vec3 col=mix(bed,feather,vane);
    // Oval translucent rachis, dark groove and a longitudinal edge reflection.
    float radius=.002+.032*clamp((1.54-x)/3.,0.,1.)*(.91+.12*grain(14.*x));
    float dist=length(vec2(x-clamp(x,-1.59,1.54),y));
    float n=y/radius;
    vec3 horn=mix(vec3(.62,.41,.183),vec3(.035,.012,.005),smoothstep(-1.3,-.24,x));
    horn*=.15+.92*exp(-sqK((n-.37)*1.6))+.41*exp(-sqK((n+.81)*6.));
    horn*=1.-.43*exp(-sqK((n+.27)*9.));
    horn+=vec3(.91,.77,.52)*exp(-sqK((n-.58)*8.))*(.16+.7*grain(x*5.));
    return mix(col,horn,1.-smoothstep(radius-px,radius+px,dist));
}
// Sessile droplets. Return normalized surface coordinates for the nearest cap.
vec2 cap(vec2 p,out float radius){
    vec3 drops[10]=vec3[10](vec3(.27,-.12,.116),vec3(.51,-.196,.043),
        vec3(.108,-.23,.027),vec3(.54,.21,.064),vec3(-.425,.32,.078),
        vec3(-.57,.27,.025),vec3(.662,.182,.021),vec3(.37,-.257,.014),
        vec3(-.26,.39,.017),vec3(.95,-.13,.037));
    vec2 nearQ=vec2(1000.);
    radius=.01;
    for(int i=0;i<10;i++){
        vec2 q=(p-drops[i].xy)/drops[i].z;
        if(dot(q,q)<dot(nearQ,nearQ)){ nearQ=q;radius=drops[i].z; }
    }
    return nearQ;
}
vec3 photo(vec2 p,float phase,float px){
    float key=visibleKey(p,phase);
    if(DEBUG_MODE==5)return vec3(key);
    float radius;
    vec2 q=cap(p,radius);
    float d=length(q);
    float z=sqrt(max(0.,1.-d*d));
    vec2 uv=p;
    if(d<1.) uv-=q*radius*(.38+.14*(1.-z));
    vec3 ambient=vec3(.105,.21,.36);
    vec3 sun=vec3(2.45,1.93,1.46)*key;
    vec3 light=ambient+sun;
    vec3 col=plumage(uv,slate(p,phase)/light,phase,px)*light;
    if(d<2.8){
        vec2 L=vec2(-.52,.854);
        float shadow=length(q+.51*L);
        col*=1.-.82*(1.-smoothstep(.61,1.41,shadow));
        float focus=exp(-sqK((shadow-.73)*10.)-sqK(dot(q,L.yx*vec2(1.,-1.))*1.9));
        col+=key*focus*(.05+col*3.8);
        if(d<1.){
            float fres=.02+.98*pow(1.-z,5.);
            vec3 refl=vec3(2.*z*q,2.*z*z-1.);
            float sky=smoothstep(.1,.65,refl.y);
            vec3 env=mix(vec3(.012,.019,.031),vec3(.6,.91,1.3),sky);
            vec2 h=refl.xy-vec2(-.47,.74);
            float windowLight=(1.-smoothstep(.12,.17,abs(h.x)))*(1.-smoothstep(.052,.081,abs(h.y)))*step(0.,refl.z);
            env+=windowLight*sun*135.;
            env+=vec3(7.,11.,15.)*exp(-sqK(length(refl.xy-vec2(.36,.84))*17.))*step(.0,refl.z);
            col*=.18+1.37*smoothstep(-.51,.8,-dot(q,L));
            col+=light*.19*exp(-sqK((d-.81)*9.)-sqK((dot(q,L)+.85)*3.));
            col*=.45+.55*smoothstep(.0,.42,z);
            col=mix(col,env,fres);
        }
    }
    return tonemapAgX(col*1.12);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0.);
    for(int j=0;j<AA;j++) for(int i=0;i<AA;i++){
        vec2 offset=(vec2(i,j)+.5)/float(AA)-.5;
        vec2 p=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        p=mat2(.957,-.29,.29,.957)*p;
        col+=photo(p,TURN*fract(iTime/PERIOD),1.5/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(col/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
