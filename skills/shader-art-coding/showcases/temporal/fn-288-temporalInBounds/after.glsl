// Last light • Atlantic headland
// @render time=0.12
#define DEBUG_MODE 0
const float cycle = 6.283185307;
const float pan = 0.076;
const vec2 lamp = vec2(-0.247,0.257);
const float sea = -0.212;
float px;
float mask(float d){return 1.0-smoothstep(-px,px,d);}
float box2(vec2 p, vec2 b){vec2 a=abs(p)-b;return max(a.x,a.y);}
float sq(float x){return x*x;}
vec2 cam(float t){return pan*vec2(sin(t),0.11*cos(t));}
float clouds(vec2 p,float t){
    vec2 q=p*vec2(2.8,8.0)+vec2(3.1,5.2);
    q+=0.09*vec2(sin(t+q.y*.2),.23*cos(t+q.x*.5));
    return fbm(q+0.53*fbm(q*.8,4),6);
}
vec3 sky(vec2 p,float t){
    float h=max(p.y-sea,0.0);
    float v=clouds(p,t);
    float g=exp(-6.*h-2.8*sq(p.x-.44));
    float edge=h-.118-.16*v+.12*sq(p.x-.4);
    vec3 dusk=mix(vec3(.037,.084,.13),vec3(5.5,1.38,.26),g);
    float billow=fbm(p*vec2(4.,11.)+v*.65+vec2(sin(t)*.07,0.),5);
    vec3 storm=vec3(.022,.060,.103)*exp(-1.93*v-1.28*billow);
    storm+=vec3(1.55,.51,.16)*g*exp(-abs(edge)*6.-2.*billow);
    return mix(dusk,storm,smoothstep(-.05,.09,edge+billow*.09));
}
float beam(vec2 p,float t){
    vec2 q=p-lamp;
    float d=length(q);
    float dir=cos(t);
    float w=.012+.106*d;
    return exp(-sq((q.y+.037*q.x*sin(t))/w)*1.85-1.58*d)*smoothstep(-.01,.06,q.x*dir)*pow(abs(dir),5.0);
}
// Reconstruct the previous sky pass at each older camera origin.
// The evolving lighting is sampled in that exposure, at the same world point.
vec3 exposure(vec2 p,float t,vec2 size){
    float total=0.0, weight=0.0;
    for(int j=0;j<9;j++){
        float old=t-.082*float(j);
        vec2 prevUV=(p-cam(old))/size+.5;
        if(temporalInBounds(prevUV)){
            vec2 border=min(prevUV,1.-prevUV)*iResolution.xy;
            float w=exp(-.26*float(j))*smoothstep(0.,2.,abs(min(border.x,border.y)));
            if(j==0)w=1.;
            total+=w*beam((prevUV-.5)*size+cam(old),old);
            weight+=w;
        }
    }
    return vec3(3.7,2.39,1.04)*total/max(weight,.001)*max(.12,.62+clouds(p,t));
}
vec3 tower(vec3 c,vec2 p,float t){
    vec2 q=p-lamp;
    float x=q.x,y=q.y;
    float r=max(.023,.041-.068*y);
    // Curve the masonry courses very slightly, looking up at the gallery.
    y-=.006*sqrt(max(0.,1.-sq(x/r)))*smoothstep(-.36,-.10,y);
    float u=x/r;
    float key=sqrt(max(0.0,1.0-u*u));
    float light=max(0.0,.98*u+.24*key);
    vec3 wall=vec3(.038,.072,.097)*(.5+.6*key)+vec3(.96,.41,.14)*light*light;
    if(y<-.161 && y>-.236) wall*=vec3(.51,.08,.055);
    wall*=.79+.38*valueNoise(q*412.0)+.29*fbm(q*vec2(120.,18.),4);
    wall*=.46+.54*smoothstep(-.33,-.25,y);
    wall*=.35+.65*smoothstep(.0,.06,-y-.051);
    vec3 iron=vec3(.007,.012,.019);
    float brick=abs(mod(y+.006,.012)-.006);
    float mortar=mask(brick-.0003)+mask(abs(mod(asin(clamp(u,-1.,1.))+.24*mod(floor(y/.012),2.),.48)-.24)*r-.0002);
    wall*=1.-.13*mortar;
    vec2 win=vec2(x+.012,mod(y+.006,.085)-.0425);
    float window=max(length(vec2(win.x,max(0.,win.y-.006)))-.006,-win.y-.012);
    wall=mix(wall,wall*1.8,mask(window-.0028));
    wall=mix(wall,iron,mask(window));
    wall=mix(wall,vec3(.36,.164,.035)*(.55+.45*sin(y*260.)),mask(window+.0017)*smoothstep(.0003,.0013,abs(win.x)));
    wall=mix(wall,vec3(.021,.024,.026),mask(box2(win+vec2(0,.013),vec2(.009,.0015))));
    c=mix(c,wall,mask(max(abs(x)-r,max(y+.043,-.37-y))));
    q.y-=.0055*sqrt(max(0.,1.-sq(x/.066)));
    y=q.y;
    float trim=min(box2(q+vec2(0,.042),vec2(.065,.005)),box2(q+vec2(0,.021),vec2(.065,.0015)));
    trim=min(trim,max(abs(y+.031)-.01,max(abs(x)-.065,abs(mod(x+.008,.016)-.008)-.001)));
    trim=min(trim,max(abs(x)-.063-1.18*(y+.045),abs(y+.055)-.011));
    trim=min(trim,box2(q,vec2(.034,.036)));
    trim=min(trim,max(abs(x)*.65+y-.058,.03-y));
    trim=min(trim,box2(q-vec2(0,.067),vec2(.0014,.017)));
    c=mix(c,iron,mask(trim));
    float rail=box2(q+vec2(0,.037),vec2(.066,.00095));
    c=mix(c,vec3(.119,.078,.038),mask(rail));
    float dome=max(length(vec2(x,.99*(y-.024)))-.039,.029-y);
    c=mix(c,vec3(.012,.022,.029)+vec3(.201,.085,.025)*pow(max(0.,1.-abs(x-.029)*86.),3.),mask(dome));
    float lip=box2(q-vec2(0,.03),vec2(.044,.002));
    c=mix(c,iron,mask(lip));
    c=mix(c,vec3(.052,.041,.023),mask(length(q-vec2(0,.071))-.004));
    float flash=.46+1.6*pow(max(0.,sin(t)),8.);
    c=mix(c,vec3(1.,.46,.15)*flash*(.31+16.*exp(-length(q*vec2(1.,1.45))*103.))*(.85+.15*cos(y*845.)),mask(box2(q,vec2(.029,.021))));
    c=mix(c,iron,mask(max(abs(y)-.022,abs(abs(x)-.017)-.0016)));
    c+=vec3(1.9,.86,.31)*exp(-abs(y)*163.-abs(x)*18.)*pow(max(0.,sin(t)),16.);
    return c+vec3(1.45,.75,.29)*exp(-length(q)*34.)*flash;
}
float ridge(float x){
    float r=abs(x+.245);
    return -.046-.335*r+.099*fbm(vec2(x*9.,5.),6)*smoothstep(.02,.17,r)
        +.024*fbm(vec2(x*33.,4.),4);
}
// Sloping cleavages in the basalt. Nearest and second nearest cells
// determine the open joint, local facet normal and wet highlight.
vec3 basalt(vec2 p){
    vec2 cell=floor(p), f=fract(p);
    vec2 v=vec2(0.);
    float a=9.,b=9.;
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 id=vec2(i,j);
        vec2 q=id+.15+.7*hash22(cell+id)-f;
        float d=dot(q,q);
        if(d<a){b=a;a=d;v=q;}else b=min(b,d);
    }
    return vec3(v,sqrt(b)-sqrt(a));
}
vec3 coast(vec3 c,vec2 p,float t){
    float h=ridge(p.x);
    if(p.y>h+px)return c;
    vec2 q=vec2(p.x-p.y*.51,p.y+.32*p.x);
    float chips=fbm(q*vec2(74.,145.),3);
    vec3 face=basalt(q*vec2(12.,23.)+.29*fbm(q*28.,4)+chips*.18);
    vec3 split=basalt(q*vec2(27.,51.)+chips*.29);
    float light=smoothstep(-.12,.28,dot(face.xy,vec2(-.8,-1.))+split.y*.38+chips*.4);
    float occlusion=smoothstep(.0,.18,face.z)*(.43+.57*smoothstep(.0,.16,split.z));
    float rim=exp(-17.*abs(h-p.y));
    vec3 stone=vec3(.006,.012,.018)*(.33+occlusion)+light*occlusion*
        (vec3(.017,.036,.049)+vec3(.28,.117,.039)*rim*mix(.19,1.,smoothstep(-.43,-.18,p.x)))*max(0.,.68+chips);
    float base=sea-.073+.16*sq(p.x+.25)+.023*fbm(p*vec2(17.,71.),4);
    float foam=fbm(p*vec2(48.,150.)+vec2(sin(t),.55*cos(t)),3);
    float line=base+.008*sin(28.*p.x+t)+.011*foam;
    float wash=exp(-97.*abs(line-p.y))*smoothstep(-.2,.37,foam+.08);
    return mix(c,stone,mask(max(p.y-h,line-p.y)))+vec3(.24,.34,.42)*wash*smoothstep(0.,.018,h-p.y);
}
vec3 house(vec3 c,vec2 p){
    vec2 q=p-vec2(-.133,-.072);
    float x=q.x,y=q.y;
    float side=clamp(x-.029,0.,.052);
    float eave=.032+.15*side;
    float peak=eave+.77*(.033-abs(x-side));
    float grain=valueNoise(p*vec2(144.,439.));
    vec3 plaster=x>.029?vec3(.52,.21,.061):vec3(.039,.061,.073);
    plaster*=(.56+.38*grain+.28*fbm(p*76.,3))*(.21+.79*smoothstep(-.033,.021,y));
    plaster*=.32+.68*smoothstep(.0,.022,peak-y);
    vec2 w=vec2(abs(x)-.014,y-.013);
    if(x>.029)w=vec2(abs(x-.055)-.012,y-.014-.15*side);
    float sash=box2(w,vec2(.006,.009));
    plaster=mix(plaster,vec3(.007,.011,.013),mask(sash-.0019));
    plaster=mix(plaster,vec3(1.08,.41,.072)*(.6+grain),mask(sash)*smoothstep(.0001,.0018,min(abs(w.x),abs(w.y))));
    float walls=max(max(-.033-x,x-.081),max(y-peak,-.105-y));
    c=mix(c,plaster,mask(walls));
    float roof=max(max(-x,x-.088),max(eave-y,y-.058-.16*x));
    roof=max(roof,y-.039-.86*(.088-x));
    vec3 tile=vec3(.036,.021,.019)*(.71+.54*grain+.27*cos(y*802.));
    c=mix(c,tile,mask(roof));
    float trim=max(abs(y+.77*abs(x)-.058)-.0036,abs(x)-.039);
    trim=min(trim,max(abs(y-eave)-.0025,abs(x-.061)-.027));
    float pipe=box2(q-vec2(.044,.06),vec2(.005,.016));
    pipe=min(pipe,box2(q-vec2(.044,.075),vec2(.007,.002)));
    return mix(c,vec3(.009,.011,.013),mask(min(pipe,trim)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=cycle*fract(iTime/3.);
    vec2 size=iResolution.xy/iResolution.y;
    vec2 p=(fragCoord-.5*iResolution.xy)/iResolution.y+cam(t);
    px=.65/iResolution.y;
    vec3 c=sky(p,t)+exposure(p,t,size);
    if(p.y<sea){
        float z=sea-p.y;
        vec2 a=vec2(p.x/(.07+z)*3.,15.*log(.068+z));
        float wave=.5+fbm(a+vec2(.51*cos(t+a.y*.1),.65*sin(t)),3);
        wave=mix(.5,wave,smoothstep(.0,.084,z));
        vec2 ref=vec2(p.x,sea+z+wave*.3);
        c=vec3(.009,.025,.046)+sky(ref,t)*(.08+.47*wave*wave);
        float shade=exp(-6.*z)*smoothstep(-.04,.08,ridge(p.x+.22*(wave-.5))-sea);
        c=mix(c,vec3(.015,.027,.042)*wave,shade);
        c+=vec3(.44,.32,.24)*smoothstep(.72,.96,wave)*exp(-45.*abs(z-.048))*shade;
        c+=vec3(6.,2.6,.67)*(.48+.52*pow(max(0.,sin(t)),6.))*exp(-abs(p.x-lamp.x)*21.)*smoothstep(.65,.92,wave);
    }
    if(p.y>sea){
        for(int i=0;i<3;i++){
            float k=float(i);
            float h=.028+.053*fbm(vec2(p.x*6.,k*7.),6)+(.16-.055*k)*smoothstep(.28,.93,p.x+.08*k);
            c=mix(c,mix(vec3(.012,.026,.038),c,.52-.16*k),mask(p.y-sea-h+.012*k));
        }
    }
    c=house(c,p);
    c=tower(c,p,t);
    c=coast(c,p,t);
    c*=max(.25,1.11-.48*dot(p-cam(t),p-cam(t)));
    if(DEBUG_MODE==5)c=temporalInBounds((p-cam(t-.656))/size+.5)?vec3(.03,.5,.5):vec3(1.,.2,.01);
    fragColor=vec4(linearToSrgb(tonemapAgX(c))+ditherTPDF(fragCoord,0),1.);
}
