// FEVER / pocket greenhouse thermometer
// @render time=0.44
#define DEBUG_MODE 0
#define AA 2
const float travel=.92;
float endX,phase,heat;
float body(vec3 p,vec3 h,float r){
    vec4 e=opElongate(p,h);
    return sdSphere(e.xyz,r)+e.w;
}
// Rolled case sections with independent plan and edge radii
float rim(vec3 p,vec2 wh,float corner,float z,float depth,float roll){
    // Extend through Z far enough that e.w selects the nearer X or Y wall.
    float plan=body(vec3(p.xy,0),vec3(wh-corner,1.),corner);
    vec2 q=vec2(plan,abs(p.z-z)-depth)+roll;
    return length(max(q,0.))+min(max(q.x,q.y),0.)-roll;
}
float vessel(vec3 p,float r,float b){
    float neck=body(p-vec3(.245,0,0),vec3(2.05,0,0),r);
    float bulb=body(p+vec3(2.055,0,0),vec3(.247,0,0),b);
    float k=max(.07-abs(neck-bulb),0.);
    return min(neck,bulb)-k*k/.28;
}
float spirit(vec3 p){
    float halfRun=.5*(endX+1.9);
    vec4 e=opElongate(p-vec3(endX-halfRun,0,0),vec3(halfRun,0,0));
    return min(sdSphere(e.xyz,.031)+e.w,body(p+vec3(2.055,0,0),vec3(.247,0,0),.123));
}
vec3 bolt(vec3 p){
    vec3 q=vec3(abs(p.x)-2.635,p.y,p.z-.057);
    float a=p.x<0.?-.78:.45;
    q.xy=mat2(cos(a),sin(a),-sin(a),cos(a))*q.xy;
    return q;
}
vec2 assembly(vec3 p,bool transparent){
    float caseD=rim(p,vec2(2.91,.815),.46,-.189,.135,.055);
    caseD=min(caseD,rim(p,vec2(2.86,.766),.425,-.073,.068,.026));
    float lip=rim(p,vec2(2.87,.757),.419,-.012,.056,.024);
    lip=max(lip,-rim(p,vec2(2.55,.671),.352,.06,.13,.015));
    vec2 hit=vec2(min(caseD,lip),1);
    float face=rim(p,vec2(2.537,.659),.34,-.045,.055,.016);
    if(face<hit.x)hit=vec2(face,2);
    vec3 q=p-vec3(0,0,.19);
    float glass=vessel(q,.142,.18);
    if(!transparent&&glass<hit.x)hit=vec2(glass,3);
    vec3 c=vec3(abs(p.x)-1.65,p.y,p.z-.19);
    float strap=length(max(vec2(abs(c.x)-.052,length(c.yz)-.153),0.))-.016;
    strap=min(strap,body(c+vec3(0,0,.154),vec3(.04,.192,.019),.028));
    strap=min(strap,body(vec3(c.x,abs(c.y)-.133,c.z+.071),vec3(.035,.012,.045),.03));
    if(strap<hit.x)hit=vec2(strap,4);
    q=bolt(p);
    float screw=length(vec2(max(length(q.xy)-.068,0.),q.z))-.041;
    screw=max(screw,-body(q-vec3(0,0,.038),vec3(.14,.006,.017),.009));
    if(screw<hit.x)hit=vec2(screw,5);
    return hit.x<p.z+.324?hit:vec2(p.z+.324,0);
}
vec2 map(vec3 p){return assembly(p,false);}
vec3 normalAt(vec3 p){
    vec2 a=vec2(.00055,0);
    return normalize(vec3(map(p+a.xyy).x-map(p-a.xyy).x,map(p+a.yxy).x-map(p-a.yxy).x,map(p+a.yyx).x-map(p-a.yyx).x));
}
float shadow(vec3 p,vec3 l){
    float t=.007,s=1.;
    for(int i=0;i<32;i++){
        vec2 m=assembly(p+l*t,p.z>-.02);
        float d=m.x;

        s=min(s,2.9*d/t);
        t+=max(.004,d);
        if(s<.01||t>2.)break;
    }
    return clamp(s,0.,1.);
}
float bell(float x){return exp(-x*x);}
vec3 room(vec3 v,float rough){
    float x=v.x+.17*v.z;
    float y=v.y+.16*v.x;
    float w=.023+rough;
    vec3 c=vec3(.026,.032,.044)+vec3(.19,.24,.3)*smoothstep(.05,.95,v.z);
    c+=vec3(1.4,1.7,2.2)*bell((y-.68)/(.14+w))*(.74+.26*sin(11.*x));
    c+=vec3(5,6,7)*bell((y-.49)/w)*.03/w;
    c+=vec3(3.2,1.78,.66)*bell((y+.84)/(.035+w));
    c+=vec3(1.6,1.34,.96)*smoothstep(.16,.32,x);
    c+=vec3(4,2.1,.74)*heat*bell((x+.71)/.24);
    return c;
}
float lineD(vec2 p,vec2 a,vec2 b){
    vec2 u=b-a;
    return length(p-a-u*clamp(dot(p-a,u)/dot(u,u),0.,1.));
}
// Rounded signwriter's numerals, in units of half cap height
float numeral(vec2 p,int n){
    if(n==0)return abs(length(vec2(p.x,max(abs(p.y)-.43,0.)))-.57);
    if(n==1)return min(lineD(p,vec2(-.43,.62),vec2(.04,1)),min(lineD(p,vec2(.04,1),vec2(.04,-1)),lineD(p,vec2(-.43,-1),vec2(.47,-1))));
    if(n==2){
        vec2 q=p-vec2(0,.46);
        float arc=max(abs(length(q)-.54),-q.y-.34*q.x-.15);
        return min(arc,min(lineD(p,vec2(.46,.175),vec2(-.57,-1)),lineD(p,vec2(-.57,-1),vec2(.57,-1))));
    }
    if(n==3){
        float lobes=abs(length(vec2(p.x,abs(p.y)-.5))-.5);
        return max(lobes,-p.x+.08-.49*abs(p.y));
    }
    if(n==4)return min(lineD(p,vec2(.29,1),vec2(.29,-1)),min(lineD(p,vec2(.29,1),vec2(-.63,-.39)),lineD(p,vec2(-.63,-.39),vec2(.63,-.39))));
    return min(max(abs(length(p+vec2(0,.43))-.57),min(-p.x-.29,p.y+.63)),min(lineD(p,vec2(-.42,.01),vec2(-.37,1)),lineD(p,vec2(-.37,1),vec2(.51,1))));
}
vec3 enamel(vec2 p){
    float fleck=valueNoise(p*126.);
    vec3 col=vec3(.88,.78,.59)*(.76+.18*valueNoise(p*5.)+.12*fleck);
    float i=floor(p.x/.06+.5),x=abs(p.x-i*.06);
    bool major=mod(i,10.)==0.;
    float h=major?.383:mod(i,5.)==0.?.327:.28;
    float d=max(x-(major?.009:.0045),max(.18-abs(p.y),abs(p.y)-h));
    if(abs(i)>25.)d=1.;
    float j=floor(p.x/.6+.5);
    vec2 q=(p-vec2(.6*j,.497))/.073;
    if(abs(j)<=2.&&abs(q.x)<2.&&abs(q.y)<1.4){
        float type=min(numeral(q+vec2(.83,0),int(j+3.)),numeral(q-vec2(.83,0),0));
        d=min(d,(type-.117)*.073);
    }
    // degree C
    vec2 u=(p-vec2(1.993,.424))/.091;
    float unit=min(abs(length(u-vec2(-1.18,.75))-.26),max(abs(length(vec2(u.x,max(abs(u.y)-.33,0.)))-.67),u.x-.38));
    d=min(d,(unit-.1)*.091);
    float border=abs(rim(vec3(p,0),vec2(2.466,.595),.29,0.,1.,.01))-.005;
    d=min(d,border);
    float ink=1.-smoothstep(-.0035,.0035,d+.002*(fleck-.5));
    return mix(col,abs(p.x-.6)<.125&&p.y>0.&&p.y<.58?vec3(.43,.019,.008):vec3(.013,.018,.021),ink);
}
vec3 glassColor(vec3 p,vec3 rd,vec3 n,vec3 v,vec3 light){
    vec3 u=refract(rd,n,.665);
    vec3 q=p-vec3(0,0,.19);
    float d=0.;
    for(int i=0;i<32;i++){
        d=spirit(q);
        if(d<.00015||q.z<-.155)break;
        q+=u*d;
    }
    float edge=clamp(dot(-rd,n),0.,1.);
    vec3 base=enamel(p.xy+u.xy*(p.z-.01)/max(.18,-u.z))*light;
    float bore=abs(dot(p.yz-vec2(0,.19),normalize(vec2(-u.z,u.y))));
    float air=length(vec2(bore,max(0.,p.x-2.235)));
    base*=mix(1.,.67+.33*smoothstep(.029,.036,air)-.51*bell((air-.029)/.005),smoothstep(endX-.015,endX+.014,p.x));
    base*=vec3(.81,.92,.94)*smoothstep(.04,.68,edge);
    if(d<.00015){
        float r=mix(.123,.031,smoothstep(-1.82,-1.71,q.x));
        vec3 local=q-vec3(clamp(q.x,-2.302,-1.808),0,0);
        bore=mix(length(cross(local,u)),bore,smoothstep(-1.82,-1.71,q.x));
        float depth=sqrt(max(0.,1.-min(1.,bore/r)*min(1.,bore/r)));
        base=vec3(.82,.009,.002)*exp(-vec3(1.48,3.,3.)*depth)*(.88+.5*heat);
        base+=vec3(1.17,.034,.002)*bell((q.y/r+.65)/.29)*smoothstep(.0,.55,depth);
        base*=.27+.73*smoothstep(.0,.39,edge);
    }
    float f=.044+.956*pow(1.-edge,5.);
    float x=p.x+.42*v.x;
    float window=.26+.74*smoothstep(-1.75,-1.1,x)*(1.-smoothstep(1.48,2.4,x));
    float rail=v.y-.804+.028*v.x+.024*sin(phase);
    vec3 reflected=.65*room(v,.002)+window*vec3(15.,18.,21.)*bell(rail/.068)*smoothstep(-.3,.2,v.z);
    reflected+=vec3(5.,3.,1.1)*bell((v.y+.61)/.045)*bell((x+1.9)/1.2);
    reflected+=vec3(14.,5.,1.)*heat*bell((v.x+.48)/.21)*bell((v.y-.66)/.2);
    return mix(base,reflected,f);
}
vec3 shot(vec2 uv){
    vec2 a=mat2(.963,-.27,.27,.963)*uv*1.79;
    vec3 rd=normalize(vec3(.09,.27,-1.));
    vec3 p=vec3(a.x+.024*a.y,a.y*1.036,0)-rd*1.;
    vec2 m;
    for(int i=0;i<100;i++){
        m=map(p);
        if(m.x<.00019)break;
        p+=rd*m.x;
    }
    vec3 n=normalAt(p);
    if(DEBUG_MODE==2)return .5+.5*n;
    vec3 l=normalize(vec3(-.94,.73,1.2));
    float s=shadow(p+n*.002,l);
    float ao=1.;
    for(int i=1;i<=4;i++){
        float t=.027*float(i*i);
        ao-=.21*max(0.,1.-map(p+n*t).x/t);
    }
    float pool=.18+1.18*bell(.39*p.x-.48*p.y+.18);
    vec3 light=(vec3(.16,.21,.28)*ao+vec3(1.32,1.2,1.02)*s*max(dot(n,l),0.))*pool*ao;
    light+=vec3(.84,.218,.034)*heat*bell((p.x+2.4)/.85)*ao;
    vec3 v=reflect(rd,n);
    if(m.y==0.){
        vec2 b=p.xy+vec2(.25*p.y,-.25*p.x);
        float fleck=valueNoise(b*109.);
        float grain=valueNoise(b*23.)*.23+valueNoise(b*7.)*.28+valueNoise(b*2.)*.49;
        return vec3(.033,.053,.061)*light*(.49+.42*grain+.13*fleck);
    }
    if(m.y==2.){
        // Narrow transmitted light on the enamel under the capillary.
        float under=1.-smoothstep(2.25,2.42,abs(p.x));
        float focus=bell((p.y+.158)/.023)*under*s;
        float red=1.-smoothstep(endX-.06,endX+.09,p.x);
        light*=1.-.38*under*bell((p.y+.101)/.092);
        light+=focus*mix(vec3(.67,.68,.54),vec3(.91,.054,.008),red);
        return enamel(p.xy)*light;
    }
    if(m.y==3.)return glassColor(p,rd,n,v,light);
    float pits=valueNoise(p.xy*93.);
    float stain=valueNoise(p.xy*8.)*.65+valueNoise(p.xy*29.)*.35;
    vec3 brush=valueNoiseD(p.xy*vec2(14.,128.));
    vec3 nn=normalize(n+.027*vec3(brush.y,brush.z,0)+.037*(hash33(p*157.)-.5));
    float patina=smoothstep(.6,1.,stain+.14*pits);
    vec3 metal=m.y==5.?vec3(.51,.53,.51):mix(vec3(.88,.486,.143),vec3(.134,.076,.029),patina);
    vec3 rv=reflect(rd,nn);
    // The frame reflects a finite skylight with two mullions.
    float x=p.x+.38*p.y+rv.x*3.4+.095*cos(phase+.32);
    float sky=bell((x+.4)/.96)+.82*bell((x-2.64)/.68);
    sky*=1.-.74*bell((x+.95)/.097)-.63*bell((x-.26)/.063);
    vec3 env=room(rv,.024+.084*patina)*.52+vec3(1.45,1.78,2.3)*sky;
    env+=vec3(1.4,.64,.21)*heat*bell((x+3.1+.25*cos(phase))/.46);
    float groove=abs(rim(vec3(p.xy,0),vec2(2.8,.71),.39,0.,1.,.01));
    if(m.y==1.)env*=1.-.82*bell(groove/.008)+.45*bell((groove-.012)/.006);
    if(m.y==5.)env*=.35+.88*smoothstep(.048,.092,p.z);

    return metal*(.13*light+env*(.69+.32*brush.x)*(.42+.58*s)*ao*ao)*pool;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    heat=.5+.5*sin(phase+.89);
    endX=.26+travel*sin(phase-.18);
    vec3 c=vec3(0);
    for(int i=0;i<AA*AA;i++){
        vec2 offset=(vec2(i%AA,i/AA)+.5)/float(AA)-.5;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        c+=tonemapAgXPunchy(shot(uv));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
