// The forest upside down | a three-second breath of wind
// @render time=0.5
const float cycle=6.283185307;
const float wind=.069;
const vec2 sun=vec2(-.52,.24);
float sqD(float x){return x*x;}
float bell(float x){return exp(-x*x);}
float rampD(float d,float w){return smoothstep(-w,w,d);}

// Distant tree line. Each pine owns its branch tiers.
float wood(vec2 v,float scale,float offset){
    float u=v.x*scale;
    float k=floor(u);
    float id=k+offset;
    float a=hash11(id);
    float axis=fract(u)-.5+.14*(a-.5);
    float x=abs(axis);
    float y=(v.y+.065*sin(v.x*7.+offset)+.046*sin(v.x*15.))*scale;
    float h=1.3+2.8*hash11(id+100.);
    float f=y/h;
    float side=step(0.,axis);
    float layer=f*(8.+4.*a)+a+1.65*x+.45*side+.115*sin(49.*x+28.*f);
    float twig=hash11(floor(3.*layer)+id*53.+side*37.);
    float tuft=fract(layer);
    float branch=(1.-rampD(tuft-.48,.3))*rampD(tuft-.06,.18);
    float width=(.48-.43*f)*(.36+.31*hash11(floor(layer)+13.*id+side*11.)+.31*twig+.41*branch);
    return max(1.-rampD(y,.09),(1.-rampD(x-width,.070))*(1.-rampD(y-h,.065)));
}
vec3 panorama(vec2 v){
    float s=length(v-sun);
    vec3 glow=vec3(1.,.38,.061);
    vec3 c=mix(vec3(3.4,1.17,.26),vec3(.011,.097,.15),smoothstep(.05,.8,v.y));
    c+=glow*(5.*bell(s/.29)+55.*bell(s/.036));
    c=mix(c,vec3(.154,.060,.032)+glow*bell(s/.4),wood(v-vec2(0.,.01),22.,400.));
    c=mix(c,vec3(.014,.031,.038)+.3*glow*bell(s/.6),wood(v+vec2(0.,.20),11.,800.));
    c=mix(c,vec3(.002,.009,.014),wood(v+vec2(0.,.46),7.,1200.));
    return c;
}
vec3 morning(vec2 p,float t){
    vec2 v=p+vec2(.018*sin(t),.012*cos(t));
    float d=length((v-vec2(-.89,.57))*vec2(.88,1.));
    vec3 gold=vec3(1.,.32,.05);
    vec3 c=mix(vec3(.001,.006,.012),vec3(.016,.086,.092),smoothstep(-.77,.9,v.y+.38*sin(4.*v.x)));
    c+=gold*(3.8*bell(d/.32)+.28*bell(d/.77)+14.*(1.-rampD(d-.112,.046)));
    for(int i=0;i<82;i++){
        float id=float(i)+42.;
        vec2 b=vec2(3.9*hash11(id)-1.95,2.4*hash11(id+300.)-1.2);
        float r=.028+.162*sqD(hash11(id+600.));
        float l=length(v-b)/r;
        float a=hash11(id+900.);
        c+=mix(vec3(.17,.52,.61),gold,a)*sqD(a)*(.055+6.*bell(length(b-vec2(-.91,.57))/.71))*
           (1.-rampD(l-1.,.17+r))*(.78+.38*bell((l-.88)/.15));
    }
    return c;
}
// Out-of-focus spans on the far side of the web.
vec3 spanD(vec2 p,float y,float slope,float bend,float blur,float id,float t){
    float x=p.x;
    float gap=p.y-y-slope*x-bend*x*x-.045*sin(t+x+.05*id);
    float light=.08+1.7*bell((x+.94)/.69);
    vec3 tint=mix(vec3(.31,.75,.89),vec3(1.,.49,.126),1.-smoothstep(-1.,.55,x));
    float glint=.045*bell(gap/blur);
    for(int j=-2;j<=2;j++){
        float k=floor(x*7.)+float(j);
        float dx=x-(k+.15+.7*hash11(k+id))/7.;
        float a=hash11(id+k+90.);
        float radius=blur+.036*a;
        float r=length(vec2(dx,gap+dx*(slope+2.*bend*x)))/radius;
        glint+=sqD(a)*(.7+.22*bell((r-.76)/.19))*(1.-rampD(r-1.,.39));
    }
    return tint*light*glint*(.022/blur);
}
float silk(float x,float t){
    return .147*sqD(x+.63)-.018+wind*sin(t+x*.86)+.014*cos(2.*t-x*2.);
}
vec3 lens(vec2 q,vec2 center,float t,float seed,float h){
    float r=min(.99999,length(q));
    float z=sqrt(1.-r*r);
    vec2 dir=q/max(.0001,length(q));
    // Snell deflection for two interfaces in water, in angular coordinates.
    vec2 v=-dir*(2.*(asin(r)-asin(.75*r)))+center*.21+vec2(.026*sin(t+cycle*seed),.017*cos(2.*t+seed));
    vec3 c=panorama(v);
    // Silk seen through the water, magnified and bent near the rim.
    float strand=h+.11*(sqD(q.x)-.85);
    c*=1.-.38*bell(strand/.013);
    c+=vec3(.29,.19,.082)*bell((strand-.015)/.009)*sqD(q.x);
    float f=.0204+.9796*pow(1.-z,5.);
    c*=sqD(1.-f);
    vec2 refl=2.*q*z;
    float sky=smoothstep(.0,.38,refl.y+.12);
    c+=f*sky*vec3(.65,1.52,1.98);
    c+=vec3(1.,.54,.19)*(38.*bell(length(q-vec2(-.47,.68))/.031)
       +1.9*bell(length(q-vec2(-.47,.68))/.117)
       +2.6*bell((r-.945)/.033)*bell((dir.x+.42)/.43)*sky);
    c+=vec3(.28,.57,.65)*bell((r-.96)/.024)*max(0.,dir.x);
    c+=vec3(1.,.56,.18)*(.49*bell((r-.83)/.015)+2.6*bell((r-.984)/.01))*sky*bell((dir.x+.62)/.24);
    c+=vec3(.1,.43,.61)*bell((r-.885)/.036)*sky*max(0.,dir.x);
    return c;
}
vec3 bead(vec3 c,vec2 p,float x,float radius,float id,float t,float px){
    float seed=hash11(id);
    float y=silk(x,t);
    vec2 center=vec2(x,y-radius*.42);
    vec2 q=(p-center)/radius;
    if(length(q)>1.4+px/radius)return c;
    q.x-=.052*sin(t+seed*cycle)*q.y;
    q.x*=1.+.072*q.y;
    q.y*=.964;
    float h=(p.y-silk(p.x,t))/radius;
    float neck=.12*exp(-abs(h)*15.);
    q.x/=1.+neck;
    // A soft optical halo from the brightest sun glint.
    vec2 g=q-vec2(-.47,.68);
    float flare=.36*bell(length(g)/.24)
        +.16*bell((g.y+.27*g.x)/.014)*bell(g.x/.37)
        +.12*bell((g.x-.27*g.y)/.013)*bell(g.y/.32);
    vec3 halo=vec3(1.,.47,.11)*flare*smoothstep(.04,.27,radius);
    float d=(length(q)-1.)*radius;
    if(d>px)return c+halo;
    vec3 glass=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 delta=vec2(i%2,i/2)-.5;
        glass+=.25*lens(q+delta*.51*px/radius,center,t,seed,h+delta.y*.51*px/radius);
    }
    glass+=vec3(1.,.56,.24)*neck*9.*smoothstep(.6,1.,abs(q.x));
    return halo+mix(c,glass,1.-rampD(d,.66*px));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=cycle*fract(iTime/3.);
    float px=2./iResolution.y;
    vec3 c=morning(p,t);
    c+=spanD(p,.49,.14,.23,.029,200.,t);
    c+=spanD(p,-.46,.39,.085,.056,400.,t);
    c+=spanD(p,-.8,-.48,.26,.086,600.,t);
    c+=spanD(p,.53,-.62,.019,.015,800.,t);
    float gap=p.y-silk(p.x,t);
    c+=vec3(1.,.74,.4)*bell(gap/(.75*px))*(.66+.41*cos(13.*p.x+t))*(.74+.26*cos(192.*p.x+sin(p.x*79.)));
    // Leave a dry interval around each large drop, even at maximum swing.
    float k=floor(p.x*13.);
    float micro=(k+.31+.38*hash11(k+2000.))/13.;
    float clearance=2.;
    for(int i=-2;i<=1;i++){
        float id=float(i);
        float x=id*.74+.25+.13*(hash11(id+47.)-.5);
        float radius=.047+.37*pow(hash11(id),2.);
        if(i!= -1)radius*=.54;
        clearance=min(clearance,abs(micro-x)-1.19*radius);
        c=bead(c,p,x,radius,id,t,px);
    }
    float a=hash11(k+3000.);
    if(abs(micro)<1.72 && clearance>.026){
        float r=.003+.014*a*a;
        c=bead(c,p,micro,r,k+4000.,t,px);
        c+=vec3(1.,.59,.21)*a*bell(length(p-vec2(micro-.4*r,silk(micro,t)+.28*r))/.004);
    }
    c*=1.18*exp(-.25*dot(p,p));
    fragColor=vec4(linearToSrgb(c/(1.+c)),1.);
}
