// Rain patrol — profile study
// @render time=0.4
const float turn = 6.283185307;
const float searchArc = .15; // lateral travel of the near eye
const float exposure = 1.48;
float phase;
vec3 head, eyeA, eyeB;
void pose(){
    phase=turn*fract(iTime/3.0);
    head=vec3(.53+.045*sin(phase),-.18+.048*cos(phase),.035);
    eyeA=head+vec3(-.03+searchArc*sin(phase-.7),.865+.032*cos(phase),.16);
    eyeB=head+vec3(.69+.09*sin(phase-.3),.635+.095*cos(phase-.8),-.19);
}
// Express the sample in an orthonormal frame along the stalk.
float stalk(vec3 p,vec3 a,vec3 b,float base,float tip){
    vec3 axis=normalize(b-a);
    vec3 side=normalize(cross(axis,vec3(0,0,1)));
    vec3 q=(p-a)*mat3(side,axis,cross(side,axis));
    return sdRoundCone(q,base,tip,length(b-a));
}
float leaf(vec3 p){return p.y+.655-.054*p.x+.22*p.z+.21*p.z*p.z;}
float animal(vec3 p){
    vec3 q=p;
    q.y-=.054*p.x-.22*p.z;
    float wave=sin(29.*q.x-phase*3.);
    q.y+=.005*wave;
    float d=stalk(q*vec3(1,2.45,1),vec3(-1.48,-1.53,0),vec3(.56,-1.44,0),.105,.285)*.4;
    d=smin(d,stalk(p,vec3(-.76,-.442,0),vec3(.235,-.39,0),.273,.216),.12);
    d=smin(d,stalk(p,vec3(.15,-.427,0),head,.249,.169),.133);
    d=smin(d,length(p-head)-.183,.07);
    d=smin(d,length(p-vec3(-.37,-.221,-.03))-.374,.052);
    for(int i=0;i<2;i++){
        float s=float(i)*2.-1.;
        vec3 e=i==0?eyeA:eyeB;
        vec3 a=head+vec3(.036+.076*s,.074,-s*.089);
        vec3 v=p;
        float t=clamp(dot(p-a,e-a)/dot(e-a,e-a),0.,1.);
        v.xy-=t*(1.-t)*vec2(-.128,.105)*sin(phase-.95+s);
        float antenna=stalk(v,a,e,.064,.016);
        antenna=smin(antenna,length(p-e)-.046,.056);
        d=smin(d,antenna,.089);
        vec3 b=head+vec3(.413+.063*s,-.103+.066*s+.043*sin(phase-1.4+.55*s),-.206*s);
        d=smin(d,stalk(p,head+vec3(.12,-.035+.035*s,-s*.088),b,.047,.016),.043);
    }
    return d;
}
vec2 map(vec3 p){
    float d=animal(p),l=leaf(p)*.66;
    return l<d?vec2(l,2):vec2(d,1);
}
// The aperture rolls under the mantle. Each turn has its own depth.
vec3 shell(vec2 u){
    vec2 q=u-vec2(-.69,.046);
    float r=length(q);
    float a=mod(atan(q.y,q.x+.000001)+.643,turn);
    vec3 hit=vec3(-2,0,0);
    for(int i=0;i<5;i++){
        float t=a+turn*float(i);
        float R=.622*exp(-.133*t);
        float f=(r-R)/(.596*R);
        float lip=exp(-1250.*(t-.049)*(t-.049));
        float z=.52-.847*R+.995*R*sqrt(max(0.,1.-f*f))+.018*lip;
        z-=.46*pow(max(0.,1.-t*4.7),4.);
        if(abs(f)<1. && z>hit.x)hit=vec3(z,t,f);
    }
    return hit;
}
vec3 garden(vec2 u){
    float v=valueNoise(u*1.65)+.46*valueNoise(u*3.9)+.13*valueNoise(u*8.);
    float glow=exp(-1.6*dot(u-vec2(1.,.86),u-vec2(1.,.86)));
    vec3 c=vec3(.004,.012,.014)+vec3(.024,.091,.073)*v*v*v;
    c+=glow*vec3(.27,.26,.086)*v;
    for(int i=0;i<54;i++){
        vec2 h=hash22(vec2(i,29));
        float r=.028+.139*hash12(vec2(i,9));
        float d=length(u-(h-.5)*vec2(4,2.5))/r;
        c+=(vec3(.025,.069,.051)+glow*vec3(.94,.72,.33))*h.y*h.y*(1.-smoothstep(.66,1.28,d))*(.68+.31*d);
    }
    return c;
}
float cells(vec2 u){
    vec3 v=voronoiBorder(u,.86);
    return smoothstep(-.035,.205,v.x)*(.94-.6*dot(v.yz,v.yz));
}
vec3 sky(vec3 n,float rough){
    vec3 r=reflect(vec3(0,0,-1),n);
    float top=smoothstep(.24,.94,r.y);
    float window=length((r.xy-vec2(-.4,.69))*vec2(.58,1.75));
    return vec3(.38,.55,.65)*top+
      vec3(1,.91,.77)*(1.-smoothstep(.085,.102+rough,window))*smoothstep(-.2,.5,r.z)*3.6+
      vec3(1,.63,.25)*pow(max(dot(r,normalize(vec3(.86,.66,-.63))),0.),38.)*6.;
}
// Leaf ribs bend away from the midrib. Use the same field through the water.
vec3 blade(vec2 l){
    float rib=l.x-1.25*l.y+.36*l.y*l.y;
    float vein=pow(.5+.5*cos(rib*21.+valueNoise(l*5.)),26.);
    float fibers=valueNoise(vec2(rib*153.,l.y*14.));
    float fleck=valueNoise(l*111.);
    float green=.47*valueNoise(l*7.)+.15*fleck+.21*vein+.21*fibers;
    return mix(vec3(.011,.047,.006),vec3(.213,.411,.044),green*green);
}
vec3 dew(vec3 p,vec3 color,vec2 l,float radius){
    vec3 c=vec3(l.x,.054*l.x-.655-.22*l.y-.21*l.y*l.y,l.y);
    c.y+=.37*radius;
    vec2 uv=(p.xy-c.xy)/radius;
    float k=dot(uv,uv);
    if(k>2.8||p.z>c.z+radius)return color;
    float shadowRadius=length((p.xz-l)/radius+vec2(.49,-.13));
    color*=.33+.67*smoothstep(.74,1.37,shadowRadius);
    if(k>=1.)return color;
    vec3 n=vec3(uv,sqrt(1.-k));
    vec3 x=c+radius*n;
    if(leaf(x)<0.||x.z<p.z)return color;
    vec3 ray=refract(vec3(0,0,-1),n,.751);
    vec3 base=blade(x.xz+ray.xz*radius*1.45);
    float rim=pow(1.-n.z,3.);
    float caustic=exp(-7.*dot(uv+vec2(.39,.49),uv+vec2(.39,.49)));
    vec3 glass=base*(.16+6.*caustic+.45*n.y*n.y)+vec3(.011,.026,.014);
    glass+=vec3(.57,.71,.53)*pow(max(n.y,0.),3.)*.53;
    glass+=(.12+.84*rim)*sky(n,.038);
    glass+=vec3(9.,8.,6.)*pow(max(0.,dot(n,normalize(vec3(.51,.65,.54)))),180.);
    return glass*(.42+.58*smoothstep(.0,.4,leaf(x)/radius));
}
vec3 paint(vec2 u){
    vec3 sh=shell(u);
    vec3 p=vec3(u,1.1);
    float id=0.;
    for(int i=0;i<123;i++){
        vec2 m=map(p);
        if(p.z<=sh.x){id=3.;p.z=sh.x;break;}
        if(m.x<.00038){id=m.y;break;}
        p.z-=m.x*.89;
        if(p.z<-.55 && sh.x<-.55)break;
    }
    if(id==0.)return dew(p,garden(u),vec2(1.13,.103),.142);
    vec2 e=vec2(.001,0);
    vec3 n,albedo;
    float ao=1.,shine=.55,rough=.2,trans=0.;
    vec3 light=normalize(vec3(.91,.69,-.65));
    if(id==3.){
        vec3 dx=shell(u+e.xy)-sh,dy=shell(u+e.yx)-sh;
        n=normalize(vec3(-dx.x,-dy.x,.001));
        float fine=valueNoise(194.*u);
        float growth=sh.y-.18*sh.z+.006*valueNoise(u*7.);
        float stria=growth*208.;
        float ribs=valueNoise(vec2(stria,.9))+ .42*valueNoise(vec2(stria*2.1,sh.z));
        float f=sh.z+.042*valueNoise(u*11.)+.013*ribs+.067*sin(4.*sh.y+sh.z);
        float flecks=valueNoise(vec2(growth*65.,f*16.));
        float pigment=smoothstep(.065,.123,abs(f-.38))*smoothstep(.019,.051,abs(f-.56))*smoothstep(.038,.083,abs(f+.14));
        float amber=clamp(.24+.56*valueNoise(vec2(growth*39.,f*4.))+.29*fine,0.,1.);
        albedo=mix(vec3(.054,.009,.003),mix(vec3(.18,.029,.006),vec3(.91,.383,.092),amber),pigment);
        albedo=mix(albedo,vec3(.92,.64,.35),1.-smoothstep(.061,.089,sh.y));
        albedo*=.55+.45*ribs+.23*flecks;
        albedo*=.48+.52*smoothstep(.0,.07,sh.y);
        albedo+=vec3(.27,.116,.049)*smoothstep(.61,.88,flecks)*(.5+.5*pigment);
        vec2 tangent=normalize(vec2(-u.y+.046,u.x+.69)+.00001);
        n=normalize(n+vec3(tangent*(ribs-.72)*.31+.032*(fine-.5),.0)*smoothstep(.055,.22,length(u+vec2(.69,-.046))));
        ao=.19+.81*smoothstep(-.02,.34,p.z);
        trans=.32;
    }else{
        float d=map(p).x;
        n=normalize(vec3(map(p+e.xyy).x,map(p+e.yxy).x,map(p+e.yyx).x)-d);
        if(id==2.){
            vec2 l=p.xz;
            float rib=l.x-1.25*l.y+.16*l.y*l.y;
            float vein=pow(.5+.5*cos(rib*19.+valueNoise(l*5.)),12.);
            float fleck=valueNoise(l*108.);
            albedo=blade(l);
            n=normalize(n+vec3(.13*(fleck-.5),0,.11*vein+.092*valueNoise(l*73.)));
            float contact=max(0.,animal(p+vec3(0,.015,0)));
            ao=.037+.963*smoothstep(.0,.205,contact);
            // Penumbra towards the camera from the low sun behind the animal.
            float vis=1.;
            for(int j=1;j<=10;j++){
                float travel=.044*float(j);
                vis=min(vis,clamp(6.*animal(p+travel*light)/travel,0.,1.));
            }
            ao*=.27+.73*vis;
            shine=.083;
        }else{
            float foot=1.-smoothstep(.083,.147,leaf(p));
            // Carry the tubercles with the neck and with the moving feelers.
            vec2 v=u-(head.xy-vec2(.53,-.18))*smoothstep(-.39,.44,u.x);
            vec3 a=mix(eyeA,eyeB,smoothstep(.66,.77,u.x));
            float t=clamp(dot(p-head,a-head)/dot(a-head,a-head),0.,1.);
            vec2 rest=mix(vec2(-.03,.865),vec2(.69,.635),smoothstep(.66,.77,u.x));
            v-=t*(a.xy-head.xy-rest)*smoothstep(-.11,.18,u.y);
            v+=vec2(.13*p.z,-.29*v.x+.25*p.z);
            v+=.019*vec2(valueNoise(v*13.),valueNoise(v*9.+31.));
            vec2 k=v*vec2(24.,43.);
            float c=cells(k);
            vec2 grad=vec2(cells(k+vec2(.082,0)),cells(k+vec2(0,.082)))-c;
            float pore=valueNoise(v*156.);
            n=normalize(n+vec3(-grad*.66+(pore-.5)*.107,0));
            float flank=.31*c+.27*pore+.34*valueNoise(v*8.)+.108;
            albedo=mix(vec3(.064,.021,.01),vec3(.62,.303,.113),flank*flank);
            albedo=mix(albedo,vec3(.57,.34,.168)*(.73+.21*sin(95.*u.x+4.*pore)),foot);
            float eye=min(distance(p,eyeA+vec3(.012,.014,.039)),distance(p,eyeB+vec3(.012,.014,.039)));
            float iris=1.-smoothstep(.019,.026,eye);
            albedo=mix(albedo,vec3(.003,.002,.001),iris);
            ao=(.15+.85*smoothstep(0.,.118,leaf(p)))*( .39+.61*smoothstep(-.075,.142,distance(u,vec2(-.646,.03))-.635));
            trans=(.37+.73*smoothstep(-.13,.16,p.y))*(1.-iris);
            shine=.56;
            rough=.059;
        }
    }
    float diffuse=dot(n,light);
    float edge=pow(1.-max(0.,n.z),2.);
    vec3 lighting=vec3(.34,.41,.5)*(.62+.43*n.y)+vec3(3.5,2.39,1.18)*max(0.,diffuse);
    vec3 scatter=trans*vec3(1.,.47,.125)*(.17+.86*edge)*smoothstep(-.52,.45,diffuse);
    vec3 color=ao*(albedo*lighting+scatter+shine*(.23+1.37*edge)*sky(n,rough));
    if(id==2.){
        color=dew(p,color,vec2(1.13,.103),.142);
        color=dew(p,color,vec2(1.398,.405),.055);
        color=dew(p,color,vec2(.894,.335),.031);
        color=dew(p,color,vec2(-.96,.514),.062);
        color=dew(p,color,vec2(-.805,.571),.021);
        color=dew(p,color,vec2(.21,.802),.046);
    }
    return color;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    pose();
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=(vec2(i%2,i/2)-.5)*.5;
        vec2 u=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        sum+=tonemapAgXPunchy(exposure*paint(u)*exp(-.238*dot(u,u)));
    }
    fragColor=vec4(linearToSrgb(.25*sum)+ditherTPDF(fragCoord,0),1);
}
