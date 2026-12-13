// Plum night • a single pass
// @render time=0.5
const vec3 rack=vec3(4.6,5.4,4.1);
const float swing=.103;
const float exposure=1.;
mat2 turnL(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float maskL(float d,float w){return 1.-smoothstep(-w,w,d);}
float sqL(float x){return x*x;}
float bellL(float x){return exp(-x*x);}
float twig(vec2 p,vec2 a,vec2 b,float r,float s){
    vec2 v=b-a;
    float u=clamp(dot(p-a,v)/dot(v,v),0.,1.);
    return length(p-a-u*v)-mix(r,s,u);
}
vec3 bloomL(vec3 c,vec2 p,float r,float a){
    p/=r;
    float l=length(p),u=atan(p.y,p.x+.00001)+a;
    float petal=.79+.19*cos(5.*u)-.045*cos(10.*u);
    vec3 dye=mix(vec3(.33,.006,.008),vec3(.72,.038,.033),l+.12*cos(u*20.));
    c=mix(c,dye,maskL(l-petal,.003/r));
    float thread=maskL(abs(sin(6.*u))*l-.019,.024)*maskL(l-.39,.04);
    float pollen=maskL(length(vec2(l-.36,.32*sin(6.*u)))-.048,.028);
    return mix(c,vec3(1.2,.8,.24),max(.55*thread,pollen));
}
// A hand placed fork and buds in cylindrical paper coordinates.
vec3 printL(vec2 p,float fiber){
    p+=.023*(valueNoise(p*19.)-.5)+.009*(fiber-.5);
    vec3 c=mix(vec3(1),vec3(.96,.097,.025),maskL(length(p-vec2(.37,.42))-.337,.006));
    float b=twig(p,vec2(-1.6,-.85),vec2(-.66,-.35),.113,.065);
    b=min(b,twig(p,vec2(-.66,-.35),vec2(-.35,.025),.068,.037));
    b=min(b,twig(p,vec2(-.35,.025),vec2(.08,.165),.039,.016));
    b=min(b,twig(p,vec2(.08,.165),vec2(.47,.58),.016,.002));
    b=min(b,twig(p,vec2(-.43,-.055),vec2(-.57,.39),.032,.018));
    b=min(b,twig(p,vec2(-.57,.39),vec2(-.45,.74),.018,.002));
    b=min(b,twig(p,vec2(-.56,.32),vec2(-.92,.66),.016,.001));
    b=min(b,twig(p,vec2(-.61,-.32),vec2(.06,-.425),.032,.014));
    b=min(b,twig(p,vec2(.06,-.425),vec2(.72,-.27),.014,.002));
    b=min(b,twig(p,vec2(.12,-.41),vec2(.43,-.6),.01,.002));
    b=min(b,twig(p,vec2(.23,.32),vec2(.64,.37),.011,.002));
    c*=mix(vec3(1),vec3(.024,.012,.016)*(.4+fiber),maskL(b+.009*(fiber-.5),.004));
    c=bloomL(c,p-vec2(-.38,.04),.164,.2);
    c=bloomL(c,p-vec2(-.16,.14),.088,.7);
    c=bloomL(c,p-vec2(-.53,.42),.124,.36);
    c=bloomL(c,p-vec2(-.77,.53),.072,.9);
    c=bloomL(c,p-vec2(-.45,.73),.047,.8);
    c=bloomL(c,p-vec2(-.67,-.31),.115,.4);
    c=bloomL(c,p-vec2(.02,-.41),.137,.65);
    c=bloomL(c,p-vec2(.24,-.385),.09,.1);
    c=bloomL(c,p-vec2(.44,-.59),.06,.6);
    c=bloomL(c,p-vec2(.67,-.28),.05,.1);
    c=bloomL(c,p-vec2(.13,.21),.074,.7);
    // Loose petals carried past the painted branch.
    for(int j=0;j<13;j++){
        vec3 seed=hash33(vec3(j,71,2));
        vec2 u=turnL(seed.x*4.)*(p-vec2(.91-1.65*seed.y,-.84+.46*seed.z));
        float d=length(u*vec2(.54,1.))-.009-.009*seed.y;
        c=mix(c,vec3(.74,.047,.024),maskL(d,.004));
    }
    return c;
}
float drumL(vec2 q,vec2 size,float bevel){
    vec2 d=abs(q)-size+bevel;
    return length(max(d,0.))+min(max(d.x,d.y),0.)-bevel;
}
float phaseL;
vec2 shellL(vec3 p){
    float y=abs(p.y),r=length(p.xz);
    float rib=cos(93.*p.y);
    float body=(length(vec2(r/.835,sqL(y/1.12)))-1.+.005*rib)*.44;
    vec2 hit=vec2(max(body,y-1.043),1.);
    vec2 q=vec2(r,y-1.091);
    float cap=drumL(q,vec2(.461,.074),.016);
    cap=min(cap,drumL(q-vec2(0,.078),vec2(.391,.018),.008));
    if(cap<hit.x)hit=vec2(cap,2.);
    float rim=drumL(vec2(r-.46,abs(q.y)-.045),vec2(.009,.007),.005);
    rim=min(rim,drumL(vec2(r-.32,y-1.187),vec2(.016,.009),.007));
    rim=min(rim,drumL(vec2(r,y-1.205),vec2(.085,.039),.016));
    if(rim<hit.x)hit=vec2(rim,3.);
    float cord=max(r-.021,-p.y-1.306);
    float dy=-p.y-1.32;
    float drag=.38*sin(phaseL-.93);
    vec2 fringe=p.xz-vec2(drag*dy,0.);
    float knot=length(vec2(r,p.y+1.31))-.046;
    float skirt=drumL(vec2(length(fringe),dy-.111),vec2(.039+.19*dy,.115),.009);
    if(min(knot,skirt)<hit.x)hit=vec2(min(knot,skirt),5.);
    float tie=drumL(vec2(length(fringe),dy-.045),vec2(.052,.014),.006);
    if(tie<hit.x)hit=vec2(tie,3.);
    if(cord<hit.x)hit=vec2(cord,4.);
    return hit;
}
vec3 finishL(vec3 p,vec3 v,float m){
    vec2 e=vec2(.001,0);
    vec3 n=normalize(vec3(shellL(p+e.xyy).x-shellL(p-e.xyy).x,
                          shellL(p+e.yxy).x-shellL(p-e.yxy).x,
                          shellL(p+e.yyx).x-shellL(p-e.yyx).x));
    float a=atan(p.x,abs(p.z)+.00001);
    vec2 st=vec2(a+.091*sin(phaseL-.8),p.y);
    float fiber=.44*valueNoise(st*vec2(112,182))+.32*valueNoise(st*vec2(53,14))+.24*valueNoise(st*24.);
    float edge=clamp(dot(n,-v),0.,1.);
    if(m<1.5){
        float rib=93.*p.y+.27*valueNoise(st*9.);
        float paper=.92+.86*(fiber-.5)-.43*bellL(sin(rib*.5)*4.)-.095*cos(rib-1.);
        paper*=1.-.24*bellL(sin(a*9.)*7.);
        float heat=bellL((p.y-.08*sin(phaseL*2.)) *1.65);
        vec3 flux=mix(vec3(.65,.153,.025),vec3(4.75,2.43,.84),heat);
        flux*=.19+.81*sqrt(edge);
        flux*=smoothstep(0.,.185,1.04-abs(p.y));
        return printL(st,fiber)*paper*flux+vec3(.02,.045,.082)*sqL(1.-edge);
    }
    vec3 rr=reflect(v,n);
    float streak=bellL((rr.x+.73)*7.)+bellL((rr.x-.4)*17.);
    float strip=bellL((rr.y-.34)*12.);
    float shade=.4+.6*smoothstep(.0,.04,abs(abs(p.y)-1.091));
    vec3 env=vec3(.035,.05,.09)+vec3(.42,.59,.89)*streak+vec3(1.8,1.13,.52)*strip;
    env+=vec3(1.,.19,.03)*bellL((rr.x-.95)*12.);
    if(m>4.5){
        float strand=p.x-.38*sin(phaseL-.93)*(-p.y-1.32);
        float silk=.25+.75*valueNoise(vec2(155.*strand/(1.-2.*(p.y+1.32)),p.y*9.));
        return vec3(.97,.043,.012)*silk*(.13+.89*edge)*(.7+.5*n.x);
    }
    if(m>3.5)return vec3(.074,.031,.01)*(.65+.35*sin(180.*p.y+5.*a))*(.2+edge);
    if(m>2.5)return env*vec3(1.8,.78,.18)*(.5+fiber);
    return shade*(vec3(.009,.004,.005)+env*(.119+.47*pow(1.-edge,4.))*(.6+fiber));
}
vec3 viewL(vec2 uv){
    float t=phaseL;
    // Offset each rack in world space. Only the focal rack needs
    // geometric ribs. The others use projected, defocused profiles.
    vec3 col=vec3(.012,.043,.087)*(.8-.54*uv.y);
    col+=vec3(.018,.093,.14)*bellL(uv.x-.8)*bellL((uv.y+.35)*2.);
    for(int i=8;i>=1;i--){
        float k=float(i),z=k*rack.z,scale=1.65+.49*z;
        vec2 xy=uv*scale+vec2(2.26+.78*(k-1.),-.87+.98*(k-1.));
        xy.y+=.135*xy.x;
        vec3 id=domRepeatId(vec3(xy,z),rack);
        vec3 h=hash33(id);
        vec2 q=xy-id.xy*rack.xy;
        float w=.003*scale+.095*k;
        float sag=.26*cos(1.36591*q.x);
        float wire=q.y-1.94+sag;
        float cable=maskL(abs(wire-rack.y*floor(wire/rack.y+.5))-.026,w);
        col=mix(col,vec3(.003,.005,.009),cable*min(1.,.089/w));
        if(h.z<.52 && i>1)continue;
        q.y-=.135*q.x; // Level the pendulum beneath its anchor.
        float a=swing*sin(t+h.x*6.28);
        q=turnL(a)*(q-vec2(0,1.68))+vec2(0,1.68);
        q.y+=.42*h.y;
        vec3 tint=mix(vec3(1,.082,.013),vec3(1,.55,.17),step(.66,h.x));
        float r=length(q/vec2(.81,1.08));
        float f=(1.+.09*sin(2.*t+6.*h.z))*(.42+h.z)*exp(-.29*k);
        vec3 c=tint*(.24+2.4*bellL(r*1.36))*f;
        c*=1.-.14*exp(-2.1*k)*cos(84.*q.y);
        float alpha=maskL(r-1.,w);
        float stringL=maskL(abs(q.x)-.025,w)*smoothstep(0.,.5,q.y)*maskL(q.y-1.68-.42*h.y,w);
        col=mix(col,vec3(.006),stringL*.052/w);
        col=mix(col,c+vec3(.005,.009,.018),alpha*.96);
        col=mix(col,vec3(.005),maskL(max(abs(q.x)-.4,abs(abs(q.y)-1.02)-.083),w)*min(1.,.14/w));
        col+=.11*f*tint*exp(-1.22*r*r);
    }
    vec2 xy=uv*1.71+vec2(.69,-.133);
    vec3 id=domRepeatId(vec3(xy,0.),rack);
    vec3 h=hash33(id);
    vec2 q=xy-id.xy*rack.xy;
    float a=swing*sin(t+h.x*6.28);
    vec2 b=turnL(a)*(q-vec2(0,1.74))+vec2(0,1.74);
    vec3 ro=vec3(b,-1.32),rd=vec3(0,0,1);
    ro.yz=turnL(-.19)*ro.yz; rd.yz=turnL(-.19)*rd.yz;
    if(dot(id,id)>.5)return tonemapAgXPunchy(exposure*col*max(.1,1.-.105*dot(uv,uv)));
    if(abs(b.x)<.88){
        float s=0.;
        for(int j=0;j<96;j++){
            vec3 p=ro+s*rd;
            vec2 hit=shellL(p);
            if(hit.x<.00065){col=finishL(p,rd,hit.y);break;}
            s+=.88*hit.x;
            if(s>2.62)break;
        }
    }
    col+=vec3(.049,.014,.003)*exp(-1.6*dot(b,b));
    return tonemapAgXPunchy(exposure*col*max(.1,1.-.105*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phaseL=6.2831853*mod(iTime,3.)/3.;
    vec3 c=vec3(0);
    for(int j=0;j<9;j++){
        vec2 sub=turnL(.46)*(vec2(j%3,j/3)-1.)/3.;
        c+=viewL((2.*(fragCoord+sub)-iResolution.xy)/iResolution.y)/9.;
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
