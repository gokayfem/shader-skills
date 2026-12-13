// Low water | orthographic aerial study
// @render time=0.6
#define DEBUG_MODE 0
const float TAU_CAY = 6.283185307;
float n(vec2 p){return valueNoise(p);}
float reef(vec2 p){
    mat2 m=mat2(1.72,1.23,-1.23,1.72);
    float f=0.0, a=0.52;
    for(int i=0;i<5;i++){ f+=a*(n(p)-0.5); p=m*p+13.7; a*=0.53; }
    return f;
}
vec2 beach(float a){
    float x=cos(a), y=sin(a);
    float w=1.0+0.055*sin(5.0*a)+0.024*cos(9.0*a);
    return vec2(312.0*x-17.0,110.0*y*w*(1.0-0.78*x)+154.0*x*x+49.0*x-36.0);
}
// Rebuild an ideal nearest-seed record on a fine virtual raster.
float shore(vec2 p){
    vec2 a=beach(0.0), seed=a;
    float best=1e9, side=1.0;
    for(int i=1;i<=112;i++){
        vec2 b=beach(float(i)*TAU_CAY/112.0);
        vec2 e=b-a, v=p-a;
        vec2 q=a+e*clamp(dot(v,e)/dot(e,e),0.0,1.0);
        float d2=dot(p-q,p-q);
        if(d2<best){best=d2; seed=q;}
        if((a.y>p.y)!=(b.y>p.y)){
            if(v.x<e.x*v.y/e.y) side=-side;
        }
        a=b;
    }
    vec2 center=floor(p*8.0)+8192.5;
    vec4 sampleJFA=vec4(floor(seed*8.0)+8192.5,1.0,side);
    return jfaDistance2D(center,sampleJFA,0.125);
}
float satC(float a){return clamp(a,0.,1.);}
mat2 turnC(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
// A crown has a coarse envelope with progressively smaller leaf clusters.
float crown(vec2 p){
    vec2 g=p/22.;
    float z=0.;
    for(int i=-1;i<=1;i++) for(int j=-1;j<=1;j++){
        vec2 k=floor(g)+vec2(i,j);
        vec2 v=g-k-.12-.76*hash22(k);
        float r=hash12(k+42.);
        z=max(z,(.65+.53*r)*sqrt(max(0.,1.-dot(v,v)*(2.6-1.55*r))));
    }
    return z;
}
float canopy(vec2 p){
    return crown(p)+.57*reef(.18*p)+.18*n(p*1.08);
}
vec3 grove(vec2 p,float d,vec3 c){
    float retreat=16.*smoothstep(97.,154.,p.x);
    float edge=d+retreat+48.+28.*reef(p*.029)+15.*reef(p*.12);
    float z=canopy(p);
    float cover=1.-smoothstep(-2.,2.,edge-22.*(z-.68));
    vec2 sun=vec2(-.84,.54);
    float shade=0.;
    // The bluff varies slowly over the projected height of one tree.
    float endD=shore(p+sun*42.);
    for(int i=1;i<=28;i++){
        float s=float(i)*1.5;
        vec2 q=p+s*sun;
        float b=crown(q)+.09;
        float line=mix(d,endD,s/42.)+48.+16.*smoothstep(97.,154.,q.x)+28.*reef(q*.029)+6.*(n(q*.11)-.5)-22.*(b-.68);
        shade=max(shade,(1.-smoothstep(-6.,7.,line))*smoothstep(-.14,.37,b-.031*s));
    }
    c*=mix(vec3(1.),vec3(.17,.21,.28),shade);
    c*=.6+.4*smoothstep(-3.,14.,edge);
    float nearZ=canopy(p+sun*2.);
    float farZ=canopy(p+sun*10.);
    float lit=satC(.54+2.9*(z-nearZ))*smoothstep(-.21,.27,z-farZ+.12);
    float species=smoothstep(.1,.9,n(p*.041)+.22*reef(p*.21));
    vec3 leaf=mix(vec3(.026,.148,.056),vec3(.40,.48,.065),species);
    vec3 forest=vec3(.004,.014,.009)+leaf*(.09+.95*lit)*smoothstep(.2,1.1,z);
    return mix(c,forest,cover);
}
// Feathered fronds and the midrib highlight
vec2 palm(vec2 p,float id){
    float mask=0., light=0.;
    for(int i=0;i<11;i++){
        vec2 k=hash22(vec2(float(i),id*17.));
        vec2 q=turnC(id*19.+float(i)*2.40+.32*k.y)*p;
        float l=(23.+6.*k.x)*(1.-float(i)*.047);
        float v=satC(q.x/l);
        float x=q.y-v*v*(k.y-.5)*11.;
        float rib=sin(4.25*q.x-3.2*abs(x)+k.y*6.);
        float w=(2.65+1.45*k.x)*sqrt(max(0.,4.*v*(1.-v)));
        float m=satC(w*(.84+.24*rib)-abs(x)+.45)*satC(l-q.x)*satC(q.x+.5);
        light=mix(light,.22+.25*k.x+.019*float(i)+.10*rib+.22*smoothstep(-.35,.35,x)+.32*exp(-abs(x)*2.),m);
        mask=max(mask,m);
    }
    return vec2(mask,light);
}
vec3 palms(vec2 p,vec3 c,float t){
    const vec2 roots[8]=vec2[8](vec2(-268,67),vec2(-215,61),vec2(-175,51),vec2(-97,48),vec2(-44,-93),vec2(19,-64),vec2(64,-46),vec2(87,4));
    for(int i=0;i<8;i++){
        vec2 q=p-roots[i];
        if(dot(q,q)>4900.) continue;
        float id=float(i)+.4;
        vec2 sway=vec2(.69,.38)*sin(t+id);
        vec2 offset=vec2(7.*sin(id*7.),6.)+sway;
        vec2 projection=offset+vec2(32.,-21.);
        float shadow=.5*palm(q-projection,id).x+.25*palm(q-projection+1.,id).x+.25*palm(q-projection-1.,id).x;
        float trunk=length(q-projection*satC(dot(q,projection)/dot(projection,projection)));
        c*=1.-.59*max(shadow,1.-smoothstep(.5,1.8,trunk));
        vec2 frond=palm(q-offset,id);
        c=mix(c,vec3(.29,.42,.044)*frond.y*frond.y+.009,frond.x);
    }
    return c;
}
vec3 sea(vec2 p,float d,float t,vec3 sand){
    vec2 drift=vec2(cos(t),sin(t));
    float shelf=reef(p*.009+25.)+.43*reef(p*.037);
    float coral=smoothstep(-.08,.16,shelf+.22*reef(p*.18))*smoothstep(32.,110.,d);
    vec2 waveP=p+drift*1.5;
    float ripple=reef(waveP*vec2(.071,.32)+reef(p*.06));
    float bottom=max(0.,d+smoothstep(5.,170.,d)*(175.*shelf+28.*ripple));
    vec3 seaBed=mix(vec3(.36,.91,.69),vec3(.008,.185,.135),coral);
    seaBed*=1.+.48*ripple+.28*reef(p*.22);
    vec3 deep=vec3(.002,.033,.074);
    vec3 c=mix(deep,seaBed,exp(-bottom*vec3(.028,.009,.007)));
    float wind=reef(.012*p);
    float h=d+wind*16.+2.*ripple+reef(p*.08)*3.;
    float wash=h+6.*sin(t+wind*3.+.012*p.x+.9*reef(p*.04));
    c=mix(sand,c,smoothstep(-3.,31.,wash));
    float spray=reef(.33*p+drift)+.45*reef(.15*p-drift)+.45*ripple;
    float phase=h*.135+t+wind*4.+.007*p.x+1.7*reef(.045*p);
    float crest=fract(phase/TAU_CAY+.25)-.25;
    float energy=smoothstep(-.32,.33,wind+.13-.002*p.y);
    float foam=exp(-max(0.,crest)*7.+min(0.,crest)*42.)*energy;
    foam*=1.-smoothstep(.52,.74,crest);
    foam*=smoothstep(-2.,7.,wash)*(1.-smoothstep(30.,112.,d));
    foam+=1.06*exp(-.31*abs(wash))+.19*exp(-.16*abs(wash-6.));
    foam=smoothstep(.03,.85,foam*(1.+spray*2.8)+.19*spray);
    c=mix(c,vec3(.94,1.,1.),foam);
    float glint=smoothstep(.19,.38,ripple)*exp(-.000019*dot(p+vec2(310,-132),p+vec2(310,-132)));
    c+=vec3(1.4,1.3,1.15)*glint;
    return mix(sand,c,smoothstep(-3.,0.,wash));
}
// A sloop riding at anchor. Local positive X points toward the mooring.
float hull(vec2 q){
    float u=(q.x+3.)/29.;
    float beam=7.8*(1.-u*u*(.81+.19*u));
    return max(abs(q.y)-beam,max(-21.-q.x,q.x-26.));
}
float deckBox(vec2 q,vec2 r){
    vec2 f=abs(q)-r;
    return satC(.5-max(f.x,f.y));
}
vec3 sloop(vec2 p,float t,vec3 c){
    vec2 r=p-vec2(203.,-92.);
    if(dot(r,r)>4900.) return c;
    mat2 local=turnC(-.87+.052*sin(t-.7));
    vec2 q=local*(r-vec2(29.,34.4))+vec2(45.,.35*sin(t));
    vec2 sh=local*vec2(.84,-.54);
    float b=hull(q);
    c*=1.-.53*(1.-smoothstep(-2.,3.5,hull(q-6.*sh)));
    c*=1.-.58*(1.-smoothstep(-1.,1.7,b));
    vec2 mast=q-vec2(4.,0.);
    float wire=length(mast-sh*clamp(dot(mast,sh),0.,43.));
    c*=1.-.39*(1.-smoothstep(.1,1.3,wire));
    c=mix(c,vec3(.042,.075,.065),.55*deckBox(q-vec2(35.,0.),vec2(10.,.36)));
    c=mix(c,vec3(1.2,.19,.018),satC(2.1-length(q-vec2(45.,0.))));
    vec3 teak=vec3(.65,.36,.155)*(.91+.09*cos(5.*q.y));
    vec3 deck=mix(vec3(1.36,1.32,1.21),teak,satC(-b-1.1));
    deck=mix(deck,vec3(.024,.057,.083),deckBox(q+vec2(12.,0.),vec2(6.,4.)));
    deck=mix(deck,vec3(.95,.81,.57),deckBox(q+vec2(12.,0.),vec2(3.7,1.1)));
    deck=mix(deck,vec3(.019,.043,.058),deckBox(q-vec2(2.,0.),vec2(9.,5.1)));
    deck=mix(deck,vec3(1.23,1.26,1.21),deckBox(q-vec2(1.,0.),vec2(8.,3.75)));
    deck=mix(deck,vec3(.036,.096,.13),deckBox(q-vec2(14.,0.),vec2(1.8,1.8)));
    deck*=1.-.52*satC(1.-wire);
    deck=mix(deck,vec3(.012,.06,.135),deckBox(q+vec2(4.,0.),vec2(8.,1.12)));
    deck+=vec3(.89)*satC(1.55-length(mast));
    return mix(c,deck,satC(.5-b));
}
vec3 cay(vec2 p,float t){
    float d=shore(p);
#if DEBUG_MODE == 1
    return (d<0.0?vec3(1,.4,.1):vec3(.1,.6,.9))*(.65+.35*cos(d*.2+t));
#endif
    float f=reef(p*.025);
    vec3 sand=vec3(1.,.805,.56)*(.97+.09*(n(p*.67)-.5)+f*.13);
    float ridges=sin(.89*d+5.*f+.013*p.x);
    sand*=1.+.021*ridges*(1.-smoothstep(13.,53.,abs(d)));
    float h=d+f*14.+reef(p*.12)*4.;
    sand*=1.-.34*smoothstep(-18.,-4.,h);
    sand*=1.-.23*smoothstep(.23,.44,reef(p*.47)+f*.35)*exp(-abs(h+19.)*.24);
    vec3 c=sand;
    if(d>-16.) c=sea(p,d,t,sand);
    if(d<28.) c=grove(p,d,c);
    c=palms(p,c,t);
    return sloop(p,t,c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=540.*(fragCoord-.5*iResolution.xy)/iResolution.y;
    float t=TAU_CAY*fract(iTime/3.);
    // Four fixed subpixel samples keep thin rigging and foam temporally stable.
    vec2 stepPx=vec2(.125,.375)*540./iResolution.y;
    vec2 crossPx=vec2(-stepPx.y,stepPx.x);
    vec3 c=.25*(cay(p+stepPx,t)+cay(p-stepPx,t)+cay(p+crossPx,t)+cay(p-crossPx,t));
    c*=1.07-.33*dot(p,p)/320000.;
    fragColor=vec4(linearToSrgb(c),1.);
}
