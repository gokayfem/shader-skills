// Black strand
// @render time=1.2
#define DEBUG_MODE 0 // 2 water normals
const float PERIOD=3.;
const float RIPPLE_HEIGHT=.016;
const float EXPOSURE=1.55;
const mat2 R=mat2(.8,.6,-.6,.8);
float lace(vec2 p){
    float v=0., a=.5;
    for(int i=0;i<6;i++){
        v+=a*(valueNoiseD(p).x-.5);
        p=R*p*2.08+3.5;
        a*=.57;
    }
    return v;
}
vec3 sea(vec2 p,float t){
    mat2 m=mat2(5.,0.,0.,12.);
    vec3 h=vec3(0);
    float a=RIPPLE_HEIGHT;
    for(int i=0;i<6;i++){
        float b=t+float(i)*2.;
        vec3 z=valueNoiseD(m*p+.65*vec2(cos(b),sin(b)));
        // Chain rule for q = m*p + drift, with the gradient written as a row.
        h+=a*vec3(z.x-.5,z.yz*m);
        m=R*m*2.03;
        a*=.46;
    }
    return h;
}
// Basalt outcrops, in local island coordinates
float tor(vec2 p,vec2 center,vec2 size,float angle){
    p-=center;
    vec2 u=vec2(cos(angle),sin(angle));
    p=abs(vec2(dot(p,u),dot(p,vec2(-u.y,u.x)))/size);
    return (1.-pow(dot(p*p,p*p),.25))*size.y;
}
float reef(vec2 p){
    float r=tor(p,vec2(-.61,.12),vec2(.305,.205),.74);
    r=max(r,tor(p,vec2(-.39,.34),vec2(.21,.105),.41));
    r=max(r,tor(p,vec2(-.9,-.025),vec2(.145,.096),.34));
    r=max(r,tor(p,vec2(-.55,-.073),vec2(.115,.066),.93));
    r=max(r,tor(p,vec2(-.05,.54),vec2(.11,.077),.65));
    r=max(r,tor(p,vec2(.13,.62),vec2(.047,.041),.95));
    r=max(r,tor(p,vec2(.86,-.56),vec2(.158,.115),-.18));
    r=max(r,tor(p,vec2(1.11,-.42),vec2(.082,.051),.24));
    r=max(r,tor(p,vec2(.68,-.69),vec2(.073,.056),.7));
    return r;
}
float basalt(vec2 p){
    float r=reef(p);
    if(r<-.18)return r;
    vec2 q=R*p;
    float a=lace(q*vec2(10,8));
    float b=lace(q*vec2(35,20));
    float ledge=r+.101*a+.037*b;
    float fault=abs(fract(q.x*9.+.2*lace(p*9.))-.5);
    return 1.18*ledge-.026*exp(-fault*15.)-.015*abs(lace(p*26.));
}
// Distance to bubble wall
float silk(vec2 p){
    vec2 d=vec2(5.);
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 id=floor(p)+vec2(i,j);
        vec2 r=id+.1+.8*hash22(id)-p;
        float f=dot(r,r);
        d=vec2(min(d.x,f),min(d.y,max(d.x,f)));
    }
    return sqrt(d.y)-sqrt(d.x);
}
// Shelves trap dark mineral grains behind the last high water line.
float sq(float a){return a*a;}
vec3 coast(vec2 p,float t){
    vec3 h=sea(p,t);
    float r=reef(p), rock=basalt(p);
    float shelter=exp(-max(0.,-r)*8.);
    float y=p.y+.36*p.x+.27*lace(p*1.42)+.06*sin(4.*p.x);
    float surge=t+1.3*p.x+.35*sin(2.*p.x);
    float run=.124*sin(surge)+.023*sin(2.*surge);
    vec2 q=p-vec2(.034*cos(t),run);
    float edge=y+.32+run+.09*lace(q*6.)+.07*shelter;
    float phase=5.6*(y+.16*lace(p*3.)+.17*shelter)+t-3.;
    float crest=pow(.5+.5*cos(phase),13.)*smoothstep(-.21,.25,y);
    float swash=exp(-max(edge,0.)*5.);
    // Orbital displacement in open water gives way to shoreward run-up.
    float swell=5.6*(p.y+.36*p.x)+t-3.;
    vec2 orbital=p+vec2(.015,.062)*sin(swell);
    vec2 flow=mix(q,orbital,smoothstep(-.28,.48,p.y+.36*p.x))+.006*h.yz;
    float f=lace(flow*7.);
    float b=lace(flow*31.);
    vec2 drift=flow+vec2(.06*f,.04*b);
    float wall=silk(drift*vec2(14.,23.)+f*1.2);
    float web=silk(drift*vec2(33.,46.));
    float surf=.43*crest+.40*swash+.39*shelter+.39*f+.19*b+.07*exp(-web*8.);
    float foam=smoothstep(.135,.33,surf-.31*wall);
    float spume=smoothstep(.32,.53,surf+.26*b);
    vec3 n=normalize(vec3(-h.yz+vec2(.36,1.)*.23*sin(phase),1.));
    vec3 l=normalize(vec3(-.84,.36,.36));
    vec3 sun=vec3(1.,.62,.31);
    vec3 halfV=normalize(l+vec3(0,0,1));
    float spec=max(0.,dot(n,halfV));
    float flash=exp(-sq((p.x+.88+.39*p.y)*1.35));
    float depth=smoothstep(-.27,1.1,y+f*.3-.48*shelter+.15*lace(p*3.));
    vec3 water=mix(vec3(.018,.23,.19),vec3(.001,.026,.054),depth);
    water*=.68+.66*dot(n,l)+h.x*15.;
    water+=vec3(.03,.06,.105)*(.5+n.y);
    water+=sun*(.14+flash*3.)*(5.*pow(spec,66.)+.38*pow(spec,13.));
    vec3 white=mix(vec3(.09,.22,.31),vec3(1.38,1.18,.92),clamp(.48+.48*dot(n,l)+b+.37*sin(phase)+.11*exp(-web*5.),0.,1.));
    water=mix(water*(1.-.45*smoothstep(.15,.32,surf)),white,foam*.85+.15*spume);
    water+=sun*spume*(.28+.44*b);
    float grain=hash12(floor(p*265.));
    float wet=smoothstep(-.78,-.44,y+.045*lace(p*9.));
    vec3 sand=vec3(.039,.032,.032)*(.84+.47*grain+.38*lace(p*14.)+.48*lace(vec2(p.x*4.,y*25.)))*(1.-wet*.64);
    sand+=wet*(vec3(.047,.068,.091)+sun*(.04+.8*flash)*(.73+.44*lace(vec2(p.x*6.,y*79.))+grain*.14));
    float line=y+.047*lace(p*11.)+.017*lace(p*53.);
    sand*=1.-.32*exp(-abs(line+.61)*72.)-.19*exp(-abs(line+.65)*86.);
    sand+=vec3(.058,.042,.028)*smoothstep(.88,.99,grain)*exp(-abs(line+.62)*16.);
    sand*=1.-.65*exp(-abs(edge+.008)*87.);
    vec3 col=mix(sand,water,smoothstep(-.005,.005,edge));
    if(r>-.55){
        float sh=1.;
        for(int i=1;i<=12;i++){
            float s=.005*float(i*i);
            sh=min(sh,smoothstep(-.34,.26,(max(rock,0.)+s*l.z-basalt(p+l.xy*s))/s));
        }
        vec2 e=vec2(.004,0);
        vec3 nr=normalize(vec3(basalt(p-e)-basalt(p+e),basalt(p-e.yx)-basalt(p+e.yx),.008));
        float glint=max(0.,dot(nr,halfV));
        float damp=1.-smoothstep(.0,.065,rock+.013*sin(phase)*smoothstep(-.05,.06,edge));
        vec3 stone=vec3(.055,.045,.041)*(.78+lace(p*33.)+.32*grain)*(1.-.63*damp);
        stone*=vec3(.32,.48,.68)+sun*max(0.,dot(nr,l))*sh*3.1;
        stone+=sh*sun*(.12+.74*damp)*pow(glint,22.)+vec3(.014,.026,.039)*damp*nr.z;
        col*=mix(vec3(.29,.47,.59),vec3(1),sh);
        col*=1.-.64*exp(-abs(rock)*62.);
        col=mix(col,stone,smoothstep(-.004,.005,rock-smoothstep(-.04,.07,edge)*(.009*sin(phase)+.006*foam)));
    }
#if DEBUG_MODE == 2
    return .5+.5*n;
#endif
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 o=vec2(i%2,i/2)*.5-.25;
        vec2 p=(2.*(fragCoord+o)-iResolution.xy)/iResolution.y;
        c+=.25*tonemapAgX(max(vec3(0),coast(p,6.2831853*fract(iTime/PERIOD)))*EXPOSURE);
    }
    fragColor=vec4(linearToSrgb(c),1.);
}
