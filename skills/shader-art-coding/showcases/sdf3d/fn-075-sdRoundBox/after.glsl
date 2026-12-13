// Take 07 • interlocked transport
// @render time=1.2
#define AA 12   // 4, 8 or 12 samples per pixel
const float APERTURE=.096;
// Cap half-width .465, half-height .36, half-depth .795.
// Keep radius in [.04,.12] to retain the grip land.
const float RADIUS=.113;
const float TRAVEL=.27;
const float EXPOSURE=1.06;
float play,stopKey,level;
float windowPulse(float t,float a,float b){
    return smoothstep(a,a+.14,t)*(1.-smoothstep(b,b+.16,t));
}
float lift(float k){
    return .15-TRAVEL*(k==0.?play:(k==-1.?stopKey:0.));
}
void addPart(inout vec2 hit,float d,float id){
    if(d<hit.x) hit=vec2(d,id);
}
vec2 map(vec3 p){
    float well=sdRoundBox(p,vec3(2.56,.9,.89),.085);
    vec2 hit=vec2(max(p.y,-well-.025),1.);
    addPart(hit,p.y+.71,2.);
    addPart(hit,max(sdRoundBox(p,vec3(2.65,.052,.98),.05),-well),3.);
    // Recessed ventilation bank behind the meter.
    vec3 slot=vec3(p.x-.164*clamp(floor(p.x/.164+.5),-17.,17.),p.y,p.z+2.43);
    float vent=sdRoundBox(slot,vec3(.046,.19,.34),.045);
    hit.x=max(hit.x,-vent);
    vec3 screw=vec3(abs(p.x)-2.9,p.y,abs(p.z+.24)-1.08);
    addPart(hit,length(vec2(length(screw.xz)-.122,screw.y))-.021,11.);
    screw.xz=rot2(sign(p.x)*(.52+.23*sign(p.z+.24)))*screw.xz;
    float head=length(vec2(max(length(screw.xz)-.052,0.),screw.y+.025))-.061;
    addPart(hit,max(head,-max(abs(screw.x)-.014,.009-screw.y)),12.);
    for(int i=-2;i<=2;i++){
        float k=float(i);
        vec3 q=p-vec3(k,lift(k),0.);
        // Compressible backing pad spans from the well floor to the skirt.
        float padH=.5*(lift(k)-.51+.71);
        addPart(hit,sdRoundBox(p-vec3(k,padH-.71,0.),vec3(.31,padH,.51),.025),2.);
        float cap=sdRoundBox(q,vec3(.465,.36,.795),RADIUS);
        // Two transverse thumb ribs with eased ends.
        vec3 grip=q-vec3(0.,.356,.52);
        grip.z=abs(grip.z)-.056;
        float rib=sdRoundBox(grip,vec3(.353,.023,.023),.022);
        addPart(hit,min(cap,rib),6.+k);
        vec3 skirt=q+vec3(0.,.34,0.);
        float sleeve=sdRoundBox(skirt,vec3(.442,.17,.765),.039);
        addPart(hit,sleeve,2.);
    }
    vec3 m=p-vec3(0.,0.,-1.63);
    addPart(hit,sdRoundBox(m,vec3(2.42,.078,.265),.065),9.);
    addPart(hit,sdRoundBox(m,vec3(2.32,.085,.18),.025),10.);
    return hit;
}
float mask(float d){return 1.-smoothstep(-.004,.004,d);}
float glyph(vec2 u,float k){
    if(k==-2.){
        u.x-=.21*step(0.,u.x)-.105;
        return mask(max(u.x-.097,abs(u.y)*.82-u.x-.085));
    }
    if(k==-1.)return mask(max(abs(u.x),abs(u.y))-.142);
    if(k==0.)return mask(max(-u.x-.115,abs(u.y)*1.55+u.x-.21));
    if(k==1.)return mask(max(abs(abs(u.x)-.084)-.046,abs(u.y)-.175));
    return mask(length(u)-.165);
}
// Rectangular strip lights in reflection space.
float strip(vec2 u,vec2 b,float blur){
    vec2 d=abs(u)-b;
    return 1.-smoothstep(-blur,blur,max(d.x,d.y));
}
vec3 studio(vec3 r,float blur){
    vec3 e=vec3(.042,.059,.086)*(.65+.6*r.y);
    vec2 u=r.xy/max(.12,-r.z);
    u.x+=.25*u.y;
    e+=vec3(1.,.83,.62)*strip(u-vec2(-.72,1.14),vec2(.42,.89),blur)*5.4;
    e+=vec3(.62,.84,1.)*strip(u-vec2(.89,1.7),vec2(.19,.8),blur)*3.5;
    u=r.zy/max(.15,r.x);
    e+=vec3(.54,.76,1.)*strip(u-vec2(.35,.65),vec2(.22,1.),blur)*3.;
    u=r.xy/max(.1,r.z);
    e+=vec3(1.,.74,.48)*strip(u-vec2(-.4,.2),vec2(.6,.06),blur)*2.;
    return e;
}
vec3 shade(vec3 p,vec3 v,float id){
    if(id<0.)return vec3(.002);
    vec3 n=calcNormal(p,.001);
    vec3 l=normalize(vec3(-.85,.65,-.32));
    float occ=calcAO(p,n,.32);
    float sh=softShadow(p+n*.003,l,.007,2.,4.);
    vec3 base=vec3(.026,.046,.05);
    vec3 f0=vec3(.045);
    float blur=.24;
    vec3 glow=vec3(0);
    vec2 u=p.xz;
    float brush=valueNoise(u*vec2(3.,122.))-.5;
    float grain=valueNoise(u*vec2(12.,48.))-.5;
    float patina=valueNoise(u*5.);
    if(id==1.){
        base*=.8+.36*patina+.27*brush+.21*grain;
        f0=vec3(.05,.068,.075)*(.8+.21*brush);
        n=normalize(n+vec3(.012*grain,0.,.029*brush));
        blur=.5;
        // Sparse scuffs, each with a different direction, length and feather.
        for(int j=0;j<3;j++){
            vec2 a=rot2(.45*float(j)-.37)*u;
            float h=hash12(vec2(floor(a.y*8.),float(j)));
            float line=abs(fract(a.y*8.)-.1-.8*h);
            float scratch=(1.-smoothstep(.0,.035,line))*
                   (1.-smoothstep(.02,.12+h*.51,abs(a.x-7.*(fract(43.*h)-.5))));
            f0+=.085*scratch;
            base+=.038*scratch;
        }
        // Pad-printed meter scale, grouped in fives.
        float index=floor(p.x*10.);
        float tick=mod(index+22.,5.)==0.?.053:.026;
        if(abs(index+.5)<23.){
            float line=mask(max(abs(fract(p.x*10.)-.5)*.1-.006,abs(p.z+1.314-tick)-tick));
            base=mix(base,p.x>1.3?vec3(.76,.058,.021):vec3(.64,.56,.41),line);
        }
        // Inlaid pinstripes at the leading edge of the fascia.
        base=mix(base,vec3(.37,.25,.1),mask(abs(abs(p.z-1.29)-.026)-.006));
    }
    if(id==2.||id==9.||id==11.){base=vec3(.006);f0=vec3(.022);}
    if(id==3.||id==12.){
        base=vec3(.15,.095,.04);
        f0=vec3(.83,.52,.22)*(.85+.32*brush+.2*grain);
        if(id==12.)f0=vec3(.43);
        blur=.19+.08*patina;
        n=normalize(n+vec3(.012*grain,0.,.042*brush));
    }
    if(id>=4.&&id<=8.){
        float k=id-6.;
        u-=vec2(k,0.);
        vec3 q=p-vec3(k,lift(k),0.);
        bool ivory=k==0.;
        base=ivory?vec3(.82,.68,.43):vec3(.022,.025,.028);
        if(k==2.)base=vec3(.57,.021,.008);
        float pores=valueNoise(q*96.)-.5;
        float oil=valueNoise(q*8.);
        float wear=smoothstep(.29,.46,abs(q.x))+.4*smoothstep(.64,.8,abs(q.z));
        base*=.94+.12*oil+.16*pores;
        base+=wear*vec3(.04,.03,.02)*patina;
        float ink=glyph(u+vec2(0.,.105),k)*step(.96,n.y);
        base=mix(base,ivory?vec3(.007):vec3(.89,.78,.54),ink*(.97+.06*pores));
        blur=.25+.09*oil-.06*wear;
        n=normalize(n+vec3(pores,0.,valueNoise(q*54.)-.5)*.017+.012*vec3(oil,0.,patina));
    }
    if(id==10.){
        u.y+=1.63;
        float bars=mask(max(abs(fract(u.x*10.)-.5)*.1-.033,abs(u.y)-.082));

        float on=smoothstep(-.010,.010,level-(floor(u.x*10.)+23.5)/46.);
        vec3 lamp=u.x>1.3?vec3(6.,.14,.012):vec3(5.,1.67,.18);
        base=vec3(.007)+bars*vec3(.055,.029,.009);
        glow=lamp*on*(bars+.1*exp(-72.*u.y*u.y));
        blur=.11;
    }
    // Amber spill from the active segment bank.

    vec3 toLamp=vec3(clamp(p.x,-2.3,4.6*level-2.3),.13,-1.63)-p;
    vec3 spill=vec3(.26,.063,.008)*smoothstep(0.,.1,level)
        *exp(-3.8*length(toLamp))*(.25+max(dot(n,normalize(toLamp+vec3(0.,.0001,0.))),0.));
    vec3 refl=reflect(-v,n);
    vec3 F=f0+(1.-f0)*pow(1.-clamp(dot(n,v),0.,1.),5.);
    vec3 direct=vec3(2.1,1.68,1.16)*max(dot(l,n),0.)*sh;
    vec3 fill=vec3(.24,.32,.41)*(.76+.24*n.y)*occ*occ;
    vec3 bounced=vec3(.54,.31,.17)*max(0.,n.z)*occ;
    if(id==2.) F*=.035;
    return glow+spill+base*(direct+fill+bounced)+studio(refl,blur)*F*occ;
}
// Absolute tolerance preserves the small ribs at long focal lengths.
vec2 tracePanel(vec3 ro,vec3 rd){
    float t=(.56-ro.y)/rd.y;
    for(int i=0;i<160;i++){
        vec2 h=map(ro+t*rd);
        if(h.x<.00009)return vec2(t,h.y);
        t+=h.x;
    }
    return vec2(t,-1.);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=mod(iTime,3.);
    float phase=6.2831853*t/3.;
    play=windowPulse(t,.27,2.19);
    level=windowPulse(t,.39,2.17)*(.69+.15*sin(phase*5.)+.09*cos(phase*9.));
    stopKey=windowPulse(t,2.08,2.54);
    vec3 eye=vec3(-1.64,8.35,6.9);
    mat3 cam=cameraMatrix(eye,vec3(0.,.13,-.32),0.);
    vec3 col=vec3(0);
    for(int i=0;i<AA;i++){
        vec2 uv=(2.*(fragCoord+(vec2(i%2,(i/2)%2)-.5)*.5)-iResolution.xy)/iResolution.y;
        vec3 rd=cameraRay(cam,uv,5.45);
        // Fixed lens pattern prevents temporal noise in the brushed finish.
        float angle=2.399963*float(i);
        vec2 lens=vec2(cos(angle),sin(angle))*APERTURE*sqrt((float(i)+.5)/float(AA));
        vec3 ro=eye+cam*vec3(lens,0.);
        rd=normalize(eye-ro+rd*10.7/dot(rd,cam[2]));
        vec2 hit=tracePanel(ro,rd);
        col+=tonemapAgXPunchy(EXPOSURE*exp(-.105*dot(uv,uv))*shade(ro+rd*hit.x,-rd,hit.y));
    }
    fragColor=vec4(linearToSrgb(col/float(AA))+ditherTPDF(fragCoord,0),1.);
}
