// Short wave | a straight key
// @render time=1.25
// Chamfer run and rise in scene units, up to .30 for this footprint.
const float FOOT=.27;
const float STROKE=.133626; // rounded contact tangent at full press
float phase,press,tilt;

mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float drum(vec3 p,float h,float r,float e){
    return sdCylinder(p,h-e,r-e)-e;
}
void take(inout vec2 hit,float d,float m){if(d<hit.x)hit=vec2(d,m);}
vec3 lever(vec3 p){
    p-=vec3(-.55,1.13,0);
    p.xy=turn(tilt)*p.xy;
    return p;
}
float screw(vec3 q,float a,float radius){
    q.xz=turn(a)*q.xz;
    return max(drum(q,.039,radius,.016),-sdRoundBox(q-vec3(0,.04,0),vec3(.017,.029,radius*1.2),.005));
}
float lead(vec3 p){
    return .78*length(vec2(p.y-.406+.843*(smoothstep(-4.83,-3.0,p.x)-1.),abs(p.z)-.748-.34*sin(min(0.,p.x+2.46)*1.69)));
}
vec2 map(vec3 p){
    vec2 h=vec2(p.y+.5,0.);
    take(h,sdRoundBox(p+vec3(0,.25,0),vec3(3.24,.25,1.32),.11),1.);
    // Ogee moulding and inset brass stringing.
    take(h,sdRoundBox(p+vec3(0,.39,0),vec3(3.29,.079,1.37),.06),1.);
    take(h,sdRoundBox(p+vec3(0,.282,0),vec3(3.247,.019,1.327),.009),2.);
    vec3 q=p;
    q.x+=.55;
    q.z=abs(q.z);
    float plate=sdRoundBox(q-vec3(0,.09,0),vec3(1.04,.09,1.04),.038);
    vec3 f=q-vec3(0,1.13,.49);
    vec3 arch=f;
    arch.y=max(0.,arch.y);
    float cheek=max(drum(arch.xzy,.16,.37,.028),.06-p.y);
    take(h,opChamferUnion(plate,cheek,FOOT),2.);
    take(h,drum(f.xzy,.21,.238,.025),3.);
    take(h,drum(q.xzy-vec3(0,0,1.13),.81,.142,.022),2.);
    take(h,screw((f-vec3(0,0,.32)).xzy,.52,.126),3.);
    vec3 bolt=vec3(abs(q.x)-.825,p.y-.187,q.z-.783);
    take(h,screw(bolt,1.+sign(q.x)*.67+sign(p.z)*.39,.122),3.);
    vec3 a=lever(p);
    take(h,sdRoundBox(a-vec3(.68,0,0),vec3(2.32,.101,.192),.022),3.);
    vec3 k=a-vec3(2.92,0,0);
    take(h,drum(k-vec3(0,.21,0),.14,.19,.02),2.);
    take(h,drum(k-vec3(0,.42,0),.103,.585,.065),4.);
    take(h,drum(k-vec3(0,.619,0),.172,.46,.11),4.);
    take(h,drum(k+vec3(0,.104,0),.049,.149,.014),2.);
    take(h,drum(k-vec3(0,.567,0),.021,.472,.012),2.);
    take(h,drum(k-vec3(0,.79,0),.014,.285,.01),2.);
    take(h,drum(k-vec3(0,.804,0),.014,.249,.008),4.);
    // rear travel stop
    vec3 stopP=p-vec3(-1.99,0,0);
    take(h,drum(stopP-vec3(0,.083,0),.083,.29,.021),2.);
    take(h,drum(stopP-vec3(0,.532,0),.47,.107,.012),3.);
    take(h,drum(stopP-vec3(0,.945,0),.084,.18,.018),2.);
    // contact pair
    vec3 c=p-vec3(1.35,0,0);
    take(h,drum(c-vec3(0,.09,0),.09,.29,.03),2.);
    take(h,drum(c-vec3(0,.39,0),.27,.163,.019),2.);
    take(h,drum(a-vec3(1.9,-.15,0),.051,.14,.016),2.);
    take(h,drum(c-vec3(0,.645,0),.016,.132,.009),3.);
    take(h,drum(c-vec3(0,.284,0),.069,.218,.016),2.);
    take(h,screw(a-vec3(1.9,.118,0),.83,.128),2.);
    // return spring
    vec3 s=p-vec3(.775,0,0);
    float top=1.13-.154/cos(tilt)-1.325*tan(tilt);
    take(h,drum(s-vec3(0,.055,0),.055,.249,.019),2.);
    vec3 seat=vec3(s.x,s.y-top,s.z);
    seat.xy=turn(tilt)*seat.xy;
    take(h,drum(seat-vec3(0,.026,0),.027,.247,.01),2.);
    float pitch=(top-.11)/6.;
    float y=s.y-.11-pitch*atan(s.z,s.x+.00001)/6.283185;
    float wire=length(vec2(length(s.xz)-.192,y-pitch*floor(.5+y/pitch)))-.034;
    take(h,max(wire,max(.091-s.y,seat.y-.025)),3.);
    // rear binding posts
    vec3 b=p-vec3(-2.46,0,0);
    b.z=abs(b.z)-.748;
    take(h,drum(b-vec3(0,.08,0),.08,.325,.025),2.);
    take(h,drum(b-vec3(0,.44,0),.35,.154,.018),3.);
    // Straight flutes cut only into the grip band.
    float band=1.-smoothstep(.069,.094,abs(b.y-.72));
    float flute=cos(32.*atan(b.z,abs(b.x)+.00001));
    take(h,drum(b-vec3(0,.72,0),.14,.27-.006*band*(1.+flute),.03),2.);
    take(h,drum(b-vec3(0,.506,0),.038,.24,.012),2.);
    take(h,drum(b-vec3(0,.304,0),.041,.24,.012),2.);
    take(h,screw(b-vec3(0,.864,0),.56*sign(p.z),.15),3.);
    take(h,max(lead(p)-.049,p.x+2.46),5.);
    return h;
}
// Folded softboxes in the reflected hemisphere.
vec3 studio(vec3 r,vec3 p){
    vec3 w=normalize(r+.176*p);
    float left=dot(w,normalize(vec3(-1,.55,.27)));
    float window=smoothstep(.56,.95,left)*(.28+.72*smoothstep(.03,.16,abs(w.y-.33)));
    vec3 l=vec3(.047,.069,.105)+.19*max(r.y,0.);
    l+=vec3(3.7,4.4,5.)*window;
    l+=vec3(6.,3.1,1.25)*smoothstep(.84,.998,dot(w,normalize(vec3(.8,.3,-.65))));
    l+=vec3(2.,2.3,3.)*smoothstep(.67,.94,w.y)*smoothstep(-.12,.2,abs(w.x+.16));
    l+=vec3(2.2,2.3,2.45)*smoothstep(.71,.98,w.z)*smoothstep(.04,.32,w.x+.46)*smoothstep(-.57,-.24,w.y);
    return mix(l,vec3(.135,.092,.065),smoothstep(.19,.66,-r.y));
}
vec3 shade(vec3 ro,vec3 rd){
    float t=0.;
    vec2 h;
    for(int i=0;i<150;i++){
        h=map(ro+t*rd);
        if(h.x<.0006 || t>54.) break;
        t+=.68*h.x;
    }
    vec3 p=ro+t*rd;
    if(h.y==0.)p=ro+rd*((-.5-ro.y)/rd.y);
    vec3 n=h.y==0.?vec3(0,1,0):calcNormal(p,.0025);
    vec3 light=normalize(vec3(-.82,1.,-.72));
    float sh=softShadow(p+n*.004,light,.006,6.,3.7);
    float ao=calcAO(p,n,.55);
    vec3 loc=p;
    vec3 arm=lever(p);
    if(h.y==4. || (abs(p.z)<.2 && abs(arm.y)<.102 && arm.x> -1.64)
       || (arm.x>1.7 && abs(p.z)<.2 && arm.y>-.202))loc=arm;
    float freckle=valueNoise(loc*51.);
    float patina=valueNoise(loc*6.)*.55+valueNoise(loc*17.)*.29+.16*freckle;
    vec3 grain=valueNoiseD(vec2(loc.x*5.+loc.z*9.,(loc.y+loc.z*.16)*88.));
    // Axle face has concentric tool marks, in contrast to the drawn bar.
    vec2 hub=p.xy-vec2(-.55,1.13);
    if(length(hub)<.25 && abs(p.z)>.665)
        grain=valueNoiseD(vec2(5.*hub.x,116.*length(hub)));
    float brush=grain.x;
    vec3 albedo=vec3(.011,.026,.031);
    float coat=.018;
    if(h.y==0.){
        vec2 uv=p.xz;
        float pores=valueNoise(uv*63.);
        float cloud=valueNoise(uv*1.8)*.62+valueNoise(uv*8.)*.38;
        float line=abs(uv.y-.105*uv.x+5.3);
        float gold=.43*(1.-smoothstep(.01,.047,min(line,abs(line-.147))));
        albedo=mix(albedo*(.15+cloud+pores*.5)*(.29+.71*smoothstep(-6.,1.,p.z)),vec3(.45,.229,.06),gold*.8);
        coat=.002+.003*pores;
    }
    if(h.y==1.){
        vec2 v=vec2(loc.x*.95,loc.z+loc.y*1.5);
        float bend=valueNoise(v*2.)+.25*valueNoise(v*6.);
        float ring=v.y*16.+bend*2.1;
        float oak=valueNoise(vec2(v.x*1.6,ring))*.65+valueNoise(vec2(6.*v.x,ring*5.))*.35;
        albedo=vec3(.125,.038,.016)*(.14+oak*oak*2.7)*(.72+.45*patina);
        coat=.014;
    }
    if(h.y==4.){albedo=vec3(.009,.005,.003);coat=.079;}
    if(h.y==5.){
        float braid=.5+.5*sin(79.*p.x+18.*p.y);
        albedo=(p.z>0.?vec3(.4,.029,.009):vec3(.015,.016,.019))*(.48+.7*braid);
    }
    if(h.y==2.||h.y==3.){
        n=normalize(n+vec3(.034*(patina-.5),.017*grain.z,.012*grain.y));
    }
    vec3 r=reflect(rd,n);
    vec3 env=studio(r,p);
    // Short reflection cone gives the shank and bearing their dark contact bands.
    if(h.y>0.){
        float visibility=1.;
        for(int j=0;j<5;j++){
            float travel=.036*exp2(float(j));
            float gap=map(p+.009*n+r*travel).x;
            visibility=min(visibility,smoothstep(-.01,.31*travel,gap));
        }
        env*=mix(vec3(.124,.091,.068),vec3(1.),visibility);
    }
    float fres=pow(1.-clamp(dot(n,-rd),0.,1.),5.);
    vec3 col=albedo*(.32+2.6*sh*max(dot(n,light),0.))+mix(coat,.4,fres)*env;
    if(h.y==2.||h.y==3.){
        vec3 metal=h.y==2.?vec3(.94,.564,.198):vec3(.52,.605,.72);
        float wear=smoothstep(.54,.91,patina);
        col=mix(metal,vec3(.94),fres)*(env+.19*sh*max(dot(n,light),0.))*(.64+.27*brush+.39*freckle)*(1.-wear*.59);
    }
    float edge=exp(-.056*dot(p.xz,p.xz));
    return tonemapAgXPunchy(col*mix(.12,1.,ao*ao)*(.37+edge));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    float clock=phase*3./6.2831853;
    // A (dot dash), including a small elastic return.
    press=smoothstep(.13,.26,clock)-smoothstep(.48,.66,clock)
         +smoothstep(.86,1.01,clock)-smoothstep(1.86,2.06,clock)
         +.055*pow(max(0.,1.-abs(clock-.719)*17.),2.)
         +.055*pow(max(0.,1.-abs(clock-2.12)*17.),2.);
    tilt=STROKE*press;
    vec3 ro=vec3(4.16+.18*sin(phase),5.21+.09*cos(phase),9.6);
    vec3 fw=normalize(vec3(0,.30,0)-ro);
    vec3 rt=normalize(cross(fw,vec3(0,1,0)));
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        vec2 uv=(2.*(fragCoord+vec2(i%2,i/2)*.5-.25)-iResolution.xy)/iResolution.y;
        col+=.25*shade(ro,normalize(fw*4.84+uv.x*rt+uv.y*cross(rt,fw)));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1);
}
