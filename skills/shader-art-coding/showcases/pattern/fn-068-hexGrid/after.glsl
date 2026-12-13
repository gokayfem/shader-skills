// Canopy sentinel | the pause between two fixations
// @render time=0.55
#define DEBUG_MODE 0 // 2 normals | 3 cell IDs
#define AA 4
const float FRAME = 2.84;
const float SCAN = .31;
const vec3 KEY = vec3(-.76,.58,.31);
vec2 aim;
float pupil;
float sq(float x){return x*x;}
float bell(float x){return exp(-x*x);}
float grain(vec2 p){return valueNoise(p)-.5;}
float crest(vec2 p){
    return 1.82*exp(-.103*dot(p,p))-.028*sq(p.y-.4*p.x);
}
// Three paired supports. A smooth maximum rounds the scale corners.
float roundedCell(vec2 p){
    vec3 a=abs(vec3(p.x,.5*p.x+.8660254*p.y,.5*p.x-.8660254*p.y));
    a*=a;
    a=a*a*a;
    return .51-pow(dot(a,vec3(1)),1./6.);
}
vec4 scales(vec2 p){
    float r=length(p);
    vec2 q=p*(1.52+2.5/(.5+r)) + vec2(.23*p.y,0.);
    q+=.45*vec2(grain(p*1.3),grain(p*1.3+31.))+.095*vec2(grain(p*5.),grain(p*5.+8.));
    return hexGrid(q);
}
float opening(vec2 p){
    return length(p*vec2(.94,1.09))+.026*sin(5.*p.x+1.7*p.y)+.013*grain(p*6.);
}
float hide(vec2 p){
    vec4 h=scales(p);
    float d=roundedCell(h.xy);
    float r=opening(p);
    float fade=smoothstep(1.15,1.62,r);
    float dome=(1.-exp(-max(d,0.)*10.))*(1.-dot(h.xy,h.xy)*1.42);
    float ridges=grain(p/ max(length(p),.3)*24.+r*1.4);
    float rim=.17*bell((r-1.125)*14.)+.085*bell((r-1.31)*14.)-.065*bell((r-1.215)*23.);
    return crest(p)+fade*dome*(.096+.087*hash12(h.zw))+
        (1.-fade)*(rim+.056*ridges)-.08*bell((r-2.83)*4.);
}
float epidermis(vec2 p){
    vec4 h=scales(p);
    vec2 st=p*vec2(35.,48.)+h.xy*1.2;
    return hide(p)+.0045*grain(st)+.0018*grain(p*88.);
}
vec3 skin(vec2 p){
    float z=epidermis(p);
    vec2 e=vec2(.006,0.);
    vec3 n=normalize(vec3(epidermis(p-e)-epidermis(p+e),epidermis(p-e.yx)-epidermis(p+e.yx),2.*e.x));
    vec4 h=scales(p);
    float d=roundedCell(h.xy);
    float id=hash12(h.zw);
    float r=opening(p);
    float u=smoothstep(1.17,1.58,r);
    float ao=mix(.55+.4*bell((r-1.124)*19.),.19+.81*smoothstep(-.012,.17,d),u);
    float shadow=1.;
    for(int i=1;i<=8;i++){
        float t=.024*float(i*i);
        shadow=min(shadow,smoothstep(-.29,.25,(z+.007+KEY.z*t-hide(p+KEY.xy*t))/t));
    }
    float spot=grain(p*7.)+.54*grain(p*18.)+.34*grain(p*46.);
    // Sample the broad stripes near each scale's center, with fine mottling inside.
    vec2 mid=p-h.xy/(1.52+2.5/(.5+length(p)));
    float band=sin(2.35*mid.x-1.4*mid.y+.94*sin(1.7*mid.y)+1.6*grain(mid*1.1));
    vec3 pigment=mix(vec3(.004,.036,.064),vec3(.033,.303,.217),smoothstep(-.9,.67,band+.7*id+.42*spot));
    float gold=smoothstep(.69,1.14,band+.72*(id-.5)+.18*spot+.2*sin(length(mid)*5.));
    pigment=mix(pigment,mix(vec3(.64,.19,.015),vec3(.93,.69,.12),id),gold);
    pigment*=.48+.58*id+.46*spot;
    pigment=mix(pigment,vec3(.62,.83,.58),.68*smoothstep(.46,.68,spot+.22*id)*smoothstep(.08,.3,d));
    pigment=mix(vec3(.11,.048,.018)*(.68+spot*.56+.52*bell((r-1.13)*28.)),pigment,u);
    vec3 H=normalize(KEY+vec3(0,0,1));
    float shine=max(0.,dot(n,H));
    float lambert=max(0.,dot(n,KEY));
    vec3 fill=vec3(.16,.27,.41)*(.58+.42*n.z);
    vec3 c=pigment*ao*(fill+vec3(1.65,1.48,1.13)*shadow*lambert);
    c+=vec3(1.,.95,.75)*shadow*ao*(.085*pow(shine,12.)+.28*pow(shine,85.)+.74*pow(shine,270.));
    c+=vec3(.11,.23,.34)*pow(max(0.,dot(n,normalize(vec3(.8,.42,.57)))),48.)*ao;
    if(DEBUG_MODE==2)return n*.5+.5;
    if(DEBUG_MODE==3)return vec3(id);
    return c;
}
// Canopy gaps reflected by the tear film
vec3 skyLight(vec3 v){
    vec2 q=v.xy/(1.32+v.z);
    float leaves=grain(q*7.)+.6*grain(q*19.)+.34*grain(q*46.);
    float gap=smoothstep(-.12,.14,leaves+.16);
    gap*=smoothstep(.012,.031,abs(q.x+.64*q.y+.19+.025*sin(q.y*18.)));
    return vec3(.59,.83,1.)*gap*(1.3*smoothstep(.05,.62,v.y)+
       11.*bell(length(q-vec2(-.32,.36))*5.4)+190.*bell(length(q-vec2(-.32,.36))*24.));
}
vec3 cornea(vec2 p,float r){
    vec2 v=(p-.52*aim)*.68;
    vec3 n=vec3(v,sqrt(max(.001,1.-dot(v,v))));
    vec3 ray=refract(vec3(0,0,-1),n,.75);
    vec2 q=p-aim+ray.xy*.34;
    q.x*=1.04;
    float radius=length(q);
    vec2 unit=q/max(radius,.001);
    float f=grain(unit*25.+radius*3.)+.64*grain(unit*63.+radius*7.)+.41*grain(unit*121.);
    float rim=radius-pupil;
    // Irregular collarette and outer limbal pigment.
    float seam=rim-.123+.049*f+.075*grain(unit*12.);
    float ring=bell(seam*65.);
    float crypt=grain(unit*42.+radius*16.)+.5*grain(q*60.);
    vec3 iris=mix(vec3(.14,.034,.008),vec3(1.,.54,.075),smoothstep(-.45,.63,f+.22*ring));
    iris=mix(iris,vec3(.046,.18,.14),.76*smoothstep(.72,1.06,radius+.084*f));
    iris*=.67+.53*grain(q*33.)+.54*ring+.41*crypt;
    iris*=.52+.48*smoothstep(.0,.085,rim);
    iris*=1.-.57*bell((seam-.028)*37.)*smoothstep(-.31,.24,crypt);
    iris*=.88+.12*sin(radius*88.+grain(unit*8.)*6.)*smoothstep(.64,.93,radius);
    iris*=smoothstep(-.01,.02,rim+.004*f)*(1.-smoothstep(.87,1.18,radius+.06*f));
    iris*=.05+.95*smoothstep(.0,.48,1.08-r-.29*p.y+.13*p.x);
    vec3 reflected=skyLight(reflect(vec3(0,0,-1),n));
    return (iris+vec3(.0015,.003,.004)+reflected*(.039+.95*pow(1.-n.z,5.)))*(1.-smoothstep(.935,1.046,r));
}
vec3 study(vec2 uv,vec2 lens){
    vec2 p=uv*FRAME+vec2(1.06,-.09);
    p-=aim*.86*exp(-.076*dot(p,p));
    // Thin focus slice through the turret, softening toward the flank.
    float depth=1.82-crest(p);
    p+=lens*.058*smoothstep(.56,2.25,depth);
    p.x-=.22*depth;
    float r=opening(p);
    if(r<1.046)return cornea(p,r);
    return skin(p)*(.0+1.0*smoothstep(1.045,1.125,r));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=iTime*2.0943951;
    aim=SCAN*vec2(tanh(3.*sin(t-.18)),.48*tanh(2.*cos(t+.52)));
    pupil=.485-.054*sin(t-.64);
    vec3 sum=vec3(0.);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        float k=float(j*AA+i);
        vec2 lens=vec2(cos(k*2.4),sin(k*2.4))*sqrt((k+.5)/float(AA*AA));
        sum+=tonemapAgXPunchy(study(uv,lens)*1.9*exp(-.39*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
