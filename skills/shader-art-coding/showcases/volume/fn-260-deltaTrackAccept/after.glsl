// Last watch / Cascades
// @render time=1.2
const int SAMPLES=96;
const float FOG=.98;
vec2 sun=vec2(-.61,.305);
float phase,px;
float sq(float x){return x*x;}
float edge(float d){return 1.-smoothstep(-px,px,d);}
float rect(vec2 p,vec2 b){return edge(max(abs(p.x)-b.x,abs(p.y)-b.y));}
float rod(vec2 p,vec2 a,vec2 b,float r){
    vec2 v=b-a;
    return edge(length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.))-r);
}
// Poisson points on (distance,acceptance) sorted by acceptance.
// In a constant slab only the smallest mark can change visibility.
float mist(float density,float depth,vec2 fc){
    int events=0, errors=0;
    float hit=0.;
    float jitter=hash12(fc);
    for(int i=0;i<SAMPLES;i++){
        float mark=deltaTrackFreeFlight(depth,(float(i)+jitter)/float(SAMPLES));
        if(mark>=1.)break;
        if(deltaTrackAccept(density,1.,mark,events,errors))hit+=1.;
    }
    return errors>0?-1.:hit/float(SAMPLES);
}
float ridge(float x,float k){
    float h=.28-.155*k+.18*cos(2.6*x+2.8*k);
    if(k>4.5)h=-.74+.47*exp(-sq((x-.69)*1.6));
    return h+(.44-.063*k)*fbm(vec2(x*2.7,k*9.1+8.),8,2.1,.56);
}
// Whorls lean away from the leader. Secondary tips sag below the bough.
float fir(vec2 q,float seed,float h){
    float t=q.y;
    q.x-=t*t*(.04*(hash11(seed)-.5)+.009*sin(phase+seed));
    float x=abs(q.x);
    float trunk=edge(h*max(x-.009*(1.-t),max(-.1-t,t-.997)));
    if(x>.22 || t>1.01 || t<-.18)return trunk;
    float grain=valueNoise(q*vec2(130.,90.)+seed);
    float row=(t+.49*x+.018*grain)*27.+seed+step(0.,q.x)*3.37;
    float f=fract(row);
    float reach=(.19-.176*t)*(.22+.78*hash11(row));
    float twig=.004+.026*(1.-t)*grain;
    float limb=max(x-reach-twig,(abs(f-.55)-.24-.39*grain)/27.);
    limb=min(limb,x-(.018+.072*grain)*(1.-t));
    return max(trunk,edge(h*max(limb,t-1.)));
}
float pine(vec2 p,float k,float size,float layer){
    float id=floor(p.x/size);
    float m=0.;
    for(int i=-1;i<=1;i++){
        float j=id+float(i);
        vec3 r=hash32(vec2(j,k+layer*51.));
        float x=(j+.08+.84*r.x)*size;
        float h=size*(.91+3.45*r.y);
        if(k==5.)h*=.25+.75*smoothstep(.16,.56,abs(x-.68));
        float root=ridge(x,k)-size*(.2+.93*layer);
        if(abs(p.x-x)<.26*h && p.y<root+1.03*h)
            m=max(m,fir((p-vec2(x,root))/h,r.z*243.,h));
    }
    return m;
}
// Projected lookout. The near corner is offset from the roof apex.
vec3 lookout(vec3 c,vec2 p){
    p-=vec2(.647,.122);
    if(abs(p.x)>.44 || p.y>.83 || p.y<-.69)return c;
    vec3 iron=vec3(.007,.012,.016),edgeLit=vec3(.19,.086,.031);
    vec3 wood=vec3(.038,.025,.02);
    // Hot exhaust rises, then bends into the crosswind. The phase
    // advances along the plume instead of translating a noise tile.
    float z=p.y-.35;
    if(z>0.){
        float roll=phase-z*19.;
        float w=.012+.167*z;
        float off=p.x+.128-z*z*2.3-.096*z*sin(roll);
        float curl=fbm(vec2(off*31.+cos(roll),z*16.+sin(roll)),4);
        float steam=exp(-sq(off/w+curl))*exp(-z*7.)*(1.-smoothstep(.29,.44,z))*smoothstep(0.,.027,z);
        c=mix(c,vec3(.27,.18,.105),steam*(.49+.34*curl));
    }
    float glow=exp(-length((p-vec2(-.04,.132))*vec2(8.,16.)));
    float beacon=.15+pow(max(0.,cos(phase*2.)),14.);
    float lamp=length(p-vec2(.099,.575));
    c=mix(c,iron,rod(p,vec2(.099,.29),vec2(.099,.575),.003));
    for(int i=0;i<3;i++){
        float y=.52-.024*float(i);
        c=mix(c,iron,rod(p,vec2(.07,y),vec2(.13,y),.0017));
    }
    c+=vec3(1.,.049,.003)*beacon*(14.*edge(lamp-.006)+1.2*exp(-lamp*63.));
    // Tension stays, far legs, intermediate landings and open stair flights.
    for(int i=0;i<2;i++){
        float s=i==0?-1.:1.;
        c=mix(c,iron,rod(p,vec2(.099,.49),vec2(s*.217,.016),.0012)*.68);
        c=mix(c,iron,rod(p,vec2(s*.132,.032),vec2(s*.201,-.602),.009));
    }
    for(int j=0;j<3;j++){
        float f=float(j),s=j==1?-1.:1.;
        vec2 q=p+vec2(0.,.189*f);
        q.x*=s;
        float diag=q.y+.097-.63*q.x;
        c=mix(c,iron,rect(q-vec2(0.,-.188),vec2(.191,.008)));
        if(abs(q.x)<.15){
            c=mix(c,iron,edge(abs(diag)-.008));
            c=mix(c,wood,edge(abs(q.y+.097-.019*floor(q.x*33.+.5))-.005));
            c=mix(c,iron,edge(abs(diag-.052)-.0025));
            if(diag>.0 && diag<.052)c=mix(c,iron,edge(abs(fract(q.x*16.)-.5)/16.-.002));
        }
        for(int i=0;i<2;i++){
            float a=i==0?-1.:1.;
            c=mix(c,iron,rod(q,vec2(a*.15,0.),vec2(-a*.17,-.187),.004));
        }
    }
    vec2 q=p;
    q.x/=(1.-.51*min(0.,q.y));
    for(int i=0;i<3;i++){
        float x=i==0?-.168:i==1?.064:.166;
        c=mix(c,iron,rect(q-vec2(x,-.29),vec2(.011,.29)));
        c=mix(c,edgeLit*.45,rect(q-vec2(x-.01,-.29),vec2(.0017,.29)));
        c=mix(c,iron,rect(q-vec2(x,-.459),vec2(.021,.082)));
    }
    float side=step(.079,p.x);
    q=p;
    q.y-=abs(p.x-.079)*mix(.083,.171,side);
    float boards=.64+.36*hash11(q.y*93.);
    vec3 wall=mix(wood,iron,side)*boards;
    c=mix(c,wall,rect(q-vec2(0.,.11),vec2(.187,.108)));
    float u=(q.x+.185)*mix(22.7,27.,side);
    float pane=rect(q-vec2(0.,.14),vec2(.18,.058))*edge(abs(fract(u)-.5)/24.-.017);
    vec3 glass=mix(vec3(1.,.399,.089),vec3(.055,.101,.127),side*.96);
    glass*= (.69+.4*hash11(u))*(.52+4.1*glow)*(1.-.57*smoothstep(.14,.2,q.y));
    glass+=vec3(4.,1.52,.35)*exp(-length(q-vec2(-.05,.155))*75.);
    glass*=1.-.8*rect(q-vec2(.017,.094),vec2(.032,.021));
    glass*=1.-.84*rect(q-vec2(-.131,.136),vec2(.012,.065));
    c=mix(c,glass,pane);
    c=mix(c,iron,rect(q-vec2(0.,.172),vec2(.186,.002)));
    c=mix(c,iron,rect(q-vec2(0.,.077),vec2(.19,.006)));
    // Chimney, standing seam hip roof and fascia.
    c=mix(c,iron,rect(p-vec2(-.128,.293),vec2(.014,.06)));
    c=mix(c,iron,rect(p-vec2(-.128,.351),vec2(.022,.005)));
    float roof=max(.208-q.y,p.y-.345+.45*abs(p.x));
    float seam=fract((p.x-.32*(p.y-.24))*49.);
    vec3 tin=mix(vec3(.046,.051,.057),iron,smoothstep(.0,.008,p.x-.66*(.346-p.y)));
    c=mix(c,tin*(.7+.4*seam+.27*valueNoise(p*170.)),edge(roof));
    c=mix(c,iron,rect(q-vec2(0.,.209),vec2(.229,.009)));
    c=mix(c,edgeLit,rod(p,vec2(-.231,.24),vec2(0.,.345),.0027));
    // Deck and guard.
    c=mix(c,iron,rect(q,vec2(.254,.015)));
    for(int i=0;i<3;i++){
        float y=.036*float(i);
        c=mix(c,iron,rect(q-vec2(0.,y),vec2(.251,.003)));
    }
    c=mix(c,iron,rect(vec2((fract(q.x*12.+.5)-.5)/12.,q.y-.037),vec2(.0034,.039))*edge(abs(q.x)-.254));
    return c+vec3(.166,.047,.007)*glow;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    phase=6.2831853*fract(iTime/3.);
    px=1.34/iResolution.y;
    float d=length(p-sun);
    vec2 wind=vec2(cos(phase),sin(phase));
    vec3 gold=vec3(1.,.382,.103);
    vec2 sky=p*vec2(1.9,8.)+.068*wind;
    float clouds=fbm(sky+fbm(sky*.66,4)*.72,8);
    vec3 c=mix(vec3(2.,.69,.243),vec3(.035,.118,.227),smoothstep(.23,1.08,p.y+.52*clouds));
    c+=gold*(3.*exp(-d*3.6)+22.*edge(d-.083));
    // Soft mountain shadow projected away from the sun.
    float shaft=0.;
    for(int i=0;i<7;i++){
        vec2 r=mix(sun,p,.17+.017*float(i));
        shaft+=smoothstep(-.044,.079,r.y-ridge(r.x,0.))/7.;
    }
    for(int i=0;i<6;i++){
        float k=float(i);
        float y=p.y-ridge(p.x,k);
        float mask=edge(y);
        float size=.006*exp(.92*(k-2.));
        if(i>=2 && y<5.*size+.06 && y>-.05)mask=max(mask,pine(p,k,size,0.));
        vec3 mountain=vec3(.012,.033,.052)*(.26+2.1*exp(-k*.63))*(1.+fbm(p*18.,5));
        c=mix(c,mountain,mask);
        if(i>=4 && y<4.*size+.05 && y>-.42)
            c=mix(c,mountain*.46,pine(p,k,size*.81,1.));
        if(i==5){
            c=lookout(c,p);
            // A broken basalt cap occludes the footings below grade.
            vec2 cliff=vec2(p.x+.28*p.y,p.y);
            float strata=fbm(cliff*vec2(13.,5.),5);
            float jag=fbm(cliff*vec2(88.,53.),4);
            float rock=y+.045+.081*strata+.026*jag;
            float ledge=smoothstep(.02,.3,strata+jag*.42)*exp(-abs(rock)*13.);
            vec3 basalt=vec3(.009,.016,.022)*(.86+strata+jag*.38);
            basalt+=vec3(.102,.05,.017)*ledge*exp(-sq((p.x-.37)*2.9));
            c=mix(c,basalt,edge(rock));
            if(y<.25 && y>-.56)
                c=mix(c,vec3(.003,.007,.009),pine(p,5.,.081,2.));
        }
        vec2 drift=vec2(cos(phase+.53*k),sin(phase+.53*k));
        vec2 a=p*vec2(3.,10.)+k*14.+drift*vec2(.324,.124);
        float n=fbm(a+fbm(a*1.4-.21*wind,4),7);
        float rho=clamp(.43-.53*p.y-.057*k+n*.78,0.,1.);
        vec3 light=vec3(.068,.151,.226)+gold*(.12+3.6*exp(-1.95*d))*exp(-.39*k)*(.21+1.23*shaft);
        c=mix(c,light,mist(rho,FOG*(i==5?.093:1.),fragCoord+vec2(0.,k*3171.)));
    }
    c+=gold*.19*exp(-d*4.);
    c*=1.1-.19*dot(p,p);
    fragColor=vec4(linearToSrgb(tonemapACES(c))+ditherTPDF(fragCoord,0),1.);
}
