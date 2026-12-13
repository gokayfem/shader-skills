// Vermilion Passage — telephoto from a low tender
// @render time=1.2
const float HAZE = 1.65;
const float WATER = .32;
const vec2 SUN = vec2(.206,.608);
float px, phase;
vec3 beam;

float mist(vec2 p){
    float sum=0., a=.52;
    for(int i=0;i<6;i++){
        sum+=a*valueNoise(p);
        p=mat2(1.83,1.01,-1.01,1.83)*p+5.1;
        a*=.5;
    }
    return sum;
}
float edge(float d){return 1.-smoothstep(-px*.6,px*.6,d);}
float rope(vec2 p,vec2 a,vec2 b,float w){
    vec2 v=b-a;
    return edge(length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.))-w);
}
vec3 daylight(vec2 p){
    float r=length(p-SUN);
    vec2 drift=vec2(cos(phase),sin(phase));
    float cloud=mist(p*vec2(2.8,13.)+.029*drift);
    float veil=mist(p*vec2(6.,49.)+cloud+.04*drift);
    float h=smoothstep(.26,1.04,p.y+.15*(cloud-.5));
    vec3 sky=mix(vec3(2.1,.72,.24),vec3(.042,.145,.23),h);
    float cover=smoothstep(.39,.77,.65*cloud+.35*veil);
    sky=mix(sky,vec3(.28,.175,.16)*(1.4-h),cover*.8);
    float sun=edge(r-.088+.0007*valueNoise(p*vec2(5.,430.)));
    return sky+beam*(1.65*exp(-r*4.)+7.*exp(-r*15.)+55.*sun)*exp(-2.8*cover);
}
float tower(vec2 p,float x,float h,float w){
    vec2 q=vec2((p.x-x)/w,p.y/h);
    return (pow(abs(q.x),3.)+pow(abs(q.y),3.)-1.)*min(w,h)*.35;
}
float stone(vec2 p,int i){
    if(i==0)return min(tower(p,-.48,.35,.59),tower(p,.51,.115,.48));
    if(i==1)return min(tower(p,-.51,.45,.36),min(tower(p,.48,.26,.146),tower(p,.65,.37,.16)));
    if(i==2)return min(tower(p,-.82,.36,.38),tower(p,.81,.55,.27));
    return min(tower(p,-.95,.68,.275),tower(p,.92,.22,.225));
}
// Runnels, tilted solution beds and clumps of vegetation on the ledges.
float relief(vec2 p){
    vec2 warp=p+vec2(.012,.026)*mist(p*12.);
    return mist(warp*vec2(34.,6.5))+.34*mist(warp.yx*vec2(136.,25.))+.23*mist(p*195.);
}
vec3 coast(vec2 p,vec3 c){
    for(int i=0;i<4;i++){
        float j=float(i);
        float km=48.*exp(-1.14*j);
        vec2 q=p-vec2(0.,WATER-.075/km);
        vec2 uv=q+23.5*j;
        float d=stone(q,i)+.19*(mist(uv*vec2(6.,3.))-.5)+.016*(mist(uv*84.)-.5);
        if(d>px || q.y < -px)continue;
        float light=exp(-3.7*length(p-SUN));
        float a=phase+2.*j;
        float fog=mist(uv*vec2(4.,33.)+vec2(.115*cos(a),.054*sin(a)));
        float bank=exp(-max(0.,q.y)*12.)*smoothstep(.12,.82,fog);
        float air=HAZE*(1.+.16*sin(a)*bank);
        vec3 T=exp(-km*atmosphereExtinction(vec3(.87,air,0.))
                   -atmosphereExtinction(vec3(.1,1.,0.))*bank*41.);
        vec3 veil=vec3(.105,.224,.305)+beam*(.048+1.28*light+bank*.78);
        float f=relief(uv);
        float slope=(f-relief(uv+vec2(sign(SUN.x-p.x)*.004,.002)));
        float plants=smoothstep(.78,1.02,f+.14*valueNoise(uv*270.));
        vec3 rock=mix(vec3(.027,.037,.043),vec3(.005,.019,.015),plants);
        vec3 cliff=rock*(.16+1.4*f*f+2.*slope);
        cliff+=beam*(.056+.39*exp(32.*d))*max(0.,slope+.018)*(1.-plants*.83);
        c=mix(c,mix(veil,cliff,T),edge(d)*edge(-q.y));
    }
    return c;
}
vec3 timber=vec3(.008,.004,.003);
float boxMask(vec2 p,vec2 s){return edge(max(abs(p.x)-s.x,abs(p.y)-s.y));}
// Invert a fan of bamboo battens. Wind bows each panel between its seams.
vec3 sail(vec2 p,vec3 c,float id){
    float a=phase+id;
    float h=p.y;
    float u=0., w=0.;
    for(int i=0;i<4;i++){
        float l=-.088+.025*h;
        w=.45-.242*h*h+.044*sin(h*3.14);
        u=clamp((p.x-l)/w,0.,1.);
        h=(p.y+.059*u*(1.-u)+.046*u)/(.742+.268*u);
    }
    float panel=h*10.;
    float fold=fract(panel);
    float bulge=sin(3.14159*fold);
    float l=-.088+.025*h;
    float x=(p.x-l);
    float d=max(max(-x,x-w+.007*bulge),max(-h,h-1.));
    if(d>px)return c;
    float shadow=exp(-abs(x-.101)*72.)+.8*exp(-abs(x-.023)*211.);
    float flutter=.008*sin(8.*h+a)+.005*cos(17.*h-2.*a);
    float pleat=u+.014*bulge+.014*sin(6.*u)+flutter;
    float stitching=abs(fract(pleat*8.)-.5);
    float seam=abs(fold-.5);
    float tension=sin(28.*pleat+.73*sin(h*19.)+4.*bulge);
    float fiber=mist(vec2(p.x*84.,h*26.));
    float transmission=.38+.56*sin(2.75*u)+.21*fold+.09*tension-.4*shadow;
    transmission*=.63+.58*fiber+.15*valueNoise(p*177.);
    transmission*=.74+.26*smoothstep(.0,.062,stitching);
    transmission*=.33+.67*smoothstep(.0,.029,-d);
    transmission*=.52+.48*smoothstep(.0,.13,.5-seam);
    vec3 canvas=vec3(.005,.001,.001)+beam*vec3(.69,.123,.021)*pow(max(.035,transmission),2.1);
    canvas+=beam*.13*smoothstep(.32,.37,x)*bulge;
    canvas=mix(canvas,timber,edge((.5-seam)*.087-.0029));
    return mix(c,canvas,edge(d));
}
vec3 flag(vec2 p,vec3 c){
    float t=-p.x/.177;
    float y=p.y+.026*t+.011*t*sin(9.*t-2.*phase);
    float d=max(abs(y)-.016*(1.-t),max(p.x,-p.x-.177));
    return mix(c,vec3(.39,.017,.003)*(.7+.3*cos(9.*t-2.*phase)),edge(d));
}
vec3 junk(vec2 p,vec3 c){
    vec2 mast=vec2(-.093,1.126), fore=vec2(-.444,.79);
    float rig=rope(p,vec2(-.613,.204),fore,.00135);
    rig+=rope(p,fore,mast,.0011)+rope(p,mast,vec2(.505,.168),.0015);
    rig+=rope(p,mast,vec2(.38,.115),.001)+rope(p,vec2(-.444,.122),mast,.001);
    c=mix(c,timber,min(1.,rig));
    c=sail(p-vec2(-.093,.157),c,0.);
    px/=.65;
    c=sail((p-vec2(-.444,.154))/.65,c,1.);
    px*=.65;
    c=mix(c,timber,rope(p,vec2(mast.x,.04),mast,.007));
    c=mix(c,timber,rope(p,vec2(fore.x,.107),fore,.005));
    // Yards and their halyards support the upper corners of the fans.
    c=mix(c,timber,rope(p,vec2(-.161,.896),vec2(.059,1.127),.0047));
    c=mix(c,timber,rope(p,vec2(-.489,.634),vec2(-.343,.785),.0038));
    c=mix(c,timber,rope(p,mast,vec2(.007,1.072),.0016));
    c=mix(c,timber,rope(p,fore,vec2(-.373,.753),.0014));
    c=flag(p-mast+vec2(0.,.018),c);
    c=mix(c,timber,rope(p,vec2(-.613,.204),vec2(-.32,.079),.006));
    for(int i=0;i<5;i++){
        float t=float(i)*.2;
        vec2 tip=vec2(.027+.242*(1.-t*t)+.044*sin(3.14*t)+.025*t,.111+1.01*t);
        c=mix(c,timber,rope(p,vec2(.486,.157),tip,.0008)*.79);
    }
    float deck=.081+.246*p.x*p.x+.041*pow(abs(p.x*1.8),6.);
    vec2 q=p-vec2(.208,.128);
    float wall=boxMask(q,vec2(.155,.054));
    float window=boxMask(q,vec2(.14,.027))*edge(.13-abs(fract(q.x*25.)-.5));
    c=mix(c,timber+vec3(.98,.28,.036)*window*(.46+.54*edge(abs(q.y-.009)-.002)+.36*edge(.006-abs(q.y)))*(.42+.55*valueNoise(q*38.)),wall);
    c=mix(c,timber,boxMask(q-vec2(0.,.058+.57*q.x*q.x),vec2(.18,.012)));
    c=mix(c,timber,boxMask(p-vec2(-.23,.087),vec2(.116,.034)));
    // Pair of ribbed lanterns hung from the overhanging cabin eaves.
    for(int j=0;j<2;j++){
        vec2 v=p-vec2(.208+.166*(2.*float(j)-1.),.16);
        v.x+=.072*v.y*sin(phase+.25*float(j));
        c=mix(c,timber,boxMask(v-vec2(0.,.012),vec2(.002,.032)));
        c=mix(c,timber,boxMask(abs(v)-vec2(0.,.017),vec2(.009,.004)));
        float r=length(v*vec2(1.22,1.));
        vec3 lamp=vec3(5.,.61,.037)*(1.12-38.*r)*(.88+.12*cos(775.*v.y));
        c=mix(c,lamp,edge(r-.016))+vec3(.48,.079,.006)*exp(-82.*r);
    }
    float rail=edge(abs(p.y-deck-.036)-.002)+edge(abs(fract(19.*p.x)-.5)/19.-.002);
    c=mix(c,timber,min(1.,rail)*edge(abs(p.x)-.49)*edge(p.y-deck-.037)*edge(deck-p.y));
    float hull=max(abs(p.x)-.529,max(abs(p.x)-.387-.833*p.y,max(-p.y,p.y-deck)));
    float boards=fract((p.y-.134*p.x*p.x)*46.);
    vec3 wood=vec3(.018,.006,.003)*(.32+boards)*(.4+valueNoise(p*vec2(9.,210.)));
    wood+=vec3(.455,.159,.037)*edge(abs(p.y-deck+.014)-.003);
    wood+=vec3(.16,.055,.014)*edge(abs(p.y-deck+.032)-.0017);
    wood*=.72+.4*valueNoise(p*vec2(58.,270.));
    wood*=smoothstep(-.021,.043,p.y);
    c=mix(c,wood,edge(hull));
    return c;
}
vec3 passage(vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    px=1./iResolution.y;
    vec2 p=(fragCoord-vec2(.5*iResolution.x,0.))*px;
    float z=max(0.,WATER-p.y);
    vec2 u=vec2(p.x*24.,60.*log(.28+z));
    float swell=sin(u.y+phase+6.*valueNoise(u*.31));
    float wave=.38*swell+.94*(valueNoise(vec3(u*vec2(.9,1.52)+sin(phase),cos(phase)))-.5)
              +.31*(valueNoise(u*vec2(2.,2.87)+vec2(cos(phase),sin(phase)))-.5);
    vec2 q=p+vec2(.123*wave*z,2.*z+wave*z*1.34);
    // Effective column densities along the long, grazing sunlight path.
    vec3 column=vec3(.75,.19+.041*sin(phase),.11);
    beam=exp(-atmosphereExtinction(column)*186.)*vec3(3.65,3.5,3.1);
    px*=.66;
    vec3 c=coast(q,daylight(q));
    if(z>0.){
        float glint=exp(-31.*abs(q.x-SUN.x)-10.*abs(q.y-SUN.y));
        c=mix(vec3(.004,.029,.043),c,.72-z*1.67+.16*wave);
        c+=beam*glint*2.5;
    }
    vec2 b=p-vec2(-.222+.003*sin(phase),.183+.0035*cos(phase));
    // A moving contact ripple breaks up the reflected hull at the waterline.
    b.y+=.0042*wave*exp(-44.*abs(b.y));
    float under=max(-b.y,0.);
    b+=vec2(.22,1.15)*under*wave+vec2(0.,2.*under);
    b.x+=.014*b.y*sin(phase);
    float size=.508;
    px/=size;
    if(abs(b.x)<.36){
        float shade=exp(-17.*abs(b.y))*edge(b.y/size)*(1.-smoothstep(.17,.27,abs(b.x)));
        c*=1.-.8*shade;
        c=mix(c,junk(b/size,c),1.-smoothstep(.002,.208,under));
    }
    c*=1.36-.39*dot(p-vec2(0.,.47),p-vec2(0.,.47));
    return tonemapAgX(max(c,vec3(0.)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    vec2 offset=vec2(-.375,.125);
    for(int i=0;i<4;i++){
        c+=.25*passage(fragCoord+offset);
        offset=vec2(-offset.y,offset.x);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
