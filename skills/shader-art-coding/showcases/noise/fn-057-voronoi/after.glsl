// Sunbreak | a tree viper under moving leaves
// @render time=1.2
#define DEBUG_MODE 0 // 2 skin normals | 3 scale IDs | 5 contact
const float JITTER=.69;
const float DENSITY=5.15;
float bell(float x){return exp(-x*x);}
float lightPatch(vec2 p,float t){
    vec2 q=p+vec2(.36*cos(t),.18*sin(t));
    return smoothstep(-.21,.32,.29-.66*abs(q.x+.54*q.y)+.5*fbm(q*1.65+3.,4));
}
// The folded orbit and the head have different growth rates.
float orbit(vec2 p){
    return length(vec2(.88*p.x,p.y-.105*p.x+.19*p.x*p.x))+.014*fbm(p*6.,3);
}
float sculpt(vec2 p,out vec4 v,out float r){
    r=orbit(p);
    vec2 q=p*vec2(.91,1.06);
    q.y+=.14*p.x+.075*sin(3.*p.x+p.y);
    q*=DENSITY*(1.-.125*smoothstep(.77,1.8,r));
    q+=.30*vec2(fbm(p*3.,4),fbm(p*3.+13.,4));
    // Small elongated circumocular plates. Radial stretch follows the socket.
    if(r<.802) q=normalize(p+vec2(.00001,0))*(4.8+12.*(r-.65))+.12*fbm(p*12.,3);
    v=voronoi(q,JITTER);
    float e=v.y-v.x;
    float cap=(1.-.91*v.x*v.x)*(.56+.44*smoothstep(.0,.36,e));
    float lid=smoothstep(.61,.655,r)*smoothstep(.0,.052,abs(r-.802));
    float fold=.092*bell((r-.708)/.089)+.135*bell((r-.94)/.19);
    return fold+.017*bell((r-.622)/.014)+lid*cap*(r<.802?.026:.057)
        -.18*p.y*p.y-.065*p.x*p.x+.047*fbm(p*2.,3)
        +.0019*fbm(p*52.,3)+.0011*fbm(p*147.,2);
}
vec3 scales(vec2 p,float sun,out float r){
    vec4 v,tmp;
    float b;
    float h=sculpt(p,v,r);
    vec2 dx=vec2(.0026,0);
    vec2 g=vec2(sculpt(p+dx,tmp,b)-sculpt(p-dx,tmp,b),
                sculpt(p+dx.yx,tmp,b)-sculpt(p-dx.yx,tmp,b));
    vec3 n=normalize(vec3(-g,.0052));
    vec3 l=normalize(vec3(-.54,.76,.49));
    float oc=1.;
    for(int i=1;i<=6;i++){
        float s=.009*float(i*i);
        float dh=sculpt(p+l.xy*s,tmp,b)-h;
        oc=min(oc,smoothstep(-.36,.35,l.z-dh/s+.004/s));
    }
    float id=hash12(v.zw);
    float pore=fbm(p*112.,3);
    float fleck=fbm(p*23.+7.,4)+.44*pore;
    float pat=fbm(p*1.76,4)+.37*id+.18*fleck;
    vec3 pigment=mix(vec3(.005,.032,.043),vec3(.029,.33,.252),smoothstep(-.23,.35,pat));
    pigment=mix(pigment,vec3(.68,.68,.16),smoothstep(.39,.77,pat));
    pigment*=.68+.42*fleck+.22*id;
    float edge=smoothstep(.0,.18,v.y-v.x)*smoothstep(.0,.036,abs(r-.802));
    float wet=bell((r-.622)/.019);
    pigment=mix(vec3(.034,.052,.026),pigment,smoothstep(.0,.026,abs(r-.802)));
    pigment*=1.-.52*bell((r-.802)/.017);
    float ao=(.18+.82*edge)*(.24+.76*smoothstep(.614,.69,r));
    vec3 key=vec3(1.,.84,.55)*sun*oc;
    vec3 sky=vec3(.265,.47,.61)*(.65+.45*n.y);
    float shine=max(0.,dot(n,normalize(l+vec3(0,0,1))));
    vec3 c=pigment*ao*(sky+2.6*key*max(.0,dot(n,l)));
    c+=(.045*sky*pow(max(0.,n.y),4.)+key*(.19+.8*wet)*pow(shine,34.))*(ao+wet);
#if DEBUG_MODE == 2
    c=n*.5+.5;
#elif DEBUG_MODE == 3
    c=vec3(id);
#elif DEBUG_MODE == 5
    c=vec3(oc*ao);
#endif
    return c;
}
vec3 eye(vec2 p,float t,float sun,float r){
    vec2 q=p-.042*vec2(sin(t-.6),.43*cos(t));
    q.x+=.09*q.y;
    float rad=length(q);
    float width=.144+.067*cos(t-.64);
    float opening=width*(1.-pow(abs(q.y)*1.94,2.));
    float d=abs(q.x)-opening;
    float grit=fbm(q*112.,3);
    float curl=fbm(q*9.,4);
    vec2 u=normalize(vec2(q.x-sign(q.x)*max(opening-.09,0.),q.y*.77)+vec2(.0001));
    vec2 f=u*(1.+.053*curl)+vec2(.034,.026)*curl;
    float threads=fbm(f*31.+d*2.,4)+.45*fbm(f*78.,2);
    float ring=d+.037*curl+.023*threads;
    float iris=.62*fbm(q*12.,4)+.84*threads+.21*grit;
    vec3 c=mix(vec3(.094,.026,.009),vec3(1.,.53,.10),smoothstep(-.38,.45,iris));
    c+=vec3(.73,.52,.16)*bell((ring-.072)/.027);
    c*=1.-.48*bell((ring-.134)/.02);
    c+=vec3(.36,.19,.052)*bell((rad-.46+.036*curl)/.018);
    c*=.48+.58*smoothstep(.01,.05,ring)+.35*threads;
    c*=1.-.86*smoothstep(.4,.59,rad+.035*curl);
    c*=vec3(1.,.79,.51)*(.26+1.6*sun)*(.85-.68*p.y);
    c=mix(vec3(.0008,.0011,.0014),c,smoothstep(-.003,.005,d+.004*grit));
    // Convex cornea reflects a break between branches.
    vec2 a=p*1.37;
    vec3 nv=normalize(vec3(a,sqrt(max(.02,1.-dot(a,a)))));
    vec3 refl=reflect(vec3(0,0,-1),nv);
    vec2 s=refl.xy+.05*vec2(cos(t),sin(t));
    float leaves=fbm(6.*s,5)+.12*fbm(43.*s,3);
    float sky=smoothstep(.26,.67,s.y+.29*leaves-.15*s.x);
    float branch=smoothstep(.025,.062,abs(s.x+.54*s.y+.12+.09*leaves));
    float gap=smoothstep(-.06,.14,leaves+.12)*branch;
    float glint=2.*bell(length(s-vec2(-.48,.56))*49.)+bell(length((s-vec2(-.56,.54))*vec2(6.,11.)));
    c+=vec3(.59,.81,1.)*(.008+sky*(.021+.129*gap)+glint*(1.2+6.*gap)*sun)
        *smoothstep(-.47,.13,refl.z);
    c+=vec3(.58,.78,.84)*bell((r-.601)/.004)*(.4-.54*p.y)*(.58+.54*curl);
    return c*(.1+.9*smoothstep(.0,.073+.093*p.y,.614-r));
}
vec3 study(vec2 p,float t){
    float sun=.062+1.08*lightPatch(p,t);
    float r;
    vec3 c=scales(p,sun,r);
    if(r<.617)c=mix(eye(p,t,sun,r),c,smoothstep(.606,.616,r));
    return c*(1.38*exp(-.48*dot(p,p)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y+vec2(.24,.015);
    float t=6.2831853*fract(iTime/3.);
    float blur=smoothstep(.81,1.95,length(p*vec2(1.,1.24)));
    vec3 col=vec3(0.);
    for(int i=0;i<8;i++){
        float a=float(i)*2.39996;
        vec2 off=vec2(cos(a),sin(a))*sqrt((float(i)+.5)/8.);
        col+=study(p+off*(1.18/iResolution.y+.011*blur),t)/8.;
    }
    fragColor=vec4(linearToSrgb(col/(1.+.55*col)),1.);
}
