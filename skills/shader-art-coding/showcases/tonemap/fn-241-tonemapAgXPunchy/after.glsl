// Canopy jewel — dorsal macro
// @render time=1.2
#define EXPOSURE 1.15
#define AA 3
const float tauJ=6.2831853;
float bellJ(float x){ return exp(-x*x); }
float coverJ(float d){return 1.0-smoothstep(-0.002,0.002,d);}
mat2 spinJ(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
// Out-of-focus layers of leaves and holes in the canopy.
vec3 grove(vec2 p,float t){
    vec2 q=spinJ(.65)*p+.024*vec2(cos(t),sin(t));
    float l=fbm(q*vec2(1.8,.72)+3.7,4);
    float sun=bellJ((p.x+1.17)*.92)*bellJ(p.y-.82);
    vec3 c=mix(vec3(.002,.027,.042),vec3(.21,.53,.074),smoothstep(.36,.86,l));
    c*=.48+sun*2.5;
    for(int i=0;i<5;i++){
        float z=float(i);
        vec2 g=q*(1.22+.54*z)+13.4*z+.02*z*sin(t+.71*z);
        for(int j=0;j<4;j++){
        vec2 id=floor(g-.5)+vec2(j%2,j/2);
        vec2 h=hash22(id);
        float d=length(g-id-.21-.58*h)-.073-.163*h.x;
        float blur=.145-.017*z;
        float glint=(1.-smoothstep(-blur,blur,d))+.15*bellJ(d/blur)*(1.-smoothstep(blur,1.11*blur,d));
        c+=mix(vec3(.055,.31,.23),vec3(4.,2.2,.48),sun)*pow(h.y,3.)*glint;
        }
    }
    return c+vec3(.56,.28,.069)*sun*sun;
}
// Sloping bark. Lower limbs of the insect meet the crest.
float twigY(float x){return .19*x-.056+.031*sin(6.*x)+.007*sin(14.*x);}
vec3 perch(vec3 bg,vec2 p,float flap){
    float y=p.y-twigY(p.x);
    float w=.087-.012*p.x+.018*sin(5.*p.x);
    float blur=.003+.068*smoothstep(.52,1.9,abs(p.x));
    if(abs(y)>w+.17)return bg;
    vec2 uv=vec2(p.x,y)*vec2(5.,37.);
    float knots=fbm(uv*.73,3);
    float f=fbm(uv*3.+2.*knots,3);
    float moss=smoothstep(.46,.76,fbm(p*13.,4)+.2*y/w);
    float focus=bellJ(blur*44.);
    moss=mix(.22,moss,focus);
    f=mix(.53,f,focus);
    knots=mix(.5,knots,focus);
    float h=y/(w+.052*moss+.032*(f-.5));
    float sun=max(0.,.59*sqrt(max(0.,1.-h*h))+.83*min(1.,h));
    vec3 c=mix(vec3(.28,.104,.037)*(.25+1.6*f*f),vec3(.33,.47,.032)*(.25+2.*knots*f),moss);
    float shadow=smoothstep(.82,1.68,abs(p.x)/cos(flap));
    c*=.5+.45*valueNoise(vec2(p.x*6.,y*13.));
    c=mix(c,vec3(.063,.036,.019),.35*(1.-focus));
    c*= (.15+sun*(.27+.93*shadow))*(1.-.9*bellJ(p.x*6.));
    return mix(bg,c,1.-smoothstep(-blur,blur,(abs(h)-1.)*w));
}
// Veins split out of a central closed cell. Pigment and scales stay in wing space.
vec3 wingJ(vec3 bg,vec2 p,float flap,float side,bool fore){
    p.x/=cos(flap);
    p.y-=.042*p.x*sin(flap);
    float a=atan(p.y,max(.000001,p.x));
    float r=length(p);
    float u=fore?(a+.32)/1.065:(a+1.57)/1.79;
    if(u<=0. || u>=1.)return bg;
    float v=u*(fore?10.:12.)+.24*sin(7.*u+2.*r)+.18*sin(16.*u-3.*r);
    float k=abs(fract(v)-.5);
    float extent=fore? (1.03+.68*smoothstep(.0,.87,u))*pow(4.*u*(1.-u),.245):
        ( .89+.27*u)*pow(4.*u*(1.-u),.27);
    extent+=(fore?.009:.023)*cos(tauJ*(v-.5))+.011*sin(26.*u);
    float edge=extent-r;
    if(edge<-.008)return bg;
    float s=r/max(.001,extent);
    vec2 uv=vec2(r,a*r);
    float clump=fbm(uv*vec2(18.,45.),3);
    float dust=valueNoise(p*170.);
    edge+=.009*(dust-.5);
    float scaleRow=r*109.+.4*clump;
    vec2 scaleUV=vec2(scaleRow,a*98.+.5*mod(floor(scaleRow),2.));
    float tile=hash12(floor(scaleUV));
    float scales=.62+.43*tile+.34*clump+.11*cos(scaleRow*tauJ);
    float grain=.053*(clump-.5)+.034*(tile-.5);
    float cell=length(vec2((u-.55)*4.,(r-(fore?.34:.24))*(fore?3.3:4.8)))-1.;
    float vein=min(abs(cell)*.18,max(-cell*.18,(.5-k)*r*.118));
    float branchStart=.69+.12*sin(11.*u);
    float fork=abs(1.-fract(v)-.5*smoothstep(branchStart,branchStart+.17,s))*r*.12;
    vein=min(vein,max(fork,branchStart-s));
    vec3 ink=vec3(.018,.016,.023)*(.55+1.4*clump);
    float tilt=flap-.39+side*.19+.068*sin(15.*u+2.*r)+.22*(s-.5);
    float sheen=bellJ(tilt*4.6);
    vec3 dye=mix(vec3(.033,.018,.46),vec3(.002,.67,1.23),smoothstep(.08,.55,s+.18*sheen+grain));
    dye*=.29+2.5*sheen;
    float band=s+.102*k*k+grain+.043*sin(7.*u);
    if(fore){
        float amber=smoothstep(.44,.485,band+.2*u);
        dye=mix(dye,mix(vec3(1.23,.058,.002),vec3(2.,.76,.024),smoothstep(.41,.8,band+grain))*(.88-side*.38+sheen),amber);
    }
    vec3 c=mix(dye,ink,smoothstep(.636,.697,band));
    float mark=length(vec2((s-.806-.022*sin(9.*u))*1.33,k*.19))-.043-.013*sin(21.*u);
    c=mix(c,vec3(1.42,1.15,.68),coverJ(mark+grain*.4));
    float fringe=length(vec2((edge-.042)*.72,k*.136))-.014;
    c=mix(c,fore?vec3(.9,.55,.2):vec3(.1,.57,.8),coverJ(fringe+grain*.32)*smoothstep(.86,.92,s));
    c=mix(c,ink,coverJ(vein-.0025-.004*(1.-s)));
    c+=vec3(.089,.13,.17)*bellJ((vein-.006)*410.)*sheen;
    if(!fore){
        vec2 spot=spinJ(.26)*(p-vec2(.49,-.49));
        float d=length(spot*vec2(1.,1.13))+grain*.18;
        c=mix(c,ink,coverJ(d-.154));
        c=mix(c,vec3(1.12,.38,.013),coverJ(d-.129));
        c=mix(c,ink*.43,coverJ(d-.102));
        c+=vec3(.006,.29,.86)*bellJ((d-.073)*88.)*smoothstep(-.01,.065,-spot.y);
        c+=vec3(1.,.94,.7)*coverJ(length(spot-vec2(-.023,.038))-.026);
        c*=.32+.68*smoothstep(.01,.15,-p.y-.29*p.x);
    }
    c=mix(c,vec3(.46,.32,.18)*(.33+dust),coverJ(edge-.007));
    c*=scales*(.16+.84*smoothstep(.04,.42,r));
    c+=vec3(.13,.09,.037)*bellJ(edge*82.)*(1.-side*.84);
    // Warm light grazing the fine fringe, strongest on the sunward costa.
    float grazing=fore ? smoothstep(.41,.96,u) : .18;
    c+=vec3(1.6,.68,.14)*(.15+.85*dust)*grazing*(.55-.46*side)*exp(-max(edge,0.)*41.);
    c+=vec3(.08,.04,.017)*grazing*(.66-.58*side)*s;
    return mix(bg,c,coverJ(-edge));
}
float lineJ(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
vec3 insect(vec3 c,vec2 p,float t,float side){
    float y=p.y;
    float bend=.06*sin(t+.7+side*.45);
    float feel=p.x-.026-(.42+bend)*(y-.244)-.56*(y-.244)*(y-.244);
    float tip=.67+.014*sin(t);
    float shaft=max(abs(feel)-.004,abs(y-(tip+.23)*.5)-(tip-.23)*.5);
    shaft=min(shaft,length(vec2(feel,(y-tip)*.39))-.012);
    c=mix(c,vec3(.01,.006,.008)+vec3(.61,.38,.12)*bellJ((feel+.004)*410.),coverJ(shaft));
    float th=bellJ((y-.063)*10.);
    float w=.037+.045*th+.021*bellJ((y-.215)*24.)+.003*sin(121.*y);
    w*=.58+.42*smoothstep(-.45,-.25,y);
    float fuzz=valueNoise(vec2(p.x*80.,(y-.65*p.x)*210.));
    float d=length(vec2(p.x,max(abs(y+.094)-.33,0.)))-w-.023*th*(fuzz-.28);
    float nx=p.x/w;
    float nz=sqrt(max(0.,1.-nx*nx));
    float diffuse=max(0.,.58*nz-.8*nx*side);
    vec3 body=mix(vec3(.022,.017,.019),vec3(.17,.083,.028),th)*(.18+1.8*diffuse)*(.22+2.1*fuzz);
    body+=vec3(.095,.18,.26)*bellJ((nx-.56)*5.)*(.12+fuzz);
    body+=vec3(1.4,.76,.21)*pow(fuzz,3.)*smoothstep(.65,1.,nx)*(.2+th);
    body*=.57+.43*smoothstep(-1.,.0,sin(y*121.)+th);
    c=mix(c,body,coverJ(d));
    vec2 eye=(p-vec2(.043,.218))*vec2(1.,.73);
    vec3 shell=vec3(.015,.009,.008)+vec3(.08,.156,.19)*bellJ((length(eye)-.019)*190.);
    shell+=vec3(3.,2.6,1.9)*bellJ(length(eye-vec2(-side*.009,.011))*205.);
    return mix(c,shell,coverJ(length(eye)-.025));
}
vec3 macroJ(vec2 p,float t){
    vec3 c=grove(p,t);
    p=spinJ(.052)*p*1.112+vec2(.025,.039);
    float side=p.x<0.?-1.:1.;
    float flap=.427+.32*cos(t)+.067*sin(2.*t)+side*.04;
    c=perch(c,p,flap);
    p.x=abs(p.x);
    for(int i=0;i<3;i++){
        float j=float(i);
        vec2 knee=vec2(.113+.034*j,.19-.14*j);
        float foot=.21-.037*j;
        float d=min(lineJ(p,vec2(.03,.13-.057*j),knee),lineJ(p,knee,vec2(foot,twigY(side*foot))));
        c=mix(c,vec3(.018,.012,.008),coverJ(d-.007));
    }
    c=wingJ(c,p+vec2(0.,.012),flap+.061*sin(t),side,false);
    c=wingJ(c,p-vec2(0.,.036),flap,side,true);
    c*=1.-.68*bellJ(p.x*11.)*bellJ(p.y*3.);
    c=insect(c,p,t,side);
    float flare=bellJ((p.x-1.34)*1.6)*bellJ((p.y-.99)*2.)*(.5-.5*side)*smoothstep(0.,.5,p.x);
    return c+vec3(.21,.085,.018)*flare;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0.);
    float t=tauJ*fract(iTime/3.);
    for(int x=0;x<AA;x++)for(int y=0;y<AA;y++){
        vec2 offset=(vec2(x,y)+.5)/float(AA)-.5;
        vec2 p=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        col+=tonemapAgXPunchy(EXPOSURE*macroJ(p,t));
    }
    fragColor=vec4(linearToSrgb(col/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
