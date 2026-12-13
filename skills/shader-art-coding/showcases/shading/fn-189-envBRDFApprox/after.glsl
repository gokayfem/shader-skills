// Understory | jewel beetle sensing a clearing
// @render time=0.25
#define DEBUG_MODE 0
const float coat=.152;
float phase;
vec3 canopy(vec3 r,float rough){
    float w=.005+rough*rough*.51;
    vec3 key=normalize(vec3(-.31+.61*sin(phase),.68+.21*cos(phase),.84));
    vec3 rim=normalize(vec3(.35,-.9,.23));
    vec3 c=mix(vec3(.12,.18,.028),vec3(.27,.39,.52),smoothstep(-.6,.8,r.z));
    // The canopy splits the sky into long, softly filtered apertures.
    float wind=r.x+.11*sin(phase)+.15*r.y;
    float gap=.58+.36*cos(13.*wind+3.*r.z)+.19*sin(32.*wind+4.*r.y);
    c*=.52+.54*gap;
    c+=vec3(.86,1.,1.17)*exp((dot(r,key)-1.)/w)*.26/w*(.25+.92*gap);
    c+=vec3(2.,1.25,.48)*exp((dot(r,rim)-1.)/(w+.022))*.19/(w+.022);
    c+=vec3(.56,.78,1.)*exp((dot(r,vec3(-.932,-.15,.326))-1.)/(w+.051))*2.;
    c+=vec3(2.6,3.,3.1)*exp(-abs(r.y-.82+.07*sin(phase))*21.)*smoothstep(-.32,.12,r.z);
    vec3 glint=normalize(vec3(-.65+.11*sin(phase),.61,.47));
    c+=vec3(6.,5.8,5.2)*exp((min(dot(r,glint),1.)-1.)/(.002+.1*rough*rough))
       *(.031/(rough*rough+.003));
    return c;
}
vec3 shine(vec3 n,vec3 f0,float rough){
    vec3 r=reflect(vec3(0,0,-1),n);
    return canopy(r,rough)*envBRDFApprox(f0,max(n.z,0.),rough);
}
float shadow;
float flank;
float top;
vec3 normal;
float kind;
float band;
void limb(vec2 p, vec3 a,vec3 b,float ra,float rb,float id){
    vec2 v=b.xy-a.xy;
    float t=clamp(dot(p-a.xy,v)/dot(v,v),0.,1.);
    vec3 c=mix(a,b,t);
    vec2 d=p-c.xy;
    float rad=mix(ra,rb,t);
    vec2 offset=p-a.xy+a.z*vec2(-.23,.44*flank);
    vec2 sv=v+(b.z-a.z)*vec2(-.23,.44*flank);
    float u=clamp(dot(offset,sv)/dot(sv,sv),0.,1.);
    float away=length(offset-sv*u);
    float height=mix(a.z,b.z,u);
    float blur=mix(ra,rb,u)+height*.91+.014;
    float depth=.82*mix(ra,rb,u)/(.54*blur+.009);
    shadow=min(shadow,1.-min(.83,depth)*(1.-smoothstep(0.,blur,away)));
    float h=rad*rad-dot(d,d);
    if(h<=0.)return;
    float z=sqrt(h);
    if(c.z+z>top){
        top=c.z+z;
        normal=normalize(vec3(d,z));
        kind=id;
        band=t;
    }
}
void anatomy(vec2 p){
    float side=sign(p.y);
    p.y=abs(p.y);
    for(int i=0;i<3;i++){
        float s=float(i)-1.;
        vec3 a=vec3(.19+s*.32,.21,.14);
        vec3 b=vec3(a.x+.21*s-.052,.572-.094*abs(s)+.038*side,.152);
        vec3 c=vec3(b.x+.225*s-.086,.703-.128*abs(s),.028);
        vec3 mid=mix(a,b,.66);
        limb(p,a,mid,.032,.057,1.);
        limb(p,mid,b,.057,.031,1.);
        limb(p,b,c,.016,.028,1.);
        for(int j=1;j<5;j++){
            vec3 k=mix(b,c,float(j)*.19);
            limb(p,k,k+vec3(.046*s-.018,.043,0),.011,.001,2.);
        }
        for(int j=0;j<5;j++){
            float u=float(j)*.25;
            vec3 e=c+vec3(.042*s-.016+.022*u,.032-.018*abs(s),-.003);
            limb(p,c,e,.012-.005*u,.018-.008*u,2.);
            c=e;
        }
        for(int j=-1;j<=1;j+=2)
            limb(p,c,c+vec3(.036*s+.02*float(j),.026-.02*float(j)*s,-.009),.008,.001,1.);
    }
    limb(p,vec3(.843,.089,.14),vec3(.958,.075,.116),.047,.031,1.);
    limb(p,vec3(.958,.075,.116),vec3(1.005,.015,.124),.031,.004,1.);
    vec3 a=vec3(.77,.12,.17);
    float bend=.15*sin(phase+side);
    for(int i=0;i<10;i++){
        float t=float(i)*.1;
        float angle=.94-t*1.15+bend+.08*sin(phase-3.*t);
        vec3 b=a+vec3(.063*cos(angle),.063*sin(angle),.014);
        limb(p,a,b,.009+.005*t,.015+.008*t,2.);
        a=b;
    }
}
void plate(vec2 p,vec2 ctr,vec2 size,float base,float height,float id){
    vec2 q=(p-ctr)/size;
    float h=1.-dot(q,q);
    if(h<=0.)return;
    float z=sqrt(h);
    if(id==4. && p.x<.174-.39*p.y*p.y)return;
    if(base+height*z>top){
        normal=normalize(vec3(q*height/size,z));
        top=base+height*z;
        kind=id;
        band=z;
    }
}
// A shallow-focus patch of forest beyond the leaf edge.
vec3 grove(vec2 p){
    vec3 c=vec3(.015,.041,.039)+vec3(.07,.135,.12)*valueNoise(3.*p);
    for(int i=0;i<41;i++){
        vec2 h=hash22(vec2(i,23));
        vec2 d=p-(h-.5)*vec2(4.,2.6);
        float r=.05+.22*hash12(vec2(i,12));
        c+=mix(vec3(.025,.092,.07),vec3(.27,.26,.11),h.x*h.x)*
            (1.-smoothstep(r-.092,r+.064,length(d)))*(.08+.58*h.y);
    }
    return c;
}
float rib(vec2 p){
    return p.y+.038-.17*p.x+.032*p.x*p.x;
}
float venation(vec2 p){
    float y=rib(p);
    vec2 q=vec2(p.x-abs(y)*(.71+.46*abs(y)),y);
    q.x+=.044*valueNoise(6.*p);
    float secondary=abs(fract(q.x*2.13+.5)-.5);
    float tertiary=abs(fract(10.*q.y-2.9*q.x+.44*valueNoise(p*17.))-.5);
    return .9*exp(-y*y*670.)+.39*exp(-secondary*29.)+.113*exp(-tertiary*18.);
}
vec3 leaf(vec2 p,float occ){
    float y=rib(p);
    float edge=abs(y)-1.073+.076*p.x*p.x+.027*valueNoise(p*12.);
    if(edge>.021)return grove(p);
    float vein=venation(p);
    vec2 grad=vec2(venation(p+vec2(.003,0)),venation(p+vec2(0,.003)))-vein;
    vec3 cell=valueNoiseD(p*114.);
    vec3 n=normalize(vec3(-2.1*grad+.044*cell.yz,1.));
    float m=.49*valueNoise(p*4.)+.28*valueNoise(p*13.)+.13*valueNoise(p*37.)+.1*cell.x;
    float sun=.36+.84*smoothstep(.26,.75,valueNoise(2.65*p+.09*vec2(sin(phase),cos(phase))));
    vec3 dye=mix(vec3(.012,.052,.036),vec3(.166,.275,.064),m*m+vein*.43);
    vec3 c=dye*sun*(.94+.7*n.y+.38*vein+.25*(cell.x-.5))+shine(n,vec3(.024),.46)*.45;
    c*=shadow*mix(.045,1.,occ);
    return mix(c,grove(p),smoothstep(-.016,.021,edge));
}
// Spherical cap with a compressed inverted view of the leaf, rim and caustic.
vec3 dew(vec3 c,vec2 p,vec2 center,float radius){
    vec2 q=(p-center)/radius;
    float d=length(q);
    if(d>2.)return c;
    float shadowDistance=length(q-vec2(.21,-.32));
    c*=.48+.52*smoothstep(.64,1.52,shadowDistance);
    c+=vec3(.26,.33,.077)*exp(-16.*pow(length(q-vec2(.17,-.81)),2.));
    if(d>=1.)return c;
    vec3 n=vec3(.98*q,sqrt(1.-.9604*d*d));
    vec3 inner=leaf(center-.55*radius*q,1.)*(.63-.44*q.y);
    inner+=vec3(.32,.52,.1)*exp(-9.*pow(length(q-vec2(.26,-.58)),2.));
    return inner*(1.-.82*d*d*d)+shine(n,vec3(.021),.075);
}
vec3 scene(vec2 uv){
    vec2 p=mat2(.969,-.247,.247,.969)*uv*1.114+vec2(.071,0.);
    top=0.;shadow=1.;kind=0.;band=0.;normal=vec3(0,0,1);
    flank=sign(p.y);
    anatomy(p);
    normal.y*=sign(p.y);
    plate(p,vec2(-.29,0),vec2(.74,.424),.145,.345,3.);
    plate(p,vec2(.423,0),vec2(.34,.37),.15,.31,4.);
    plate(p,vec2(.733,0),vec2(.201,.235),.141,.205,5.);
    plate(p,vec2(.766,.19*sign(p.y)),vec2(.094,.071),.208,.106,6.);
    float occ=smoothstep(.68,1.23,length((p+vec2(.03,.103))/vec2(1.,.48)));
    vec3 col=vec3(0.);
    if(kind==0.){
        col=leaf(p,occ);
        col=dew(col,p,vec2(-1.24,.352),.115);
        col=dew(col,p,vec2(-1.38,.191),.044);
        col=dew(col,p,vec2(-1.14,.54),.031);
        col=dew(col,p,vec2(1.19,-.523),.078);
        col=dew(col,p,vec2(1.32,-.574),.025);
        col=dew(col,p,vec2(-.36,.658),.049);
        col=dew(col,p,vec2(-.449,.702),.017);
    }
    vec3 n=normal;
    if(kind>0.){
        vec3 f=vec3(.036,.045,.05);
        float r=.26;
        if(kind==3. || kind==4. || kind==5.){
            float y=abs(p.y);
            float edge=band;
            // Raised lip around the collar and a recessed triangular scutellum.
            float collar=length((p-vec2(.423,0))/vec2(.34,.37));
            float joint=p.x-.174+.39*y*y;
            float shield=max(length(vec2(p.y,.015))*1.12-(p.x-.083),joint);
            float lip=kind==4.?min(joint,(1.-collar)*.34):0.;
            float seam=1.;
            float ridge=0.;
            float pit=0.;
            float gold=0.;
            float v=0.;
            if(kind==3.){
                float u=(p.x+.29)/.74;
                float width=sqrt(max(.08,1.-u*u*.91));
                v=y/width;
                float lane=v*20.;
                float fLane=fract(lane+.5)-.5;
                vec2 pore=vec2(fLane,(fract(p.x*36.+.42*floor(lane+.5))-.5)*.6);
                pit=exp(-dot(pore,pore)*74.)*smoothstep(.014,.05,v);
                ridge=.054*sin(6.2831853*lane)+pit*1.2*fLane;
                gold=.83*smoothstep(.262,.375,v)+.32*exp(-abs(v-.026)*148.);
                seam=smoothstep(.002,.014,y);
                ridge-=.41*(1.-seam);
                ridge+=.16*exp(-abs(y-.016)*186.);
            }
            vec3 pores=valueNoiseD(p*165.);
            vec3 grain=valueNoiseD(p*vec2(46,310));
            n=normalize(n+vec3(.033*pores.yz+.019*grain.yz+vec2(0,sign(p.y)*ridge),0));
            float hue=clamp(.11+gold+.68*(1.-n.z)+.22*valueNoise(p*11.),0.,1.);
            f=mix(vec3(.018,.267,.281),vec3(.12,.42,.061),smoothstep(.2,.57,hue));
            f=mix(f,vec3(.78,.27,.029),smoothstep(.56,.93,hue));
            if(kind==4.)f=mix(vec3(.016,.19,.138),vec3(.69,.29,.04),smoothstep(.61,.89,abs(p.y)/.37));
            if(kind==5.)f*=.27;
            r=coat+.062*pores.x+.12*pit;
            f*=seam*smoothstep(.02,.29,edge)*(.63+.53*pores.x)*(1.-.76*pit);
            if(kind==3.){
                f*=.18+.82*smoothstep(.0,.072,-joint);
                if(shield<.006){
                    f=mix(vec3(.065,.215,.153)*(.58+.84*pores.x),vec3(.007),smoothstep(-.017,.003,shield));
                    n=normalize(vec3(3.*(p.x-.164),6.2*p.y,.94)+.064*pores);
                }
            }
            if(kind==4.){
                float trim=exp(-abs(lip-.016)*165.);
                n=normalize(n+vec3(-.26*trim,sign(p.y)*.12*trim,0));
                f=mix(f,vec3(.41,.21,.054),trim*.72)*(.09+.91*smoothstep(.0,.017,lip));
            }
            if(kind==5.)f*=.22+.78*smoothstep(.96,1.1,collar);
        }
        if(kind<3.){
            f=vec3(.101,.096,.064)*(.51+.62*valueNoise(p*202.));
            if(kind==2.)f*=.78+.21*cos(6.28*band);
        }
        if(kind==6.){
            r=.135;
            n=normalize(n+vec3(.046*valueNoiseD(p*204.).yz,0));
        }
        col=shine(n,f,r)+.014*f;
        if(kind<3.)col*=mix(.33,1.,occ);
    }
#if DEBUG_MODE == 2
    return n*.5+.5;
#endif
    return col*1.75*exp(-.38*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    vec3 sum=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 jitter=vec2(float(i%2),float(i/2))*.5-.25;
        vec2 uv=(2.*(fragCoord+jitter)-iResolution.xy)/iResolution.y;
        sum+=tonemapAgXPunchy(scene(uv));
    }
    fragColor=vec4(linearToSrgb(.25*sum)+ditherTPDF(fragCoord,0),1.);
}
