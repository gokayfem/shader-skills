// Night crossing — a tabby at the tram stop
// @render time=0.32
const float cycle=6.28318530718;
const float delayPhase=.55;
const float exposure=1.2;
float bell(float x){return exp(-x*x);}
float grain(vec2 p){return valueNoise(p)-.5;}
float sat1(float x){return clamp(x,0.,1.);}
vec3 lamp(float t){
    return mix(vec3(1,.028,.005),vec3(.018,1,.47),.5+.5*cos(t));
}
// Tapered guard hairs in overlapping layers. Roots follow the orbit.
vec3 pelt(vec2 p,float lid,float t){
    // Local coordinates along a sweeping tabby coat, lifted over the brow.
    vec2 uv=vec2(p.x,p.y-.14*p.x*p.x-.23*p.x+.085*sin(4.*p.x+1.5*p.y));
    uv.y+=.031*grain(p*5.)+.007*grain(p*15.);
    float band=grain(p*vec2(4.,6.)+grain(p*9.));
    float tiger=sin(uv.y*10.+4.*band+2.*p.x);
    float marking=smoothstep(-.48,.66,tiger+band);
    float fibers=grain(uv*vec2(7,92))+.75*grain(uv*vec2(12,173))+.42*grain(uv*vec2(16,254));
    vec3 gold=mix(vec3(.012,.009,.008),vec3(.49,.205,.064),marking);
    gold=mix(gold,vec3(.68,.48,.29),smoothstep(.67,1.1,-p.y+band*.39));
    vec3 c=gold*.54*exp(2.65*fibers+.77*grain(p*97.));
    float blur=smoothstep(.12,.51,-lid);
    for(int j=0;j<16;j++){
        float i=float(j);
        vec2 grid=(uv+vec2(0.,.042*sin(i*2.4+4.*p.x)+.056*grain(p*5.+i)))*vec2(4.+i*.12,62.+i*2.)+i*19.37;
        vec2 id=floor(grid);
        vec2 seed=hash22(id);
        vec2 v=fract(grid)-.5;
        float across=v.y-.42*(seed.x-.5)-v.x*(seed.y-.5)*.54-.44*v.x*v.x;
        float radius=.069*(1.-1.2*v.x);
        float aa=.12+.18*blur;
        float hair=(1.-smoothstep(radius-aa,radius+aa,abs(across)))*(1.-smoothstep(.12,.49,abs(v.x)));
        vec3 strand=mix(gold,vec3(.91,.71,.48),pow(seed.y,12.))*(.07+1.36*seed.x);
        c=mix(c,strand,hair*.59);
    }
    return c*(.014+.986*smoothstep(.06,.35,-lid))*(.18+.82*bell((p.x+.92)*1.12))*(.72+.28*lamp(t));
}
// Cornea reflects the street, overhead wires and a changing signal.
vec3 street(vec3 R,float t){
    vec2 uv=R.xy/(1.2+R.z);
    uv.y+=.12*uv.x;
    float sky=smoothstep(.015,.29,uv.y);
    float x=uv.x*10.;
    float roof=.12+.21*hash12(vec2(floor(x),3.));
    float silhouette=smoothstep(roof-.014,roof+.014,uv.y);
    float neighbor=.12+.21*hash12(vec2(floor(x+.5*sign(fract(x)-.5)),3.));
    silhouette=mix(silhouette,smoothstep(neighbor-.014,neighbor+.014,uv.y),.5*smoothstep(.43,.5,abs(fract(x)-.5)));
    vec3 c=vec3(.136,.225,.36)*sky*(.07+.93*silhouette)*bell((uv.y-.36)*4.);
    c*=.18+.82*smoothstep(.003,.011,abs(uv.y-.34-.24*uv.x*uv.x));
    c*=.08+.92*smoothstep(.009,.017,abs(uv.x+.42));
    for(int i=0;i<18;i++){
        vec2 seed=hash22(vec2(i,15.));
        float d=length(uv-vec2(seed.x*1.38-.69,seed.y*.15+.008));
        float sz=.007+.013*seed.y;
        c+=mix(vec3(1,.38,.08),vec3(.38,.71,1),seed.x)*(.48*bell(d/sz)+.035*bell(d/(sz*3.)));
    }
    vec2 s=uv-vec2(-.235+.041*sin(t),.239);
    float d=length(s);
    c+=lamp(t)*(7.*(1.-smoothstep(.038,.048,d))+.73*bell(d*14.)+.22*bell(d*5.));
    c+=vec3(1.6,1.22,.83)*bell(length((s-vec2(.086,.022))*vec2(62,95)));
    c+=vec3(.78,.9,1.)*bell((uv.y-.31+.4*uv.x)*111.)*bell((uv.x-.34)*12.);
    return c;
}
vec3 portrait(vec2 p,float t){
    p.y-=.14*p.x;
    float upper=.76-.316*p.x*p.x+.07*p.x+.013*sin(p.x*5.);
    float lower=-.72+.36*p.x*p.x+.056*p.x;
    float lid=min(upper-p.y,p.y-lower);
    float skin=grain(p*38.)+.5*grain(p*109.);
    float rim=lid+.008*skin;
    vec3 col=vec3(0);
    if(lid<.03){
        float fold=bell((rim+.057)*41.);
        vec3 lip=vec3(.019,.011,.009)*exp(skin*1.75)*(.25+.75*fold);
        lip+=vec3(.14,.16,.2)*bell((rim+.038)*192.)*exp(skin*2.)*sat1(-p.y);
        col=mix(lip,pelt(p,lid,t),smoothstep(.076,.16,-rim+.07*grain(p*18.)));
    }
    if(lid<-.016)return col;
    vec2 q=p-vec2(.04+.066*sin(t-.45),.021*cos(t));
    float y=luminance(lamp(t-delayPhase));
    float w=mix(.435,.073,smoothstep(.21,.76,y));
    float r=length(q);
    vec2 dir=q/max(r,.0001);
    float radius=1./max(.1,length(dir/vec2(w,.61)));
    float stretch=(r-radius)/(1.01-radius);
    vec2 ellipse=q/vec2(w,.61);
    float edge=(length(ellipse)-1.)*length(ellipse)/max(.001,length(ellipse/vec2(w,.61)));
    // Relieve the radial convergence near the slit.
    vec2 v=normalize(vec2(q.x,q.y*(.55+.45*smoothstep(.16,.68,r)))+vec2(r<.0001 ? 1. : 0.,0.));
    float f=grain(v*13.+r*4.);
    float g=grain(v*29.+r*7.+f);
    vec2 twist=v+vec2(-v.y,v.x)*(.054*g+.021*f+.016*sin(21.*r+4.*f));
    float fiber=grain(twist*82.+r*8.);
    float fine=grain(twist*178.+r*18.);
    float tissue=grain(q*48.+f)+.58*grain(q*117.);
    float ring=stretch+.14*f+.075*g+.045*tissue;
    float pits=grain(vec2(twist.x*33.+r*8.,twist.y*33.-r*12.));
    vec3 iris=mix(vec3(.063,.19,.158),vec3(.99,.47,.063),1.-smoothstep(.27,.8,ring));
    iris*=exp(1.32*f+.93*g+1.07*fiber+.71*fine+.6*tissue);
    iris*=1.-.85*bell((ring-.31)*7.)*smoothstep(-.21,.18,pits);
    iris+=vec3(.68,.42,.12)*bell((ring-.41)*37.)*(.55+fiber);
    iris*=.93+.26*grain(q*205.)+.32*grain(q*79.+fiber);
    iris*=.16+.84*smoothstep(.0,.089,edge);
    iris*=.035+.965*smoothstep(0.,.46,upper-p.y);
    iris*=.25+.75*smoothstep(.0,.22,p.y-lower);
    iris*=.1+1.02*bell((p.y+.32-.22*p.x)*2.1);
    iris*=1.-.975*smoothstep(.77,1.02,r+.047*g+.025*tissue);
    iris*=vec3(.68,.75,.83)+.55*lamp(t);
    vec3 eye=mix(vec3(.001,.002,.003),iris,smoothstep(-.004,.005,edge+.003*tissue));
    vec2 xy=q*vec2(.78,.94);
    vec3 N=vec3(xy,sqrt(max(.001,1.-dot(xy,xy))));
    vec3 R=reflect(vec3(0,0,-1),normalize(N));
    eye+=street(R,t)*smoothstep(.0,.21,lid)*(1.-smoothstep(.73,1.,length(xy)));
    eye*=.12+.88*smoothstep(0.,.095,lid);
    eye+=vec3(.69,.84,1.)*bell((rim-.014)*195.)*sat1(-p.y)*pow(.52+grain(p*19.),2.);
    eye+=vec3(1.6,1.83,2.)*bell((rim-.019)*154.)*bell((p.x+.42)*13.)*sat1(-p.y*2.);
    return mix(col,eye,smoothstep(-.008,.004,rim));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 jitter=vec2(i,(i*2+i/2)%4)-1.5;
        c+=portrait(p+jitter*(.5/iResolution.y),cycle*fract(iTime/3.))*(.25*exposure);
    }
    fragColor=vec4(linearToSrgb(c/(1.+c)),1);
}
