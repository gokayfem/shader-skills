// Relay 269 | cold cathode memory
// @render time=0.16
// Center spacing, linear emission color and finite cathode grid.
const float pitch=2.42;
const vec3 neon=vec3(1.,.135,.014);
const ivec3 dims=ivec3(3,1,10);
float lineD(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
float ringD(vec2 p){return abs(length(p)-.46);}
float digit(vec2 p,int n){
    vec2 a=p-vec2(0,.46), b=p+vec2(0,.46);
    if(n==0)return ringD(vec2(p.x,max(0.,abs(p.y)-.46)));
    if(n==1)return min(lineD(p,vec2(0,-.92),vec2(0,.92)),lineD(p,vec2(-.31,.62),vec2(0,.92)));
    if(n==2){
        float d=min(length(a+vec2(.46,0)),length(a-vec2(.37,-.273)));
        if(a.y>=0.||dot(a,vec2(.273,.37))>=0.)d=ringD(a);
        return min(d,min(lineD(p,vec2(.37,.187),vec2(-.46,-.92)),lineD(p,vec2(-.46,-.92),vec2(.46,-.92))));
    }
    if(n==3){
        vec2 v=vec2(p.x,abs(p.y));
        return min(ringD(vec2(max(v.x,0.),v.y-.46))+max(-v.x,0.),
                   min(lineD(v,vec2(-.32,.92),vec2(0,.92)),lineD(v,vec2(-.23,0),vec2(0))));
    }
    if(n==4)return min(lineD(p,vec2(.25,-.92),vec2(.25,.92)),min(lineD(p,vec2(.25,.92),vec2(-.48,-.25)),lineD(p,vec2(-.48,-.25),vec2(.48,-.25))));
    if(n==5)return min(min(lineD(p,vec2(-.44,.92),vec2(.42,.92)),lineD(p,vec2(-.44,.92),vec2(-.44,0))),min(lineD(p,vec2(-.44,0),vec2(0)),b.x>0.||b.y<0.?ringD(b):length(b+vec2(.46,0))));
    if(n==7)return min(lineD(p,vec2(-.46,.92),vec2(.46,.92)),lineD(p,vec2(.46,.92),vec2(-.24,-.92)));
    if(n==8)return min(ringD(a),ringD(b));
    if(n==9)p=-p;
    return min(ringD(p+vec2(0,.46)),lineD(p,vec2(-.404,-.24),vec2(.23,.92)));
}
float powerAt(int x,int n,float phase){
    int k=n==2?0:n==6?1:n==9?2:9;
    if(k>2)return 0.;
    float d=abs(mod(phase-.092*float(x-1)+float(x-k)+1.5,3.)-1.5);
    return 1.-smoothstep(.405,.56,d);
}
// Front to back. Test a plane only inside its DDA interval, including at x crossings.
vec3 stack(vec3 ro,vec3 rd,float phase,vec3 bg){
    vec3 lo=vec3(-1.5*pitch,.95,-.39),hi=vec3(1.5*pitch,3.65,.39);
    vec2 span=volumeBoxBounds(ro,rd,lo,hi,60.);
    if(span.y<=span.x)return bg;
    ivec3 cell,stepDir;
    vec3 nextT,delta;
    brickDdaInit(ro,rd,span.x,lo,hi,dims,cell,stepDir,nextT,delta);
    vec3 light=vec3(0);
    float trans=1.,t=span.x;
    for(int j=0;j<15;j++){
        if(!brickInBounds(cell,dims))break;
        float endT=brickDdaNextT(nextT);
        float z=lo.z+(float(cell.z)+.5)*.078;
        float hit=(z-ro.z)/rd.z;
        if(hit>=t&&hit<endT){
            vec2 q=(ro+hit*rd).xy-vec2(float(cell.x-1)*pitch,2.3);
            float d=digit(q,cell.z);
            float lead=lineD(q,vec2(0,-.91),vec2(0,-1.18));
            float metal=min(d,lead);
            float on=powerAt(cell.x,cell.z,phase);
            float wire=1.-smoothstep(.004,.016,metal);
            light+=trans*(vec3(.059,.039,.024)*wire*(.44+.56*smoothstep(.003,.012,metal))+on*neon*((16.*exp(-69.*d)+1.12*exp(-15.*d)+.125*exp(-4.*d))*(1.-smoothstep(1.14,1.34,abs(q.y)))));
            trans*=1.-.34*wire;
        }
        t=endT;
        brickDdaStep(cell,stepDir,nextT,delta);
    }
    return light+trans*bg;
}
// Finite turned parts. Intersect the upper face and near wall.
float drum(vec3 o,vec3 d,float r,float low,float high,out vec3 n){
    float top=(high-o.y)/d.y;
    n=vec3(0,1,0);
    if(length(o.xz+d.xz*top)<r)return top;
    float a=dot(d.xz,d.xz), b=dot(o.xz,d.xz);
    float det=b*b-a*(dot(o.xz,o.xz)-r*r);
    if(det<0.)return 100.;
    float t=(-b-sqrt(det))/a;
    vec3 p=o+t*d;
    if(p.y<low||p.y>high)return 100.;
    n=normalize(vec3(p.x,0,p.z));
    return t;
}
float band(float x,float w,float blur){return 1.-smoothstep(w,w+blur,abs(x));}
vec3 studio(vec3 r){
    float strip=band(r.x+.81,.027,.075)*smoothstep(-.55,-.35,r.y)*smoothstep(-.28,.1,r.z);
    float window=band(r.x+.42,.12,.04)*band(r.y-.55,.28,.025)*smoothstep(.0,.3,r.z);
    float amber=band(r.x-.92,.03,.055)*band(r.y-.04,.62,.18);
    return vec3(.13,.21,.28)*(.4+.6*r.y)+vec3(.63,.86,1.)*(strip*3.+window*6.+3.7*band(r.y-.78,.03,.045)*band(r.x+.29,.22,.08))
           +vec3(1.,.51,.18)*amber*1.45;
}
vec3 bench(vec3 ro,vec3 rd){
    vec3 p=ro-rd*ro.y/min(-.0001,rd.y);
    vec2 q=p.xz;
    float grain=valueNoise(q*vec2(3.,45.));
    float wear=valueNoise(q*5.)*.45+grain*.25+.3*valueNoise(q*44.);
    vec3 c=vec3(.049,.084,.102)*(.46+wear);
    c+=vec3(.14,.27,.33)*exp(-.13*length(q+vec2(4,3)))*(.35+grain);
    float ao=1.;
    for(int i=-1;i<=1;i++){
        vec2 u=q-vec2(float(i)*pitch,0);
        float dist=length(u);
        ao*=smoothstep(.93,1.62,dist)*(.34+.66*smoothstep(.6,2.4,length(u-vec2(.58,.2))));
        c+=neon*.33*exp(-2.6*abs(u.x+.2))*(.4+grain)*smoothstep(0.,2.,u.y);
    }
    vec3 back=vec3(.008,.017,.026)+vec3(.047,.11,.14)*exp(-abs(rd.x+.53)*6.);
    for(int i=0;i<24;i++){
        vec3 h=hash33(vec3(i,12,5));
        float d=length(rd.xy-vec2(h.x*1.05-.79,h.y*.34-.36));
        back+=mix(vec3(.12,.36,.43),vec3(.94,.32,.053),step(.52,h.z))*band(d,.005+.017*h.z,.012)*(.09+.29*h.z*h.z);
    }
    return mix(c*ao*.54,back,smoothstep(1.6,8.,-p.z));
}
float meshDist(vec2 p){
    vec2 s=vec2(1.,1.73205);
    vec2 a=mod(p,s)-.5*s,b=mod(p+.5*s,s)-.5*s;
    vec2 v=abs(dot(a,a)<dot(b,b)?a:b);
    return .5-max(v.x,dot(v,vec2(.5,.866025)));
}
vec3 photo(vec2 uv,float phase){
    float cycle=phase*2.0943951;
    vec3 ro=vec3(3.25+.29*sin(cycle),5.08+.07*cos(cycle),12.7);
    vec3 fw=normalize(vec3(.15,2.04,0)-ro);
    vec3 side=normalize(cross(fw,vec3(0,1,0)));
    vec3 rd=normalize(4.49*fw+uv.x*side+uv.y*cross(side,fw));
    vec3 c=bench(ro,rd);
    float closest=90.;
    for(int i=-1;i<=1;i++){
        vec3 o=ro-vec3(float(i)*pitch,0,0);
        vec3 n;
        // Black phenolic foot, gold ferrule, sealing rings.
        for(int j=0;j<6;j++){
            vec3 part=vec3(1.095,0.,.105);
            if(j==1)part=vec3(1.045,.10,.59);
            if(j==2)part=vec3(1.073,.52,.718);
            if(j==3)part=vec3(1.087,.69,.737);
            if(j==4)part=vec3(1.064,.14,.18);
            if(j==5)part=vec3(.96,.73,.815);
            float t=drum(o,rd,part.x,part.y,part.z,n);
            if(t<=0.||t>=closest)continue;
            closest=t;
            vec3 p=o+t*rd;
            float u=atan(p.x,p.z+1.e-6)+float(i)*1.7;
            float edge=min(part.z-p.y,p.y-part.y);
            float bevel=.022;
            if(n.y<.5)n=normalize(n+vec3(0,sign(p.y-.5*(part.z+part.y))*.87*band(edge,0.,bevel),0));
            float streak=valueNoise(vec2(u*5.,p.y*155.));
            float rough=valueNoise(p*74.)-.5;
            bool gold=j==2||j==3||j==4;
            float grooves=sin(108.*u)*smoothstep(.21,.25,p.y)*band(p.y-.34,.12,.03);
            n=normalize(n+vec3(n.z*(.029*rough+.084*grooves),.048*(streak-.5),-n.x*.084*grooves));
            vec3 r=reflect(rd,n);
            vec3 albedo=gold?vec3(.74,.38,.12):vec3(.032,.021,.018);
            c=albedo*(.22+.31*max(0.,dot(n,normalize(vec3(-1,1,1))))+studio(r)*.63);
            c*=.66+.45*streak+.36*rough;
            if(!gold)c+=studio(r)*.027;
            if(j==2){
                float angle=atan(p.x,p.z+1.e-6);
                vec2 rivet=vec2(mod(angle+.41,.82)-.41,p.y-.605);
                float radius=length(rivet);
                if(radius<.048){
                    float spot=length(rivet-vec2(-.013,.015));
                    c=albedo*(.16+.38*band(radius,.026,.009)+2.7*band(spot,.006,.012));
                    c*=1.-.75*band(rivet.x+.62*rivet.y,.002,.006)*band(radius,.022,.008);
                }
                c*=1.-.43*band(p.y-.545,0.,.012);
            }
            c+=neon*.15*pow(max(0.,n.y),2.)*exp(-5.*abs(p.y-.8));
            c*=smoothstep(-.02,.13,p.y)*(.46+.54*smoothstep(.01,.065,edge));
        }
        float t=drum(o,rd,.974,.75,3.39,n);
        vec3 oc=o-vec3(0,3.39,0);
        float b=dot(oc,rd),det=b*b-dot(oc,oc)+.974*.974;
        if(det>=0.){
            float ts=-b-sqrt(det);
            if((oc+rd*ts).y>0.){t=ts;n=normalize(oc+rd*t);}
        }
        if(t<=0.||t>=closest)continue;
        closest=t;
        vec3 p=o+t*rd;
        float cosI=max(0.,-dot(rd,n));
        vec3 R=reflect(rd,n);
        // Paired thin walls give a lateral displacement.
        vec3 shift=.043*(refract(rd,n,.667)-rd);
        vec3 q=o+shift-rd*((o.z+shift.z)/rd.z);
        float x=abs(q.x), y=q.y-2.3;
        vec3 inner=mix(c,vec3(.022,.019,.017),.52);
        if(x<.76&&abs(y)<1.18)inner=vec3(.009,.006,.005);
        for(int j=0;j<2;j++){
            vec3 v=q+rd*((float(j)*.86-.43)/rd.z);
            float dx=abs(v.x)-.685;
            float dy=abs(v.y-2.3)-1.165;
            float grain=.44+.28*valueNoise(v.xy*62.);
            if(abs(dx)<.023&&v.y<3.55)
                inner=(vec3(.068,.092,.11)+neon*.062)*(.45*grain+.11+1.65*band(dx+.015,.002,.009));
            if(abs(dy)<.034&&abs(v.x)<.79)
                inner=(vec3(.13,.094,.065)+neon*.038)*(.12+.43*grain+band(dy-.021,.001,.008)*2.);
            float stud=length(vec2(dx,dy));
            if(stud<.052)inner=vec3(.38,.26,.18)*(.18+band(stud-.037,.003,.01)+band(dy-.012,.002,.012));
            if(abs(v.x)<.56&&v.y<1.11){
                float lead=mod(v.x+.073,.146)-.073;
                if(abs(lead)<.017)inner=vec3(.48,.21,.062)*(.16+.7*band(lead+.008,0.,.009));
                if(v.y<.87)inner=vec3(.055,.043,.034)+vec3(.14,.083,.044)*band(v.y-.856,.005,.012);
            }
        }
        // Perforated mica spacers and a nickel getter ring.
        for(int k=0;k<2;k++){
            float level=k==0?1.095:3.505;
            vec3 m=o+rd*((level-o.y)/rd.y);
            float radius=length(m.xz);
            float hole=length(mod(m.xz+.09,.18)-.09);
            if(radius<.844&&m.z>-.45&&hole>.033){
                float glint=band(radius-.817,.008,.018);
                inner=mix(inner,vec3(.21,.172,.132)*(.38+.4*valueNoise(m*41.)+glint*2.2),.78);
            }
        }
        vec3 getterN;
        float tg=drum(o,rd,.478,3.695,3.744,getterN);
        vec3 getter=o+rd*tg;
        if(tg<90.&&length(getter.xz)>.419)
            inner=vec3(.29,.255,.21)*(.17+.59*getterN.y+.9*band(getter.y-3.733,.002,.008)+.2*getter.x);
        if(abs(x-.445)<.016&&q.y>3.5&&q.y<3.733)inner=vec3(.132,.087,.063);
        inner=stack(ro+shift,rd,phase,inner);
        vec2 f=q.xy+rd.xy*(.46/rd.z);
        if(abs(f.x)<.68&&abs(f.y-2.3)<1.13){
            float mesh=band(meshDist(f*9.),.009,.088);
            inner=mix(inner,vec3(.117,.063,.032),.36*mesh);
        }
        float spill=powerAt(i+1,2,phase)*.9+powerAt(i+1,6,phase)*1.1+powerAt(i+1,9,phase)*.46;
        inner+=neon*.27*spill*exp(-9.*abs(y+1.13)-3.*x*x);
        inner+=neon*.12*exp(-4.*abs(abs(y)-1.07))*band(x,.44,.26);
        float fres=.047+.85*pow(1.-min(cosI,1.),4.);
        float dirt=valueNoise(p*50.)-.5;
        vec3 reflection=studio(R)+.47*studio(normalize(R+.057*n));
        inner*=.96-.55*pow(1.-cosI,2.);
        float seal=band(p.y-.88,.013,.025)+band(p.y-.948,.006,.015);
        float lip=band(cosI-.22,.013,.048);
        float silver=smoothstep(3.79,4.31,p.y+.037*valueNoise(p*8.));
        inner=mix(inner,.41*studio(R)+vec3(.042,.038,.032),silver);
        c=mix(inner,reflection*(1.+dirt*.29),fres);
        c+=vec3(.35,.47,.55)*(.22*seal+.38*lip)*(.46+reflection);
        c+=vec3(.44,.74,1.)*.39*band(R.x+.84,.005,.018)*band(R.y-.11,.37,.12);
        c+=vec3(.94,.56,.24)*.18*band(R.x-.966,.005,.022)*band(R.y-.18,.42,.12);
        c+=neon*.18*band(cosI-.36,.019,.085)*band(y,.72,.48);
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int j=0;j<4;j++){
        vec2 offset=(vec2(j%2,j/2)-.5)*.5;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        vec3 c=photo(uv,mod(iTime,3.));
        sum+=.25*tonemapAgXPunchy(c*1.32/(1.+.17*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(sum)+ditherTPDF(fragCoord,0),1.);
}
