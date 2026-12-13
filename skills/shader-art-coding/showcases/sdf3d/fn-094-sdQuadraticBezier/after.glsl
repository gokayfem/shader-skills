// Dicentra | last light
// @render time=0.65
#define DEBUG_MODE 0
#define AA 2
const float WIND=.084;
float phase, seed, opening, bud;
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float unite(float a,float b,float k){
    float h=max(0.,k-abs(a-b));
    return min(a,b)-.25*h*h/k;
}
vec3 branch(float x){
    return vec3(x,-.73+.133*(x-.42)*(x-.42)+.021*sin(phase)*(x+2.),.054*x);
}
float wood(vec3 p){
    vec3 a=branch(-2.1), c=branch(1.49);
    vec3 b=2.*branch(-.305)-.5*(a+c);
    return sdQuadraticBezier(p,a,b,c)-(.024-.009*p.x);
}
// Petals are paired tapered sweeps. Compress the free lip into a ribbon.
vec2 flower(vec3 p){
    float stalk=sdQuadraticBezier(p,vec3(0,-.242,0),vec3(-.075,-.12,.025),vec3(.0,.107,0));
    float d=stalk-.013-.023*smoothstep(-.095,.014,p.y)-.009*(1.-smoothstep(-.24,-.19,p.y));
    vec2 h=vec2(d,1);
    // Sheltering bract at each node.
    vec3 blade=p-vec3(-.009,-.227,0.);
    blade.xy=turn(.52+.31*sin(seed))*blade.xy;
    blade.y+=.024*sin(blade.x*16.);
    float scale=clamp(blade.x/.173,0.,1.);
    float leaf=length(vec3(blade.x-.173*scale,blade.y,blade.z*1.6))-.026*sin(scale*3.14159)-.001-.008*(1.-scale);
    if(leaf<h.x)h=vec2(leaf,1);
    p.y+=p.x*.034*cos(seed);
    p.x=abs(p.x);
    if(bud>.5){
        float fold=sdQuadraticBezier(p,vec3(.077,.193,0),vec3(.138,.355,0),vec3(.02,.592,0));
        fold-=.187-.154*smoothstep(.22,.659,p.y);
        if(fold<h.x)h=vec2(fold,2);
        return h;
    }
    float v=smoothstep(.135,.65,p.y);
    float r=.214-.148*v+.014*sin(seed)*v;
    vec3 q=p;
    q.z*=1.08;
    q.x+=.014*sin(9.*p.y+seed)*v;
    float seam=.009*exp(-p.x*49.);
    d=sdQuadraticBezier(q,vec3(.143,.218,0),vec3(.142,.389,.015),vec3(.078,.59,0))-r+seam;
    float lip=sdQuadraticBezier(p*vec3(1,1,.56),vec3(.083,.544,0),
         vec3(.189,.758,.005),vec3(.233+.092*opening,.511+.104*(1.-opening),.037));
    lip-=.005+.036*(1.-smoothstep(.081,.317,p.x));
    d=unite(d,lip,.053);
    if(d<h.x)h=vec2(d,2);
    float tip=smoothstep(.62,.92,p.y);
    float lower=sdQuadraticBezier(p,vec3(.019,.328,0),vec3(.031,.73,.028),vec3(.016,.831,0));
    lower-=.048+.027*tip+.016*(1.-smoothstep(.48,.66,p.y));
    if(lower<h.x)h=vec2(lower,3);
    return h;
}
vec2 field(vec3 p,bool stem){
    if(stem)return vec2(wood(p),1);
    return flower(p);
}
vec3 garden(vec2 uv){
    vec2 u=uv+.017*vec2(sin(phase),cos(phase));
    float light=exp(-1.95*dot(u+vec2(1.,1.),u+vec2(1.,1.)));
    float f=fbm(u*1.07+4.,3);
    float sky=smoothstep(-.42,.53,f-.24*u.y);
    vec3 col=mix(vec3(.0015,.005,.009),vec3(.033,.135,.112),sky*sky);
    col+=vec3(.65,.46,.17)*light*(.065+sky*.55);
    for(int i=0;i<76;i++){
        vec2 a=hash22(vec2(float(i),42));
        vec2 c=(a-.5)*vec2(4.1,2.5);
        float l=length(u-c);
        float r=.023+.16*hash12(a*23.);
        float blur=.011+.072*hash12(a*98.);
        float disk=1.-smoothstep(r-blur,r+blur,l);
        float exposure=pow(hash12(a*33.),5.)*(.09+1.7*light+.13*sky);
        col+=mix(vec3(.48,.86,.67),vec3(1.5,.95,.4),smoothstep(.0,.45,light))*disk*exposure;
    }
    return col;
}
// Intersect the viewing ray with a spherical water cap on the petal.
// Find its contact in flower space so the glint can move independently.
vec3 dew(vec3 color,vec3 p,vec3 eye,vec3 sun,vec2 xy,float radius){
    if(distance(p.xy,xy)>radius*2.5)return color;
    vec3 center=vec3(xy,.235);
    for(int k=0;k<6;k++)center.z-=flower(center).x;
    center.z-=.19*radius;
    vec3 delta=(p-center)/radius;
    float z=dot(delta,eye);
    vec3 plane=delta-eye*z;
    float r2=dot(plane,plane);
    float disc=sqrt(max(0.,1.-r2));
    if(z>disc||r2>1.)return color*(1.-.31*exp(-1.6*r2));
    vec3 n=plane+eye*disc;
    vec3 refl=reflect(-eye,n);
    float fres=.021+.979*pow(1.-disc,5.);
    vec3 env=mix(vec3(.03,.09,.06),vec3(2.,2.35,2.8),smoothstep(-.23,.86,-refl.y+.18*refl.x));
    float focus=pow(max(0.,dot(n,normalize(eye-.74*sun))),17.);
    vec3 through=color*(.26+2.8*focus)+vec3(.54,.096,.064)*focus;
    float glint=pow(max(0.,dot(refl,sun)),39.);
    glint+=.49*pow(max(0.,dot(refl,normalize(sun+eye))),68.);
    return mix(through,env,fres)+vec3(9.,7.,4.)*glint;
}
vec3 shade(vec3 p,vec3 n,float id,vec3 eye,vec3 sun,bool stem){
    // Parametrise creases in the moving flower's local frame.
    float side=sign(p.x);
    float arc=atan(max(.001,p.z),abs(p.x)-.158+.164*p.y);
    vec2 st=vec2(arc*5.+seed,p.y*3.);
    if(id>2.5)st.x=12.*p.x;
    if(id<1.5)st=stem?vec2((p.y-branch(p.x).y)*115.,p.x*4.):vec2(168.*p.x,p.y*8.);
    float warp=gradientNoise(st*vec2(.74,1.9));
    float vein=st.x+.84*warp+.25*sin(st.y*3.+seed);
    float rib=sin(6.28318*vein);
    float fibers=gradientNoise(vec2(vein*3.4,st.y*2.5));
    float cells=gradientNoise(p*128.+seed);
    vec3 tangent=stem?vec3(0,1,0):vec3(side,0,0);
    n=normalize(n+tangent*(.049*rib+.115*fibers)+.064*gradientNoise(p*85.)*vec3(.3,1,.6));
    float nv=max(0.,dot(n,eye));
    float nl=dot(n,sun);
    float edge=pow(max(0.,1.-nv),2.);
    float occ=1.;
    float shadow=1.;
    for(int j=1;j<=5;j++){
        float t=.011*float(j*j);
        occ-=.13*clamp(1.-field(p+n*t,stem).x/t,0.,1.);
        shadow=min(shadow,clamp(3.5*field(p+sun*t+n*.004,stem).x/t,0.,1.));
    }
    vec3 albedo=vec3(.18,.32,.037);
    if(id>1.5){
        float fade=smoothstep(.295,.638,p.y+.017*rib);
        albedo=mix(vec3(.87,.005,.067),vec3(1.,.185,.28),fade);
        albedo=mix(albedo,vec3(1.,.48,.53),smoothstep(.6,.676,p.y)*smoothstep(.09,.18,abs(p.x)));
        albedo*=1.-.56*exp(-38.*abs(p.x));
        albedo*=mix(vec3(.63,.22,.28),vec3(1.),smoothstep(.008,.057,abs(p.x)));
        albedo+=vec3(.075,.037,.025)*(.8+fibers)*pow(.5+.5*cos(6.28318*vein),8.);
    }
    if(id>2.5){
        albedo=mix(vec3(.45,.033,.119),vec3(.97,.86,.68),smoothstep(.59,.75,p.y+.028*rib));
        occ*=.36+.64*smoothstep(.59,.79,p.y);
        albedo*=1.-.43*exp(-74.*abs(p.x));
    }
    albedo*=1.+.066*rib+.32*fibers+.23*cells;
    vec3 fill=vec3(.23,.34,.53)*(.53-.35*n.y)+vec3(.08,.055,.024);
    vec3 key=vec3(3.9,2.75,1.62)*shadow*max(nl,0.);
    vec3 col=albedo*(fill+key)*occ*occ;
    float trans=pow(clamp(.54+.46*nl,0.,1.),2.)*(.35+1.9*edge);
    col+=albedo*vec3(2.6,1.37,.98)*trans*occ;
    vec3 halfDir=normalize(sun+eye);
    float nh=max(0.,dot(n,halfDir));
    col+=vec3(1.,.86,.62)*shadow*(.44*pow(nh,22.)+1.36*pow(nh,92.));
    col+=vec3(.17,.25,.32)*occ*(.08+edge)*smoothstep(.1,.95,-reflect(-eye,n).y);
    if(id==2. && seed>2. && seed<3.){
        col=dew(col,p,eye,sun,vec2(.189,.294),.042);
        col=dew(col,p,eye,sun,vec2(.238,.226),.014);
        col=dew(col,p,eye,sun,vec2(.126,.324),.009);
        col=dew(col,p,eye,sun,vec2(-.218,.148),.022);
    }
    if(id==2. && seed<1.)col=dew(col,p,eye,sun,vec2(-.128,.32),.026);
    if(DEBUG_MODE==2)return n*.5+.5;
    if(DEBUG_MODE==3)return vec3(id==1.?1.:0.,id==2.?1.:0.,id==3.?1.:0.);
    return col;
}
void trace(inout vec3 col,vec3 p,bool stem,float angle,float yaw){
    vec3 eye=vec3(-sin(yaw),0,cos(yaw));
    vec3 sun=normalize(vec3(-.77,-.81,-.43));
    sun.xy=turn(angle)*sun.xy;
    sun.xz=turn(yaw)*sun.xz;
    for(int i=0;i<105;i++){
        vec2 h=field(p,stem);
        if(h.x<.00042){
            vec2 e=vec2(.0012,0);
            vec3 n=normalize(vec3(field(p+e.xyy,stem).x-field(p-e.xyy,stem).x,
                     field(p+e.yxy,stem).x-field(p-e.yxy,stem).x,
                     field(p+e.yyx,stem).x-field(p-e.yyx,stem).x));
            col=shade(p,n,h.y,eye,sun,stem);
            return;
        }
        p-=eye*h.x*(stem?.94:.59);
        if(dot(p,eye)<-.43)return;
    }
}
vec3 scene(vec2 uv,vec3 col){
    seed=0.;
    opening=1.;
    bud=0.;
    if(abs(uv.y-branch(uv.x).y)<.075)trace(col,vec3(uv,.28),true,0.,0.);
    for(int i=0;i<4;i++){
        float x=i==0?-1.081:i==1?-.044:i==2?.865:1.49;
        float size=i==0?1.069:i==1?1.293:i==2?.957:.675;
        seed=float(i)*2.39;
        bud=step(2.5,float(i));
        opening=.79+.16*cos(seed)+.045*sin(phase*2.+seed);
        vec2 q=(uv-branch(x).xy)/size;
        float a=.068*sin(seed*2.)+WIND*sin(phase-.34*seed)+.038+.017*cos(seed);
        float y=.81*sin(seed+.48)+.075*cos(phase-.46*seed);
        q=turn(a)*q;
        q.y-=.242;
        if(abs(q.x)>.435||q.y<-.49||q.y>.97)continue;
        vec3 p=vec3(q,.41);
        p.xz=turn(y)*p.xz;
        trace(col,p,false,a,y);
    }
    return col;
}
void mainImage(out vec4 color,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    uv.y=-uv.y;
    vec3 bg=garden(uv),col=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 off=((vec2(i,j)+.5)/float(AA)-.5)*2./iResolution.y;
        col+=tonemapAgX(1.32*scene(uv+off,bg));
    }
    color=vec4(linearToSrgb(col/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
