// SIX AIRS | a miniature repeating music cylinder
// @render time=1.2
const float pitch=.46;
const float R=3.5;
const float sector=TAU/6.;
const int samples=24;
float turn;
// IDs: 1 drum, 2 reed, 3 peg, 4 seat, 5 felt, 6 clamp,
// 7 screw, 8 backing plate, 9 soundboard.

// One strike per lane in each sixth of the barrel.
float phase(float lane){
    return domRepeat(turn-fract(lane*.382+.16+.14*(hash12(vec2(lane,8.))-.5)),1.)*sector;
}
float lift(float a){
    // Follow the leading rim of the pin until it clears the reed.
    float y=3.75*sin(a);
    float t=max(y-.067,0.);
    float edge=min(y+.056,0.);
    float height=.136+edge*.4+min(y,0.)*(-.133*y-.014);
    float lever=max(.48,1.+edge/1.83);
    return max(0.,height)/(lever*lever)*exp(-10.*t)*cos(41.*t)*(1.-smoothstep(.9,1.4,t));
}
float fillet(vec2 q,float b){
    q+=b;
    return length(max(q,0.))+min(max(q.x,q.y),0.)-b;
}
void addPart(inout vec2 h,float d,float id){
    if(d<h.x)h=vec2(d,id);
}
vec2 map(vec3 p){
    float x=domRepeat(p.x,pitch);
    float lane=domRepeatId(p.x,pitch);
    vec2 yz=p.yz+vec2(0,R);
    float r=length(yz);
    // Lathe-cut scribe lines at track boundaries.
    float groove=abs(abs(x)-.191);
    vec2 hit=vec2(max(r-R,.011-length(vec2(groove,r-R))),1.);
    float theta=atan(yz.x,max(.001,yz.y));
    float bend=pow(max(0.,1.+min(p.y,0.)/1.83),2.);
    for(int i=-1;i<=1;i++){
        float a=phase(lane+float(i));
        float dx=x-pitch*float(i);
        float u=domRepeat(theta-a,sector);
        vec2 q=vec2(length(vec2(dx,r*sin(u))),r*cos(u)-R);
        addPart(hit,fillet(vec2(q.x-.066,abs(q.y-.115)-.135),.016),3.);
        addPart(hit,fillet(vec2(q.x-.113,abs(q.y)-.033),.014),4.);
        // The ground tips narrow to a small picking finger.
        float w=.167-.078*smoothstep(-.34,-.05,p.y);
        vec3 b=vec3(dx,p.y+1.03,p.z-.17+.4*p.y-bend*lift(a));
        addPart(hit,.80*sdRoundBox(b,vec3(w,1.03,.055),.017),2.);
    }
    // Clamp, liner and slotted fasteners in the inclined comb plane.
    vec2 v=vec2(p.y+1.93,p.z-.942);
    v=mat2(.9285,.3714,-.3714,.9285)*v;
    addPart(hit,fillet(abs(v-vec2(0,.095))-vec2(.37,.044),.015),5.);
    addPart(hit,fillet(abs(v-vec2(0,.225))-vec2(.32,.09),.034),6.);
    vec2 s=vec2(domRepeat(p.x,5.*pitch),v.x);
    float head=fillet(vec2(length(s)-.222,abs(v.y-.34)-.07),.035);
    float spin=3.*hash12(vec2(domRepeatId(p.x,5.*pitch),2.));
    float slot=abs(dot(s,vec2(cos(spin),sin(spin))))-.03;
    addPart(hit,max(head,min(v.y-.363,-slot)),7.);
    addPart(hit,fillet(abs(v-vec2(0.,-.136))-vec2(.4,.085),.021),8.);
    addPart(hit,fillet(abs(v-vec2(-.74,-.39))-vec2(1.35,.17),.065),9.);
    return hit;
}
float sq(float a){return a*a;}
vec3 studio(vec3 v,float rough){
    float key=exp(-sq((v.y-.49+.18*v.x)/(.104+rough)))*smoothstep(-1.,-.3,v.x);
    float strip=exp(-sq((v.y+.19)/(.045+rough)));
    float blue=exp(-sq((v.x+.59)/(.14+rough)))*smoothstep(-.2,.35,v.y);
    return vec3(.022,.026,.034)+vec3(6.1,4.9,3.6)*key+vec3(3.,3.8,5.)*blue
        +vec3(1.2,.93,.65)*strip+vec3(1.8,1.2,.76)*smoothstep(.72,.94,v.x);
}
vec3 shade(vec3 p,vec3 rd,float id){
    vec3 n=calcNormal(p,.0007);
    float ao=calcAO(p,n,.24)*calcAO(p,n,.64);
    vec3 l=normalize(vec3(-.36,.82,.57));
    float sh=softShadow(p+.003*n,l,.005,2.,6.);
    bool barrel=id==1.||id==3.||id==4.;
    float a=atan(p.y,p.z+R);
    float angle=(TAU/sector)*a-TAU*turn;
    // Periodic material coordinates are locked to the rotating metal.
    vec3 m=barrel?vec3(p.x,.59*sin(angle),.59*cos(angle)):p;
    float patina=valueNoise(m*4.)*.65+valueNoise(m*16.)*.35;
    float grain=valueNoise(m*125.)-.5;
    float brush=valueNoise(m*vec3(142.,3.,3.))-.5;
    if(id==6.)brush=valueNoise(m*vec3(2.,130.,3.))-.5;
    if(id==7.)brush=valueNoise(vec2(length(vec2(domRepeat(p.x,5.*pitch),.9285*(p.y+1.93)-.3714*(p.z-.942)))*145.,2.))-.5;
    float cut=valueNoise(m*vec3(69.,1.,1.))-.5;
    if(id==6.||id==7.)cut=0.;
    float wear=smoothstep(.54,.84,patina+grain*.22);
    vec3 metal=vec3(.86,.408,.117);
    if(id==2.)metal=vec3(.43,.54,.65)*(.7+.6*hash12(vec2(domRepeatId(p.x,pitch),4.)));
    if(id==3.)metal=vec3(.86,.68,.38);
    if(id==4.)metal=vec3(.42,.19,.052);
    if(id==6.)metal=vec3(.046,.058,.072);
    if(id==7.)metal=vec3(.76,.49,.19);
    // Oblique finite polishing marks on the steel, independent of its lengthwise draw.
    if(id==2.||id==6.){
        vec2 polish=rot2(id==2.?-.64:.24)*p.xy;
        float streak=smoothstep(.74,.94,valueNoise(polish*vec2(6.,148.)));
        metal*=1.-.37*streak;
        grain+=streak*.55;
    }
    metal*=1.+.32*brush+.24*grain+.21*cut-.44*wear;
    vec3 nn=normalize(n+vec3(.055*brush+.024*cut,.035*grain,.01*grain));
    // A slight transverse crown catches a softbox across each ground face.
    if(id==2.){
        float x=domRepeat(p.x,pitch);
        nn=normalize(nn+vec3(.24*x,.078*p.y+.042*cut+.035*brush,0.));
    }
    vec3 v=reflect(rd,nn);
    float fres=pow(clamp(1.+dot(nn,rd),0.,1.),5.);
    vec3 c=mix(metal,vec3(1.),fres)*studio(v,.035+.115*wear);
    if(id==2.||id==6.||id==7.){
        float window=exp(-sq((v.x+.65-.08*v.y)/.077));
        float edge=exp(-sq((v.x+.84)/.048));
        vec3 room=vec3(.032,.043,.058)+vec3(2.4,3.,3.4)*window+vec3(3.,1.65,.62)*edge;
        room+=vec3(.65,.36,.17)*smoothstep(.2,.65,v.x);
        room+=vec3(2.7)*exp(-sq((v.y-.06)/.074));
        c=mix(metal,vec3(1.),fres)*room;
    }
    // Short-range occlusion of the reflected light on the drum.
    if(id==1.){
        float track=smoothstep(.13,.19,abs(domRepeat(p.x,pitch)));
        c*=mix(1.,.68,track);
        c*=.30+.70*softShadow(p+.005*n,v,.01,.66,4.);
    }
    c*=ao*mix(.12,1.,sh);
    c+=metal*(.065+.11*max(dot(l,n),0.)*sh)*ao;
    if(id==5.)c=vec3(.58,.018,.012)*(.5+grain)*ao*(.4+sh);
    if(id==9.){
        float burl=valueNoise(p.xy*2.);
        float figure=valueNoise(vec2(p.x*2.,p.y*57.+burl*4.));
        c=vec3(.21,.045,.017)*(.25+figure+.32*grain)*ao*(.32+.68*sh);
    }
    return c;
}
vec3 scene(vec2 uv,vec2 lens){
    uv=rot2(-.11)*uv;
    vec3 ro=vec3(6.25,2.65,7.3);
    vec3 f=normalize(vec3(0.,-.54,.14)-ro);
    vec3 side=normalize(cross(f,vec3(0,1,0)));
    vec3 up=cross(side,f);
    vec3 offset=.055*(lens.x*side+lens.y*up);
    vec3 rd=normalize(f*5.92+uv.x*side+uv.y*up-offset*.59);
    ro+=offset;
    float t=(2.1-ro.z)/rd.z;
    vec2 h;
    for(int i=0;i<125;i++){
        h=map(ro+t*rd);
        if(h.x<.00045 || t>16.)break;
        t+=h.x;
    }
    if(t>16.||h.x>.003)return vec3(.04,.012,.007);
    return shade(ro+t*rd,rd,h.y);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    turn=fract(iTime/3.);
    vec3 color=vec3(0.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    for(int i=0;i<samples;i++){
        float j=float(i)+.5;
        vec2 lens=sqrt(j/float(samples))*vec2(cos(2.4*j),sin(2.4*j));
        vec2 jitter=fract(j*vec2(.75488,.56984))-.5;
        color+=tonemapAgXPunchy(scene(uv+2.*jitter/iResolution.y,lens)*exp(-.22*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(color/float(samples))+ditherTPDF(fragCoord,0),1.);
}
