// Last lift
// @render time=1.2
const float haze = 0.34; // inverse distance, zero clears the valley
const float swing = .036; // radians
const float period = 3.0;
float aa;
float cover(float d){return 1.0-smoothstep(-aa,aa,d);}
float panel(vec2 q, vec2 b,float r){
    vec2 v=abs(q)-b+r;
    return length(max(v,0.0))+min(max(v.x,v.y),0.0)-r;
}
float lineD(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.0,1.0));
}
void paint(inout vec3 c,float d,vec3 ink){c=mix(c,ink,cover(d));}
float ridge(float x,float k){
    return -.59+.111*k+.13*sin(3.3*x+2.5*k)+.24*fbm(vec2(x*2.4,8.6*k),7);
}
// The same branch tier droops further toward its tip.
float fir(vec2 p,float h,float k){
    float span=h*.113;
    float id=floor(p.x/span);
    float canopy=0.0;
    for(int j=-1;j<=1;j++){
        float m=id+float(j);
        vec2 seed=hash22(vec2(m,k));
        float x=(m+.15+.7*seed.x)*span;
        float a=(ridge(x,k)-p.y)/h+.38+.62*seed.y;
        float dx=(p.x-x)/h-.035*(seed.x-.5)*a;
        float u=abs(dx);
        float spray=valueNoise(vec2(dx*96.0+m,a*106.0));
        float row=a*(13.0+seed.x*8.0)-u*(3.5+seed.y*4.)+step(dx,0.0)*.37+.45*spray;
        float branch=hash12(vec2(m,floor(row)));
        float w=min(.149,.215*max(a,0.0))*(.64+.36*branch);

        float b=abs(fract(row)-.5);
        float d=max(u-w*(.62+spray*.73),.052*(b-.58+.31*u/max(w,.001)-.35*(spray-.5)));
        d=min(d,u-(.019+.044*spray)*a);
        canopy=max(canopy,cover(h*max(d,-a)));
    }
    return canopy;
}
vec3 landscape(vec2 p,vec2 wind){
    vec2 s=p-vec2(-.43,.291);
    float r=length(s);
    vec3 glow=vec3(1.,.42,.105);
    vec3 air=vec3(.22,.35,.49)+glow*3.3*exp(-4.1*r);
    float clouds=fbm(p*vec2(3,17)+.05*wind,7);
    vec3 c=air*(1.42+.9*clouds-1.6*p.y)+glow*(9.0*exp(-16.0*r)+24.0*cover(r-.041));
    for(int i=6;i>=0;i--){
        float k=float(i);
        float y=p.y-ridge(p.x,k);
        float h=.33*pow(.51,k);
        float tree=0.0;
        if(k<5. && y<h*1.3 && y>-.05)tree=fir(p,h,k);
        float fog=fbm(p*vec2(3,14)+k*5.1+wind*.11,6);
        float t=.021*pow(2.56,k);
        float bank=smoothstep(.015,.25,-y+.115*fog+.03*wind.y);
        vec3 forest=vec3(.004,.012,.015)*(.63+.59*fbm(p*vec2(45,17),4));
        forest+=vec3(.01,.014,.017)*smoothstep(.005,.15,-y)*(1.+fog);
        float rho=haze*max(.12,.57+.168*wind.y+fog*.48+bank*1.24);
        // Forward scattering on the sunward shoulder of each bank
        vec3 mist=air+glow*exp(-6.*r)*(.53+.7*bank);
        vec3 layer=mix(forest,mist,distanceFog(t,rho));
        c=mix(c,layer,max(tree,cover(y)));
    }
    return c+glow*.45*exp(-24.*abs(r-.041)-7.*r);
}
const vec3 steel=vec3(.009,.014,.019);
void rod(inout vec3 c,vec2 p,vec2 a,vec2 b,float w){
    float d=lineD(p,a,b);
    paint(c,d-w,steel);
    paint(c,lineD(p+vec2(.62,-.58)*w,a,b)-.14*w,vec3(.4,.24,.12));
}
void hub(inout vec3 c,vec2 p,float r){
    paint(c,length(p)-r,steel);
    paint(c,length(p)-r*.67,vec3(.09,.105,.11));
    paint(c,length(p)-r*.48,steel);
    paint(c,length(p+vec2(.001,-.001))-r*.19,vec3(.8,.57,.29));
}
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float shell(vec3 p){
    vec3 b=abs(p)-vec3(.143,.126,.089)+.023;
    b.xz+=.15*sqrt(p.y*p.y+.0016);
    return length(max(b,0.0))+min(max(b.x,max(b.y,b.z)),0.0)-.023;
}
vec3 cabin(vec2 q,float yaw,vec3 bg){
    if(abs(q.x)>.194||abs(q.y)>.16)return bg;
    vec3 ro=vec3(q,.31),rd=vec3(0,0,-1);
    ro.yz=turn(-.13)*ro.yz;
    rd.yz=turn(-.13)*rd.yz;
    ro.xz=turn(yaw)*ro.xz;
    rd.xz=turn(yaw)*rd.xz;
    float t=.12;
    for(int i=0;i<54;i++){
        float d=shell(ro+t*rd);
        if(d<.00008)break;
        t+=d*.94;
        if(t>.5)return bg;
    }
    vec3 p=ro+t*rd;
    if(shell(p)>.00015)return bg;
    vec2 e=vec2(.0003,0);
    vec3 n=normalize(vec3(shell(p+e.xyy)-shell(p-e.xyy),shell(p+e.yxy)-shell(p-e.yxy),shell(p+e.yyx)-shell(p-e.yyx)));
    vec3 v=reflect(rd,n);
    vec3 sun=normalize(vec3(-1,.45,-.22));
    sun.xz=turn(yaw)*sun.xz;
    float key=max(dot(n,sun),0.0);
    float sky=smoothstep(-.2,.65,v.y);
    float x=p.x,y=p.y;
    bool side=abs(n.x)>.71;
    float u=side?p.z:x;
    float pane=side?panel(vec2(u,y-.023),vec2(.059,.064),.013):
        panel(vec2(abs(x)-.059,y-.023),vec2(.052,.065),.009);
    float seam=side?1.:panel(vec2(x,y+.002),vec2(.115,.11),.009);
    float wear=fbm(vec2(u*150.,y*32.),4);
    vec3 enamel=vec3(.45,.017,.006)*(.8+.27*wear);
    float trim=abs(y+.067)-.003;
    enamel=mix(enamel,vec3(.86,.68,.39),cover(trim));
    float base=abs(y+.108)-.006;
    if(y>.097||base<.0||y<-.116)enamel=steel;
    // Satin kick plate and lower louvers
    if(side && abs(u)<.031 && abs(y+.083)<.009)
        enamel*=.28+.72*smoothstep(.1,.8,fract((u+.031)*165.));
    float seamD=min(abs(seam),side?1.:max(abs(x),abs(y)-.11));
    enamel=mix(enamel,steel,cover(seamD-.0014));
    float edge=min(abs(y-.098),abs(base));
    float fres=pow(1.-clamp(dot(n,-rd),0.,1.),4.);
    vec3 light=vec3(.18,.27,.37)*(.6+.42*n.y)+vec3(1.85,.87,.33)*key;
    vec3 c=enamel*light;
    vec3 gold=vec3(1.,.53,.18);
    c+=(.029+.53*fres)*(vec3(.28,.42,.61)*sky+gold*(12.*pow(max(0.,dot(v,sun)),20.)));
    c+=gold*(.45+key)*cover(edge-.0007);
    c*=1.-.65*exp(-abs(y-.097)*95.);
    paint(c,pane-.005,steel);
    // A dark interior behind cold reflected ridgelines
    vec3 glass=vec3(.014,.024,.029)+.24*bg;
    // Far window frame, seat back and a rider facing the light
    float parallax=.095*(yaw+.56);
    vec2 rider=p.xy-vec2(-.061+parallax,.014);
    float coat=panel(rider+vec2(.004,.052),vec2(.031,.038),.021);
    float head=length((rider-vec2(.0,.002))*vec2(1.,.85))-.016;
    float profile=lineD(rider,vec2(-.012,.003),vec2(-.017,-.002))-.002;
    float interior=min(min(coat,min(head,profile)),min(y+.025,abs(x+.024-parallax)-.003));
    if(!side)glass=mix(glass,vec3(.005,.009,.013),cover(interior));
    float horizon=.038*fbm(vec2(u*13.,3.),5)+.23*u+.031+.074*v.y;
    float reflection=smoothstep(horizon-.002,horizon+.002,y);
    glass+=mix(vec3(.006,.014,.023),vec3(.094,.165,.23),reflection)*(.8+v.y);
    glass+=gold*key*key*(.045+.59*reflection);
    glass*=.44+.56*smoothstep(-.039,.071,y);
    glass+=vec3(.089,.103,.117)*exp(-abs(u+.37*y+.031)*159.);
    glass*=1.-.65*exp(-abs(pane)*220.);
    glass*=.95+.06*wear;
    paint(c,pane,glass);
    paint(c,abs(pane+.001)-.00055,vec3(.14,.135,.11));
    if(!side){
        for(int i=-1;i<=1;i+=2){
            vec2 z=vec2(x-float(i)*.012,y+.055);
            paint(c,panel(z,vec2(.007,.003),.002),steel);
            paint(c,panel(z-vec2(0,.001),vec2(.005,.0006),.0005),vec3(.66,.5,.3));
        }
    }
    // Riveted lower sill and white route marking
    if(!side && abs(x)<.103 && abs(y+.095)<.004){
        float pin=length(vec2(mod(x+.01,.02)-.01,y+.095));
        paint(c,pin-.0014,vec3(.31,.17,.08));
    }
    if(!side){
        vec2 z=vec2(x+.075,y+.081);
        float badge=min(lineD(z,vec2(-.011,.006),vec2(-.005,.006)),lineD(z,vec2(-.005,.006),vec2(-.011,-.006)));
        badge=min(badge,abs(panel(z-vec2(.003,0),vec2(.0037,.006),.003))-.0002);
        paint(c,badge-.001,vec3(.83,.62,.33));
    }
    // Skylight interrupted by the carrier and its two feet
    float roof=smoothstep(.114,.124,p.y);
    float shade=exp(-max(0.,abs(q.x-.012)-.056)*58.-abs(q.y-.125)*130.);
    c*=1.-roof*.79*shade;
    c+=roof*gold*.27*exp(-abs(x+.112)*118.);
    return mix(c,vec3(.32,.39,.46),distanceFog(.028,haze*.62));
}
vec3 lift(vec3 c,vec2 p,vec2 wind){
    float cable=.28+.19*p.x+.04*p.x*p.x;
    paint(c,abs(p.y-cable)-.004,steel);
    paint(c,abs(p.y-cable-.003)-.00078,vec3(.68,.38,.18));
    vec2 q=p-vec2(.278,.335912);
    vec2 u=turn(-.242)*q;
    rod(c,u,vec2(-.073,-.016),vec2(.073,-.016),.006);
    for(int i=-1;i<=1;i+=2){
        float x=float(i);
        rod(c,u,vec2(.032*x,-.021),vec2(.06*x,.013),.005);
        hub(c,u-vec2(.06*x,.013),.012);
        hub(c,u-vec2(.035*x,.013),.011);
        hub(c,u-vec2(.053*x,-.014),.009);
    }
    q.y+=.017;
    q=turn(swing*wind.x)*q;
    rod(c,q,vec2(0),vec2(-.036,-.077),.009);
    rod(c,q,vec2(-.036,-.077),vec2(.005,-.159),.009);
    rod(c,q,vec2(.01,-.005),vec2(.014,-.161),.0045);
    rod(c,q,vec2(-.061,-.145),vec2(.061,-.145),.009);
    rod(c,q,vec2(-.046,-.144),vec2(-.046,-.17),.007);
    rod(c,q,vec2(.046,-.144),vec2(.046,-.17),.007);
    hub(c,q+vec2(.0,.143),.011);
    hub(c,q,.014);
    hub(c,q+vec2(.036,.077),.009);
    q.y+=.285;
    return cabin(q,-.56+.042*wind.y,c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    aa=.47/iResolution.y;
    float phase=6.2831853*fract(iTime/period);
    vec2 wind=vec2(cos(phase),sin(phase));
    vec3 color=vec3(0);
    for(int j=0;j<4;j++){
        vec2 p=(fragCoord+aaOffset(j)-.5*iResolution.xy)/iResolution.y;
        vec3 c=lift(landscape(p,wind),p,wind);
        color+=.25*tonemapAgXPunchy(c*(1.-.38*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(color)+ditherTPDF(fragCoord,0),1);
}
