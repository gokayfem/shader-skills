// Side A • oxide // @render time=0.85
const float tauA=6.283185307;
const float spanA=2.12;
// The 7:5 speed ratio balances the 5:7 tape pack radii.
float phaseA;
mat2 turnA(float a);
const float rollA=-.145;
const float zoomA=4.42;
float scratchA(vec2 q){
    vec2 uv=turnA(.42)*q;
    return smoothstep(.76,.94,valueNoise(uv*vec2(1.7,65.)))+
      smoothstep(.81,.97,valueNoise((turnA(-.86)*q)*vec2(3.,71.)));
}
float grainA(vec2 q){return valueNoise(q*55.)-.5;}

mat2 turnA(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float boxA(vec2 p,vec2 b,float r){
    vec2 q=abs(p)-b+r;
    return length(max(q,0.))+min(0.,max(q.x,q.y))-r;
}
vec2 closerA(vec2 a,float d,float m){return d<a.x?vec2(d,m):a;}
vec2 screwA(vec2 q){
    vec2 a=abs(q)-vec2(4.63,2.75);
    vec2 b=q+vec2(0.,1.47);
    return length(a)<length(b)?a:b;
}
vec2 hubA(vec2 q){
    vec2 v=q-vec2((q.x<0.?-spanA:spanA),.32);
    return turnA(phaseA*(q.x<0.?7.:5.)/6.)*v;
}
vec2 foldA(vec2 v){
    float a=floor(atan(v.y,v.x+1.e-7)*6./tauA+.5);
    return turnA(-a*tauA/6.)*v;
}
float winA(vec2 q){return length(vec2(max(abs(q.x)-spanA,0.),q.y-.32));}
float labelA(vec2 q){
    return max(max(boxA(q-vec2(0,.54),vec2(4.38,2.14),.19),1.04-winA(q)),.233-length(screwA(q)));
}
vec2 map(vec3 p){
    vec2 q=p.xy;
    float z=p.z;
    vec2 s=screwA(q);
    vec3 w=vec3(q.y-.32,q.x,z);
    float opening=winA(q);
    vec2 h=hubA(q);
    float r=length(h);
    float bed=sdRoundBox(p+vec3(0,0,.36),vec3(5.,3.12,.36),.095);
    bed=max(bed,max(.925-opening,.19-length(s)));
    bed+=.012*(1.-smoothstep(.002,.035,abs(z+.34)));
    vec2 m=vec2(bed,1.);
    m=closerA(m,max(labelA(q),abs(z-.006)-.006),9.);
    // Round injection-moulded window bead and its inset bright trim.
    m=closerA(m,sdLink(w,spanA,.96,.067),1.);
    m=closerA(m,sdLink(w-vec3(0.,0.,.063),spanA,.96,.023),2.);
    vec2 gear=foldA(h);
    // Socket clearance around each of the six acetal lugs.
    float driver=max(r-.403,.09-boxA(gear-vec2(.392,0),vec2(.105,.003),.002));
    m=closerA(m,max(driver,abs(z+.37)-.39)-.006,3.);
    m=closerA(m,max(r-.207,abs(z-.018)-.032)-.024,6.);
    m=closerA(m,max(r-.093,abs(z-.074)-.021)-.015,3.);
    float reel=max(abs(r-.55)-.116,abs(z+.21)-.117);
    reel=min(reel,sdRoundBox(vec3(gear-vec2(.396,0.),z+.21),vec3(.089,.07,.105),.027));
    reel=max(reel,.054-length(gear-vec2(.55,0.)));
    m=closerA(m,reel-.009,4.);
    m=closerA(m,max(abs(z+.35)-.108,max(.678-r,opening-.98)),5.);
    m=closerA(m,max(length(s)-.20,abs(z+.36)-.29),1.);
    vec2 slot=abs(turnA(.55+floor(q.x+.5)*.47+floor(q.y+.15))*s);
    float crossSlot=boxA(vec2(max(slot.x,slot.y),min(slot.x,slot.y)),vec2(.116,.028),.009);
    float screw=max(length(s)-.134,abs(z+.108)-.06);
    m=closerA(m,max(screw-.021,-crossSlot)-.006,6.);
    vec2 a=vec2(abs(q.x),q.y);
    float foot=sdRoundBox(vec3(q.x,q.y+2.425,z-.04),vec3(3.35-.22*(q.y+2.42),.692,.093),.052);
    float hole=min(length(a-vec2(2.34,-2.54))-.225,length(a-vec2(1.32,-2.34))-.18);
    m=closerA(m,max(foot,-hole)-.012,7.);
    m=closerA(m,max(hole+.104,abs(z-.063)-.082)-.046,6.);
    m=closerA(m,z+.725,8.);
    return m;
}
vec3 normalA(vec3 p){
    vec2 e=vec2(.003,0.);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
}
float inkA(float d){return 1.-smoothstep(-.011,.011,d);}
vec3 paperA(vec2 q){
    vec3 cream=vec3(.89,.75,.5),black=vec3(.017,.019,.018);
    vec3 c=cream;
    if(q.y<1.53){
        c=vec3(.13,.021,.011);
        if(q.y>-.86)c=vec3(.5,.026,.009);
        if(q.y>-.36)c=vec3(.9,.09,.01);
        if(q.y>.14)c=vec3(1.,.26,.018);
        if(q.y>.64)c=vec3(.99,.53,.047);
        if(q.y>1.14)c=vec3(1.,.68,.21);
    }
    float rim=winA(q);
    c=mix(c,black,inkA(rim-1.14));
    c=mix(c,cream,inkA(abs(rim-1.097)-.016));
    c=mix(c,black,inkA(abs(q.y-1.90)-.012)*inkA(abs(q.x)-2.93));
    vec2 v=q-vec2(-3.72,.32);
    c=mix(c,black,inkA(boxA(v,vec2(.39,.48),.06)));
    float A=max(abs(abs(v.x)-.142+.34*v.y)-.063,abs(v.y)-.31);
    A=min(A,boxA(v+vec2(0,.07),vec2(.15,.05),0.));
    c=mix(c,cream,inkA(A));
    v=q-vec2(3.74,.32);
    float zero=abs(boxA(v-vec2(.245,0),vec2(.172,.333),.15))-.061;
    float nine=abs(boxA(v+vec2(.25,-.154),vec2(.17,.176),.15))-.061;
    nine=min(nine,abs(boxA(v+vec2(.25,0.),vec2(.17,.333),.15))-.061+step(v.x,-.26)*step(-.19,v.y));
    c=mix(c,black,inkA(min(zero,nine)));
    return c;
}
float penA(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
float writingA(vec2 p){
    p.y+=.04*sin(2.8*p.x);
    p.x-=.27*p.y;
    float d=10.;
    d=min(d,penA(p,vec2(0.000,0.000),vec2(0.040,0.550)));
    d=min(d,penA(p,vec2(0.040,0.550),vec2(0.320,0.010)));
    d=min(d,penA(p,vec2(0.320,0.010),vec2(0.380,0.590)));
    d=min(d,penA(p,vec2(0.530,0.030),vec2(0.560,0.510)));
    d=min(d,penA(p,vec2(1.050,0.460),vec2(0.970,0.540)));
    d=min(d,penA(p,vec2(0.970,0.540),vec2(0.810,0.520)));
    d=min(d,penA(p,vec2(0.810,0.520),vec2(0.710,0.360)));
    d=min(d,penA(p,vec2(0.710,0.360),vec2(0.700,0.160)));
    d=min(d,penA(p,vec2(0.700,0.160),vec2(0.760,0.040)));
    d=min(d,penA(p,vec2(0.760,0.040),vec2(0.860,0.010)));
    d=min(d,penA(p,vec2(0.860,0.010),vec2(0.990,0.070)));
    d=min(d,penA(p,vec2(0.990,0.070),vec2(1.050,0.260)));
    d=min(d,penA(p,vec2(1.050,0.260),vec2(0.900,0.250)));
    d=min(d,penA(p,vec2(1.230,0.540),vec2(1.190,0.010)));
    d=min(d,penA(p,vec2(1.500,0.010),vec2(1.560,0.560)));
    d=min(d,penA(p,vec2(1.180,0.230),vec2(1.530,0.270)));
    d=min(d,penA(p,vec2(1.700,0.510),vec2(2.120,0.540)));
    d=min(d,penA(p,vec2(1.900,0.530),vec2(1.840,0.010)));
    d=min(d,penA(p,vec2(2.280,-0.080),vec2(2.580,0.630)));
    d=min(d,penA(p,vec2(2.920,0.280),vec2(2.800,0.380)));
    d=min(d,penA(p,vec2(2.800,0.380),vec2(2.820,0.520)));
    d=min(d,penA(p,vec2(2.820,0.520),vec2(2.940,0.570)));
    d=min(d,penA(p,vec2(2.940,0.570),vec2(3.050,0.530)));
    d=min(d,penA(p,vec2(3.050,0.530),vec2(3.060,0.420)));
    d=min(d,penA(p,vec2(3.060,0.420),vec2(2.940,0.290)));
    d=min(d,penA(p,vec2(2.940,0.290),vec2(2.760,0.180)));
    d=min(d,penA(p,vec2(2.760,0.180),vec2(2.760,0.060)));
    d=min(d,penA(p,vec2(2.760,0.060),vec2(2.870,0.000)));
    d=min(d,penA(p,vec2(2.870,0.000),vec2(3.010,0.040)));
    d=min(d,penA(p,vec2(3.010,0.040),vec2(3.060,0.140)));
    d=min(d,penA(p,vec2(3.060,0.140),vec2(2.920,0.280)));
    d=min(d,penA(p,vec2(3.430,0.550),vec2(3.170,0.180)));
    d=min(d,penA(p,vec2(3.170,0.180),vec2(3.580,0.200)));
    d=min(d,penA(p,vec2(3.490,0.380),vec2(3.470,-0.020)));
    return inkA(d-.023-.009*valueNoise(p*16.));
}
vec3 shotA(vec2 uv){
    vec3 rd=normalize(vec3(turnA(rollA)*vec2(-.19,.48),-1.));
    vec3 p=vec3(turnA(rollA)*uv*zoomA+vec2(.05,-.16),0.)-rd*1.3;
    vec2 m=vec2(0.);
    for(int i=0;i<100;i++){
        m=map(p);
        if(m.x<.00028)break;
        p+=rd*m.x*.94;
    }
    vec3 n=normalA(p);
    vec2 q=p.xy;
    float id=m.y;
    vec3 c=vec3(.022,.024,.027);
    vec2 h=hubA(q);
    float r=length(h);
    vec2 materialUV=(id==4.||id==3.)?foldA(h):q;
    float g=grainA(materialUV), rub=scratchA(q);
    float rough=.21, shine=.075;
    vec3 tint=vec3(1.);
    float bump=.045;
    // ABS, stepped mould parting line and grip ribs
    c=vec3(.012,.014,.018)*(.86+g*.48+valueNoise(q*7.)*.25);
    if(id==1.||id==7.){
        float ribs=sin(q.y*106.);
        if(n.z>.85&&((abs(q.x)>4.47&&abs(q.y)<2.42)||(id==7.&&abs(q.x)<1.))){
            n.y+=.16*ribs;
            c*=.82+.16*ribs;
        }
        if(id==1.&&abs(q.y-.52)<2.22&&abs(q.x)<4.44)c*=.47;
        rough+=g*.06+rub*.09;
        c+=rub*.007;
    }
    if(id==9.){
        float stain=valueNoise(q*3.)*.55+valueNoise(q*17.)*.25+g*.2;
        float edge=exp(13.*min(0.,labelA(q)));
        float fade=smoothstep(.69,.96,stain+edge*.32+rub*.105);
        c=mix(paperA(q),vec3(.76,.53,.28),fade*.86);
        c*=.84+stain*.29+.24*g-.26*edge;
        if(q.y>1.8&&q.y<2.76&&abs(q.x)<2.65)
            c=mix(c,vec3(.012,.02,.046),writingA((q-vec2(-1.9,1.985))*vec2(1.,1.15))*(.94+.11*g));
        shine=.027;rough=.37;bump=.077;
    }
    if(id==2.||id==6.){
        c=vec3(.09,.079,.066);
        shine=.79; rough=.12+g*.05; tint=vec3(1.,.87,.68);
        vec2 pos=vec2(abs(q.x),q.y);
        float rad=r<.42?r:min(length(screwA(q)),min(length(pos-vec2(2.34,-2.54)),length(pos-vec2(1.32,-2.34))));
        if(q.y< -2. && abs(q.x)<3.)c*=.32+.68*smoothstep(.032,.05,rad);
        shine*=.82+.18*cos(270.*rad);bump=.017;
        if(id==2.){rough=.23;c*=1.4;shine=.57;}
        if(id==6.&&r<.42){
            n.xy+=.54*(q-vec2((q.x<0.?-spanA:spanA),.32))/.23*n.z;
        }
    }
    if(id==3.){c*=.36;shine=.095;rough=.17;}
    if(id==4.){
        c=vec3(.73,.61,.41)*(.94+.12*grainA(foldA(h)));
        if(abs(r-.49)<.012)c*=.62;
        bump=.014;
    }
    if(id==5.){
        vec2 v=normalize(h+vec2(.00001));
        float band=pow(abs(dot(v,normalize(vec2(-.5,.76)))),12.);
        c=vec3(.04,.013,.006)*(.45+.88*valueNoise(vec2(85.*r,1.)))*(1.+band*3.);
        shine=.04+band*.12;
        if(r>(q.x<0.?1.25:1.75)){c=vec3(.012,.012,.011);shine=.022;}
        bump=.012;
    }
    if(id==8.){
        vec2 u=turnA(-.07)*q;
        float brushing=valueNoise(u*vec2(1.,80.));
        c=vec3(.026,.045,.053)*(.69+.51*brushing+g*.18+rub*.17);
        rough=.33;shine=.09;
        n.y+=.085*(brushing-.5);
        // Milled channel at the edge of the transport
        float groove=abs(abs(q.x)-5.46);
        n.x+=.42*sin(groove*44.)*exp(-groove*13.);
        c*=.48+.52*smoothstep(.01,.09,groove);
    }
    vec3 l=normalize(vec3(-.86,.62,.91));
    float shadow=1.,t=.015;
    for(int i=0;i<26;i++){
        float d=map(p+n*.006+t*l).x;
        shadow=min(shadow,5.*d/t);
        if(d<.001||t>2.)break;
        t+=max(.008,d);
    }
    float ao=clamp(map(p+n*.2).x/.2,.06,1.);
    ao*=.5+.5*clamp(map(p+n*.06).x/.06,.0,1.);
    n=normalize(n+bump*vec3(g,grainA(materialUV+21.),0.));
    vec3 R=reflect(rd,n);
    vec2 sky=R.xy/(1.08+R.z*.46)+q*.108;
    float drift=.085*sin(phaseA);
    float key=dot(sky,vec2(.88,.475))+ .17+drift;
    float softbox=exp(-abs(key)*1.7/rough);
    float slit=exp(-abs(sky.x-.91)*2.8/rough);
    float fres=pow(1.-clamp(dot(-rd,n),0.,1.),4.);
    vec3 reflection=vec3(.73,.88,1.)*(softbox*4.7+.085)+vec3(1.,.64,.28)*slit*5.;
    float sun=.27+.73*smoothstep(-4.,2.,-q.x+.62*q.y+drift*4.);
    vec3 light=c*(vec3(.19,.25,.36)*ao+vec3(2.1,1.76,1.43)*sun*max(0.,shadow)*max(0.,dot(n,l)));
    light+=(shine+.32*fres)*ao*tint*reflection*(.26+.74*max(0.,shadow));
    // Reproject onto the clear insert. Hub apertures remain uncovered.
    vec2 pane=q-rd.xy*(p.z+.032)/rd.z;
    if(p.z<-.032 && winA(pane)<.903 && length(hubA(pane))>.713){
        float stripe=dot(pane,vec2(.88,.475))+.56+drift*3.;
        float glare=exp(-abs(stripe)*2.5)+.27*exp(-abs(stripe+.46)*18.);
        light=light*vec3(.81,.88,.92)+vec3(.6,.82,1.)*(.009+.13*glare)*(1.+.68*scratchA(pane));
        float tick=abs(fract(pane.x*5.+.5)-.5);
        float ht=.076+.083*(1.-smoothstep(.04,.08,abs(fract(.5+pane.x)-.5)));
        if(abs(pane.x)<1.12)light+=.41*inkA(max(tick*.2-.012,abs(pane.y-.32)-ht));
    }
    // Twin peak meters under smoked acrylic on the recorder.
    if(id==8. && q.x< -5.56){
        vec2 u=q+vec2(6.08,0.);
        float border=boxA(u,vec2(.382,2.71),.12);
        light=mix(light,vec3(.004,.007,.009)+.18*light,inkA(border));
        light+=vec3(.11,.13,.15)*inkA(abs(border)-.013)*smoothstep(-.2,.33,-u.x);
        float lane=sign(u.x);
        float index=floor((u.y+2.3)/.24+.5);
        float level=12.+2.7*sin(phaseA*3.+lane*.28)+1.9*sin(phaseA*7.+lane*.6)+.88*cos(phaseA*11.);
        vec2 cell=vec2(abs(u.x)-.14,u.y+2.3-index*.24);
        float diode=boxA(cell,vec2(.091,.052),.019);
        if(index>=0.&&index<=19.){
            vec3 led=index>15.?vec3(1.,.022,.005):vec3(1.,.255,.018);
            float powerA=1.-smoothstep(-.85,.85,index-level);
            light+=inkA(diode)*(.033+led*(.035+powerA*2.7));
            light+=led*.25*powerA*exp(-max(0.,diode)*14.);
        }
    }
    if(id==6.){
        float angle=dot(R,normalize(vec3(.12,.82,.53)));
        light+=ao*vec3(1.,.82,.56)*1.8*pow(max(angle,0.),18.);
        light+=ao*vec3(.13,.17,.21)*max(n.z,0.);
    }
    if(id==1. && p.z<-.19){
        light*=.07+.93*smoothstep(.009,.047,abs(p.z+.34));
    }
    light*=1.-.19*dot(uv,uv);
    return tonemapAgXPunchy(light*1.21);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phaseA=tauA*fract(iTime/3.);
    vec3 color=vec3(0.);
    for(int i=0;i<9;i++){
        vec2 off=(vec2(i%3,i/3)-1.)/3.;
        color+=(1./9.)*shotA((2.*(fragCoord+off)-iResolution.xy)/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(color)+ditherTPDF(fragCoord,0),1.);
}
