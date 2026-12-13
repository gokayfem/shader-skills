// Nocturne | eight notes on a pneumatic player piano
// @render time=1.2
#define DEBUG_MODE 0
#define SAMPLES 16
const float TRAVEL=.42;
float cycle;
float press(float x){
    float beat=-9.;
    if(x==.5)beat=0.;
    if(x==0.)beat=1.;
    if(x==1.5)beat=2.;
    if(x==2.)beat=3.;
    if(x==4.)beat=4.;
    if(x==3.5)beat=5.;
    if(x==1.)beat=6.;
    if(x==3.)beat=7.;
    if(beat<0.)return 0.;
    float t=8.*fract(cycle-beat*.125);
    return smoothstep(0.,.22,t)*(1.-smoothstep(.96,1.57,t))
           -.028*exp(-12.*abs(t-1.68))*sin(16.*(t-1.57))*smoothstep(1.56,1.61,t)*(1.-smoothstep(2.,2.3,t));
}
vec3 keySpace(vec3 p,float id){
    float a=press(id)*TRAVEL/10.;
    p.yz=mat2(cos(a),-sin(a),sin(a),cos(a))*(p.yz+vec2(0,7))-vec2(0,7);
    p.x-=id;
    return p;
}
float sharpKey(float i){
    float k=mod(i,7.);
    return k==2.||k==6.?0.:1.;
}
vec2 nearer(vec2 h,float d,float m){return d<h.x?vec2(d,m):h;}
vec2 map(vec3 p){
    vec2 h=vec2(p.y+1.58,4);
    h=nearer(h,sdBox(p-vec3(0,2.4,-3.83),vec3(50,1.72,.72))-.07,3.);
    h=nearer(h,sdBox(p-vec3(0,.626,-3.14),vec3(50,.055,.21))-.022,5.);
    h=nearer(h,sdBox(p-vec3(0,.81,-3.04),vec3(50,.044,.06))-.04,6.);
    h=nearer(h,sdBox(p-vec3(0,-1.43,3.4),vec3(50,.65,.28))-.07,3.);
    h=nearer(h,sdBox(p-vec3(0,-.753,3.55),vec3(50,.018,.025))-.02,6.);
    if(p.y-.55>h.x)return h;
    for(int j=-1;j<=1;j++){
        float i=floor(p.x+.5)+float(j);
        vec3 q=keySpace(p,i);
        float left=.294*sharpKey(i-1.),right=.294*sharpKey(i);
        vec3 back=q-vec3(.5*(left-right),-.56,-1.75);
        float d=sdBox(q-vec3(0,-.59,1.76),vec3(.44,.465,1.108))-.025;
        d=min(d,sdBox(back,vec3(.44-.5*(left+right),.435,2.44))-.025);
        h=nearer(h,d,7.);
        float cap=sdBox(q-vec3(0,-.05,1.82),vec3(.456,.024,1.154))-.026;
        cap=min(cap,sdBox(back-vec3(0,.51,0),vec3(.456-.5*(left+right),.024,2.44))-.026);
        h=nearer(h,cap,1.);
        if(right>0.){
            q=keySpace(p,i+.5);
            q.z+=.24*max(0.,q.y);
            q.x*=1.+.16*clamp(q.y,0.,.54);
            h=nearer(h,.82*(sdBox(q-vec3(0,-.26,-1.85),vec3(.197,.742,2.355))-.055),2.);
        }
    }
    return h;
}
float sqrP(float x){return x*x;}
float strip(float x,float w,float blur){return 1.-smoothstep(w,w+blur,abs(x));}
// Radiance of a tall sash window and a warm strip from the room.
vec3 studio(vec3 p,vec3 r,float blur){
    vec2 w=p.xy+r.xy*(p.z+5.)/max(.04,-r.z);
    float glass=strip(w.x-6.,2.3,blur)*strip(w.y-5.,2.6,blur)*step(r.z,0.);
    glass*=1.-.86*strip(w.x-6.,.09,blur);
    glass*=1.-.76*strip(w.y-5.3,.1,blur);
    return vec3(.04,.06,.1)+glass*vec3(5,7,10)
        +vec3(12,7,3)*strip(r.x+.66,.055,.06+blur*.05)*smoothstep(.0,.6,r.y)
        +vec3(1.5,1.2,.9)*smoothstep(.65,1.,r.y);
}
// Gilt intarsia. Opposed leaves grow from alternating nodes along a sine stem.
float inlay(vec2 p){
    float y=p.y-1.31;
    float band=abs(y);
    float f=strip(band-.258,.006,.008)+strip(band-.225,.002,.007);
    float x=mod(p.x+.47,.94)-.47;
    f+=strip(y-.085*sin(6.684*p.x),.004,.009);
    vec2 u=vec2(x,y)*sign(x+.00001);
    vec2 v=vec2(.87*u.x+.49*u.y,-.49*u.x+.87*u.y);
    float leaf=length((v-vec2(.185,.02))*vec2(6.8,25.));
    f+=smoothstep(.16,.43,abs(v.y-.02)*25.)*(1.-smoothstep(.83,1.,leaf));
    f+=strip(length(vec2(x,y))-.057,.006,.009);
    f+=strip(length(vec2(abs(x)-.47,y)),.028,.012);
    return min(1.,f);
}
vec3 shade(vec3 ro,vec3 rd){
    float t=0.;
    vec2 h=vec2(0);
    for(int i=0;i<128;i++){
        h=map(ro+t*rd);
        if(h.x<.00055||t>36.)break;
        t+=h.x;
    }
    if(h.x>.005||t>36.)return vec3(.003);
    vec3 p=ro+rd*t,n=calcNormal(p,.0017);
    if(DEBUG_MODE==2)return n*.5+.5;
    float m=h.y;
    vec3 l=normalize(vec3(1.,.71,-.54));
    float s=softShadow(p+.003*n,l,.008,6.,5.);
    float ao=calcAO(p,n,.5)*calcAO(p,n,.14);
    float sun=.055+.945*strip(p.x-.65*p.z-1.6+.88*p.y,2.12,1.45);
    vec3 base=vec3(.007,.004,.002),spec=vec3(.035);
    float blur=.92;
    if(m==1.||m==7.||m==2.){
        float id=m==2.?floor(p.x)+.5:floor(p.x+.5);
        vec3 q=keySpace(p,id);
        float seed=hash12(vec2(id,5.));
        vec2 u=vec2(q.x+seed*12.,q.z+q.y);
        u.x+=.013*valueNoise(u*3.)+.008*sin(3.*u.y);
        float streak=valueNoise(u*vec2(113,4));
        float stain=valueNoise(u*vec2(5,1.7));
        float pores=valueNoise(u*vec2(183,38));
        float wear=exp(-4.*sqrP(q.x)-1.8*sqrP(q.z-1.86));
        float edge=smoothstep(.39,.48,abs(q.x));
        float age=.48*seed+.22*stain+.16*streak+.22*edge-.24*wear;
        base=mix(vec3(.91,.82,.67),vec3(.63,.376,.14),age);
        // Cap stock seam, amber deposits near edges and wear in the playing zone.
        float seam=strip(q.z-.66,.003,.009);
        base*=vec3(1.,.99,.96)*(.955+.088*pores-.18*seam);
        base*=1.-.24*edge*stain;
        base*=1.-.19*smoothstep(.71,.92,pores)*smoothstep(.52,.8,stain);
        if(m==7.)base*=vec3(.74,.62,.49)*(.76+.34*streak);
        if(m==2.){
            base=vec3(.018,.015,.014)*(.52+.7*streak+.48*stain);
            blur=.52+.43*stain;
        }
        // Fine arcs from wiping across the tops. Key-local, interrupted in worn patches.
        float arc=length(vec2(q.x+seed-.5,q.z+1.9))+.013*stain;
        float line=strip(fract(arc*9.+seed)-.5,.008,.095);
        float scuff=line*smoothstep(.56,.83,valueNoise(u*vec2(8,42)));
        spec*=(.58+.3*streak+.36*wear+.3*pores)*(1.-.62*scuff);
        base+=vec3(.017,.014,.011)*scuff;
        n=normalize(n+vec3(.024*(streak-.5),0.,.008*(pores-.5))*abs(n.y));
    }
    if(m==3.){
        vec2 u=vec2(p.x,p.y+.8*p.z);
        u.y+=.14*valueNoise(u*vec2(.48,2.))+.035*sin(u.x*3.);
        float ring=valueNoise(u*vec2(1.5,46.));
        base=vec3(.118,.024,.008)*(.22+ring*.62+valueNoise(u*vec2(.85,8.)));
        float burl=valueNoise(u*vec2(5,110));
        base*=.62+.42*burl+.44*ring;
        float gold=inlay(p.xy)*step(.99,n.z);
        spec=mix(vec3(.052),vec3(.91,.53,.14)*(.52+.48*burl),gold);
        base=mix(base,vec3(.59,.29,.06),gold);
        blur=.31;
    }
    if(m==5.){
        base=vec3(.58,.009,.026)*(.37+valueNoise(p*105.));
        spec=vec3(.002);
    }
    if(m==6.){
        spec=vec3(.83,.48,.12)*(.53+.42*valueNoise(p.xy*vec2(14,93)));
        base=spec*.24;
        blur=.29;
    }
    vec3 r=reflect(rd,n);
    float fres=pow(clamp(1.+dot(n,rd),0.,1.),5.);
    float visibility=softShadow(p+n*.004,r,.012,3.6,3.1);
    vec3 light=vec3(.147,.206,.34)*(.67+.33*n.y)*ao;
    light+=vec3(4.8,3.15,1.64)*max(0.,dot(n,l))*sun*s;
    // Long cool bounce card above the player, across the curved shoulders.
    float shoulder=exp(-40.*sqrP(r.y-.91));
    float glint=exp(-260.*sqrP(r.z-.41));
    vec3 col=base*light;
    col+=spec*ao*(vec3(.41,.57,.79)*shoulder*(.28+.72*smoothstep(-2.,2.,p.x))
                 +vec3(2.,1.43,.82)*glint);
    col+=base*vec3(.33,.186,.077)*ao*max(n.z,0.);
    if(m==2.)col+=vec3(.014,.009,.006)*ao*abs(n.x)*smoothstep(-.3,.45,p.y);
    col+=mix(spec,vec3(.94),fres)*mix(vec3(.17,.12,.075)*ao,studio(p,r,blur),visibility);
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    cycle=fract(iTime/3.);
    vec3 target=vec3(1,0,.2);
    vec3 ro=vec3(-7.6,6.9,9.4);
    mat3 cam=cameraMatrix(ro,target,-.035);
    vec3 c=vec3(0);
    for(int j=0;j<SAMPLES;j++){
        float a=float(j)*2.39996;
        vec2 disk=vec2(cos(a),sin(a))*sqrt((float(j)+.5)/float(SAMPLES));
        vec2 uv=(2.*(fragCoord+fract(vec2(.754877666,.569840296)*float(j)+.5)-.5)-iResolution.xy)/iResolution.y;
        vec3 dir=cameraRay(cam,uv,4.06);
        vec3 lens=cam*vec3(disk.yx*.084,0.);
        vec3 rd=normalize(dir*length(target-ro)/dot(dir,cam[2])-lens);
        c+=tonemapAgX(shade(ro+lens,rd)*1.26);
    }
    fragColor=vec4(linearToSrgb(c/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
