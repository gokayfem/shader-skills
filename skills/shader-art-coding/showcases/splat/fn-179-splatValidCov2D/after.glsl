// Foxfire | low angle, beneath the lamellae
// @render time=1.2
#define DEBUG_MODE 0
const float TAU_L=6.283185307;
const float MAX_SIGMA=8.0; // standard deviation at 540p
float px, phase;
float bell(float x){return exp(-x*x);}
float edge(float d){return 1.0-smoothstep(-px,px,d);}
float sq(float x){return x*x;}
vec3 woodland(vec2 p){
    float m=fbm(p*3.6,4);
    float shafts=valueNoise(vec2(11.0*p.x-3.0*p.y+m,1.0+p.y));
    float key=bell(length((p-vec2(-.64,.46))*vec2(1.8,1.6)));
    vec3 c=vec3(.011,.062,.081)*(.18+shafts*1.4)*(.7+.6*p.y+m)*(.45+key*3.0);
    for(int i=0;i<58;i++){
        vec3 r=hash33(vec3(float(i),22,4));
        vec2 center=(r.xy-.5)*vec2(2,1.3)+.003*sin(phase+r.xy*5.0);
        float d=length(p-center);
        float radius=.013+.102*sq(r.z);
        float blur=.008+.018*r.y;
        c+=mix(vec3(.22,.46,.43),vec3(.47,.51,.24),r.x)*r.z*r.z*
           (.026+key*.49)*smoothstep(-.42,.42,p.y)*(1.0-smoothstep(radius-blur,radius+blur,d));
    }
    return max(c,vec3(.0005));
}
float ground(float x){
    return -.325-.068*x+.105*fbm(vec2(x*4.8,17),5);
}
// The local cap cross section is sampled at the same x on both skins.
// At the silhouette their heights meet. Thin ribs terminate at the rolled lip.
void fruit(inout vec3 c,vec2 p,vec2 base,float w,float tilt,float h,float id){
    vec2 q=(p-base)/w;
    q.y-=tilt*q.x;
    float X=q.x;
    float s=-q.y/h;
    float pulse=.94+.105*sin(phase+id);
    vec3 light=vec3(1,.225,.033)*pulse;
    float halo=bell(length(q*vec2(1.28,2.8)));
    c+=light*.28*halo;
    if(abs(X)>1.11 || q.y>.73 || s>1.28)return;
    float n=fbm(q*6.0+id,4);
    float grit=fbm(q*53.0,3);
    float side=1.0;
    float chord=sqrt(max(.0,side*side-X*X));
    float fold=.017*sin(9.0*X+id)+.012*sin(18.0*X+2.1)+.005*sin(43.0*X);
    float apex=.49*chord*(1.0+.17*chord-.16*X)+.018*n+.005*grit;
    float back=chord*(.30+fold+.024*n);
    float front=-chord*(.31+.029*sin(8.0*X)+.017*n+.004*grit);
    float lip=.009+.014*chord;
    float u=acos(clamp(X,-1.0,1.0));
    float pleat=sin(103.0*u+1.6*n);
    float topDist=(apex-q.y)*max(.22,chord);
    float band=(q.y-back)/max(.001,apex-back);
    float ridges=pleat*.45+grit+.3*sin(179.0*u+2.0*n);
    float lobe=bell((X+.55+.09*band)*3.3);
    vec3 skin=mix(vec3(.17,.012,.002),vec3(.77,.082,.008),clamp(.58-.52*X+n+.24*grit,0.0,1.0));
    skin*=.63+.26*band+.18*ridges;
    skin+=light*(.1+.6*bell((band-.02)*5.0))*(1.0+.34*ridges);
    skin+=vec3(.65,.85,1)*lobe*(.21+1.4*bell((band-.75+n*.17+grit*.18)*9.0))*
        max(0.0,.42+grit*1.7+pleat*.21);
    skin+=vec3(1.6,.92,.36)*bell(topDist*105.0)*(.65-.4*X);
    // Light raised scales on the cuticle, with a shaded lower edge.
    vec2 cell=vec2(22.0*X,29.0*(q.y-.35*apex))+n;
    vec3 speck=hash33(vec3(floor(cell),id));
    vec2 spot=fract(cell)-.5-.61*(speck.xy-.5);
    float rad=.015+.14*sq(speck.z);
    skin*=1.0-.48*edge((length(spot+vec2(.0,.09))-rad)*w/36.0);
    skin+=vec3(1.1,.54,.19)*speck.z*edge((length(spot)-rad)*w/36.0);
    float outside=abs(X)-side;
    c=mix(c,max(skin,vec3(0)),edge(w*max(outside,max(-topDist,front-q.y))));
    float Y=q.y/max(.15,q.y>0.0 ? back/max(chord,.01) : -front/max(chord,.01));
    float r=length(vec2(X,Y));
    float ang=atan(Y,X+.000001);
    float curve=ang*9.0+(.43*n+.39*sin(ang*7.0))*(1.0-r)+.055*sin(ang*17.0);
    float rib=curve*6.0/TAU_L;
    float idx=mod(floor(rib),54.0);
    float rnd=hash12(vec2(idx,id));
    float blade=abs(fract(rib)-.5);

    float splitter=smoothstep(.42+.31*rnd,.55+.31*rnd,r);
    float ribWidth=min(.255,.074+px*5.0/(w*max(r,.14)));
    float fins=bell(blade/ribWidth)+splitter*.83*bell((.5-blade)/ribWidth);
    float depth=.125+1.18*smoothstep(.09,.94,r);
    vec3 gills=(vec3(.155,.017,.002)+light*(.24+fins*2.3+.41*rnd+.4*grit))*depth;
    gills+=vec3(1,.67,.25)*fins*sq(r)*1.2;
    gills*=1.0-.52*bell((r-.94)*33.0);
    gills*=.78+.20*sin(ang*3.0+r*4.0)+.08*sin(ang*17.0+3.0*n)+.15*n;
    gills+=vec3(.46,.077,.006)*bell((X+.6)*4.0);
    float hem=min(back-q.y,q.y-front)*max(.15,chord);
    gills=mix(gills,vec3(2.5,1.16,.32)*(.91+.24*ridges),edge(w*(hem-lip)));
    c=mix(c,gills,edge(w*max(outside,-hem)));
    // Fluted stipe. The root flares into the substrate, the collar into the cap.
    float bend=(id<1.0 ? .16 : -.21);
    float x=X-bend*s*s+.079*sin(4.3*s)+.012*n;
    float a=.073+.048*s*s+.103*exp(-max(s,0.0)*13.0)+.036*smoothstep(.72,1.03,s);
    float t=clamp(x/a,-1.0,1.0);
    float v=asin(t)+.085*n+.022*grit;
    float strands=fbm(vec2(v*19.0,s*7.0),4);
    float grain=sin(57.0*v+3.0*strands);
    float filament=.81+.66*strands+.18*grain+.26*grit;
    float rim=pow(abs(t),5.0);
    vec3 stem=vec3(.56,.21,.061)*(.58-.4*t+rim)*filament;
    stem+=vec3(.9,.66,.32)*bell((t+.5+.24*n)*3.0)*filament;
    stem+=light*(rim+.5)*exp(-6.0*max(s,0.0));
    stem*=pulse*exp(-2.65*max(s,0.0))*(.14+.86*smoothstep(-.05,.17,s));
    stem+=vec3(.13,.23,.21)*rim*(.5-.5*t)*filament;
    stem*=smoothstep(-.045,.14,p.y-ground(p.x));
    float collar=-s-.031+.036*t*t+.012*strands;
    c=mix(c,max(stem,vec3(0)),edge(w*max(abs(x)-a,collar)));
}
// A bead reflects the broad sky above and focuses warm light in its foot.
void dew(inout vec3 c,vec2 p,vec2 center,float radius){
    vec2 q=(p-center)/radius;
    float d=length(q);
    if(d>1.5)return;
    float nz=sqrt(max(0.0,1.0-d*d));
    vec3 bead=c*(.19+.21*nz)+vec3(.024,.052,.063);
    bead+=vec3(.43,.64,.59)*pow(1.0-nz,2.0);
    bead+=vec3(2.9,1.32,.23)*bell((q.y+.61+.46*q.x*q.x)*5.0)*bell((q.x-.15)*1.9);
    bead+=vec3(7.0,8.0,7.0)*bell(length((q-vec2(-.36,.52))*vec2(4.1,6.4)));
    bead+=vec3(2.8,1.7,.51)*bell(length(q-vec2(.63,.34))*9.0);
    c=mix(c,bead,edge((d-1.0)*radius));
}
void moss(inout vec3 c,vec2 p){
    if(p.y>-.105)return;
    float y=p.y-ground(p.x);
    float contact=bell((p.x+.095)*13.0)+bell((p.x-.358)*19.0);
    float spill=(.94+.105*sin(phase))*bell((p.x+.2)*4.5)
                   +1.4*(.94+.105*sin(phase+2.0))*bell((p.x-.39)*5.0);
    vec3 rock=vec3(.029,.035,.016)*(.65+fbm(p*76.0,4))*exp(min(0.0,y*12.0));
    c=mix(c,rock,edge(y));
    // Staggered tufts with tapered lanceolate leaves.
    for(int j=0;j<7;j++){
        float row=float(j);
        float pitch=.016+.001*row;
        float bin=floor(p.x/pitch);
        for(int k=-1;k<=1;k++){
            float key=bin+float(k);
            vec3 seed=hash33(vec3(key,row,4));
            float x0=(key+.21+.58*seed.x)*pitch;
            float root=ground(x0)-.019*row-.014*seed.z;
            float tall=.024+.074*sq(seed.y);
            float z=(p.y-root)/tall;
            if(seed.x>.86 && row<3.0 && seed.y>.38){
                vec2 tip=vec2(x0+.047*(seed.z-.5)+.004*sin(4.0+seed.x*6.0),root+tall);
                dew(c,p,tip,.002+.004*seed.y);
            }
            if(z<0.0 || z>1.0)continue;
            float dx=p.x-x0-.047*(seed.z-.5)*z*z-.004*sin(z*4.0+seed.x*6.0);
            float side=sign(dx);
            float nodes=3.0+floor(4.0*seed.z);
            float node=z*nodes-abs(dx)*83.0+.21*side;
            float blade=fract(node);
            float span=(.001+.012*sqrt(1.0-z))*(.64+.36*seed.x);
            float u=abs(dx)/span;
            float dist=max((abs(blade-.5)-.33*sqrt(max(0.0,1.0-u*u)))*tall/nodes,abs(dx)-span);
            dist=min(dist,abs(dx)-.0012*(1.0-z));
            vec3 shade=mix(vec3(.039,.096,.014),vec3(.27,.31,.036),seed.x);
            shade*=.38+.67*spill;
            shade+=vec3(.44,.52,.18)*bell((blade-.74)*6.0)*(.55-.45*side);
            shade*=pow(z,1.35)*(.86+.42*side)*exp(-row*.36)*(1.0-.8*contact);
            c=mix(c,shade,edge(dist));
        }
    }
}
// Perspective and shutter stretch expressed in pixels. Fade into the
// rejection boundary so no surviving kernel pops as it approaches the eye.
vec3 spores(vec2 p){
    vec3 lum=vec3(0);
    float scale=iResolution.y/540.0;
    for(int i=0;i<180;i++){
        vec3 seed=hash33(vec3(float(i),1,12));
        float age=fract(phase/TAU_L+seed.y);
        float z=1.0-age*.995;
        bool small=i%4==0;
        float x=seed.x*2.0-1.0;
        vec2 start=small ? vec2(.39+.212*x,-.075-.04*x) : vec2(-.19+.35*x,.11+.05*x);
        float a=age*8.0+seed.z*TAU_L;
        vec2 drift=vec2(.23*seed.z,-.355+.215*seed.x);
        vec2 pos=start+age*drift+.031*vec2(sin(a)-sin(seed.z*TAU_L),cos(a)-cos(seed.z*TAU_L));
        vec2 center=pos/z;
        float sigma=(.43+.52*seed.z)*scale/z;
        vec2 v=(drift+.248*vec2(cos(a),-sin(a))+.995*center)*1.37*scale/z;
        vec3 C=sigma*sigma*vec3(1,0,1)+vec3(v.x*v.x,v.x*v.y,v.y*v.y);
        float limit=MAX_SIGMA*scale;
        if(!splatValidCov2D(C,limit*limit)) continue;
        vec2 d=(p-center)*iResolution.y;
        if(dot(d,d)>81.0*limit*limit)continue;
        vec3 K=C.zyx*vec3(1,-1,1)/(C.x*C.z-C.y*C.y);
        float f=smoothstep(.0,.17,age)*(1.0-smoothstep(.47,1.0,(sigma*sigma+dot(v,v))/sq(limit)));
        lum+=vec3(4.1,2.2,.56)*f*(.15+seed.z)*pow(z,1.35)*(splatEval2D(d,K)+.028*splatEval2D(.34*d,K));
    }
    return lum;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(fragCoord-.5*iResolution.xy)/iResolution.y;
    px=1.0/iResolution.y;
    phase=TAU_L*fract(iTime/3.0);
    vec3 c=woodland(p);
    vec3 sum=vec3(0);
    for(int j=0;j<4;j++){
        vec2 uv=p+(vec2(float(j%2),float(j/2))-.5)*px*.5;
        vec3 layer=c;
        fruit(layer,uv,vec2(.39,-.03),.245,-.19,1.46,2.0);
        fruit(layer,uv,vec2(-.19,.19),.402,.145,1.42,0.0);
        sum+=layer*.25;
    }
    c=sum;
    dew(c,p,vec2(-.431,.046),.014);
    dew(c,p,vec2(-.407,.049),.005);
    dew(c,p,vec2(.514,-.116),.008);
    moss(c,p);
    vec3 dust=spores(p);
    c+=dust;
    c*=1.25*exp(-.93*dot(p,p));
    if(DEBUG_MODE==5)c=dust;
    fragColor=vec4(linearToSrgb(tonemapAgX(max(vec3(0),c)))+ditherTPDF(fragCoord,0),1);
}
