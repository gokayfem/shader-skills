// Studio still life: a smooth-blended sculpture on a plinth, with a gold ring.
// Shows: SDF modeling (smooth union whose blend weight also blends color), PBR key light with soft shadows,
// sky fill + bounce with AO, sky reflections, ray-footprint filtering, fog, AgX, supersampling, DEBUG_MODE.
// Paste-ready version: python3 scripts/glsl_tools.py bundle after.glsl -o scene.glsl
// @render time=1.2

#define DEBUG_MODE 0   // 0 final | 1 distance slice | 2 normals | 3 material ids | 4 steps | 5 shadow/AO/blend | 6 light terms
#define AA 8           // samples per pixel (4-8 for stills)

// Beckoning • a porcelain automaton
const vec3 SUN_DIR = normalize(vec3(-.73,.89,.82));
const vec3 SUN_COLOR = vec3(2.19,1.69,1.24);
const vec3 SKY_FILL = vec3(.146,.173,.234);
const vec3 GROUND_FILL = vec3(0.16, 0.075, 0.039);
const float BLEND = 0.17;   // positive width of the neck blend
const float EXPOSURE = 1.12;
const float FOCAL = 4.228;  // focal length in half-frame heights
const float MAT_FLOOR = 1.0, MAT_PLINTH = 2.0, MAT_GLAZE = 3.0, MAT_GOLD = 4.0;
const float COLLAR=5., ARM=6., SLEEVE=7., PAWS=8., LINING=9., PETAL=10.;
const vec3 HINGE=vec3(.677,1.046,.513);

// A cam raises the paw slowly, then lets it curl over. The bell and
// its striker follow at different phases, in the frame of the hanger.
float phase(){return 3.03*iTime+2.52;}
vec3 pendant(vec3 p){
    p-=vec3(0,1.054,.567);
    float a=phase()-.71;
    p.xy=rot2(.087*sin(a)+.018*sin(2.*a))*p.xy;
    p.yz=rot2(.477+.054*cos(a))*p.yz;
    return p+vec3(0,.19,0);
}
const vec3 ivory = vec3(0.91,0.805,0.63);
const vec3 gilt = vec3(1.0,0.56,0.16);
const vec3 ink = vec3(0.009,0.006,0.009);
const vec3 red = vec3(.61,.022,.008);

// Inverse hinge transform. Keep decoration in the same space as the moving clay.
vec3 armSpace(vec3 p) {
    p-=HINGE;
    p.xy=rot2(.099)*p.xy;
    float t=phase();
    float lift=.473+.411*sin(t-.31*sin(t))-.049*cos(2.*t);
    p.yz=rot2(-lift)*p.yz;
    return p;
}

// Softly blend three digital pads into a palm instead of engraving cuts.
// Local +Y points at the toes and +Z faces the viewer.
float pawForm(vec3 u){
    float palm=sdEllipsoid(u,vec3(.186,.167,.157));
    vec3 digit=vec3(abs(u.x)-.115,u.y-.086,u.z-.070);
    float side=sdEllipsoid(digit,vec3(.084,.110,.095));
    float middle=sdEllipsoid(u-vec3(0,.104,.083),vec3(.091,.114,.096));
    return smin(palm,smin(side,middle,.039),.063);
}

vec3 sleeveSpace(vec3 p){
    if(p.x>0.){
        p-=HINGE;
        p.xy=rot2(.099)*p.xy;
    }else{
        p-=vec3(-.406,.604,.424);
        p.yz=rot2(-2.64)*p.yz;
    }
    return p;
}
vec3 earSpace(vec3 p){
    p.x = abs(p.x);
    p -= vec3(.38,1.765,0);
    p.xy = rot2(.265)*p.xy;
    return p;
}

// Turn the foot and lid from three bevelled blanks.
float blank(vec3 p,float y,float h,float r,float bevel){
    p.y-=y;
    p.z*=1.24;
    return (sdCylinder(p,h-bevel,r-bevel)-bevel)/1.24;
}

// Cupped, notched plum petals on the counter, with a central vein.
float fallen(vec3 p,vec2 center,float angle,float scale){
    vec2 q=rot2(angle)*(p.xz-center)/scale;
    float rise=min(.026,1.34*q.x*q.x+1.31*q.y*q.y+.078*abs(q.y));
    float rim=length(vec2(.614*q.x,q.y))-.057-.153*q.x;
    rim=max(rim,.021-length(q-vec2(.133,0)));
    return scale*max(rim,(abs(p.y/scale-.005-rise)-.005)*.81);
}
vec2 map(vec3 p) {
    vec2 res=vec2(p.y,MAT_FLOOR);
    {
        float petal=fallen(p,vec2(-1.33,-.204),-.51,1.02);
        petal=min(petal,fallen(p,vec2(-1.115,.045),.61,.81));
        petal=min(petal,fallen(p,vec2(-1.40,.183),1.21,.926));
        petal=min(petal,fallen(p,vec2(1.37,.26),-.341,1.14));
        petal=min(petal,fallen(p,vec2(1.091,.679),.24,.938));
        if(petal<res.x) res=vec2(petal,PETAL);
    }
    float base=min(blank(p,.04,.04,.941,.017),blank(p,.151,.056,1.012,.025));
    if(base<res.x) res=vec2(base,MAT_PLINTH);
    float gold=blank(p,.086,.023,.924,.01);

    // Cast bell. Revolve a tapered wall, hollow it from below and roll
    // its lip. Both the moving striker and hanging ring cast shadows.
    vec3 b=pendant(p);
    float wall=sdCappedCone(b,.079,.133,.085)-.009;
    wall=smin(wall,sdSphere(b-vec3(0,.049,0),.092),.028);
    float throat=sdCappedCone(b+vec3(0,.031,0),.109,.14,.071);
    wall=smoothSubtract(wall,throat,.005);
    // Repousse ridges follow the chased ivy band on the tapered wall.
    if(abs(b.y)<.057 && length(b.xz)>.084){
        float scallop=.012*sin(12.*atan(b.z,b.x));
        float chasing=min(abs(b.y-scallop),abs(abs(b.y)-.032));
        wall-=.0026*(1.-smoothstep(.0,.007,chasing));
    }
    wall=min(wall,sdTorus(b+vec3(0,.077,0),vec2(.139,.013)));
    wall=min(wall,sdTorus(b-vec3(0,.057,0),vec2(.101,.006)));
    vec3 striker=b-vec3(0,.074,0);
    striker.xy=rot2(.184*sin(phase()-1.46))*striker.xy;
    striker.yz=rot2(.12*cos(phase()))*striker.yz;
    float clapper=sdCapsule(striker,vec3(0),vec3(0,-.202,0),.009);
    clapper=min(clapper,sdSphere(striker+vec3(0,.202,0),.035));
    float ring=sdTorus((b-vec3(0,.165,0)).xzy,vec2(.049,.012));
    float bail=sdTorus((p-vec3(0,1.056,.532)).yxz,vec2(.043,.014));
    gold=min(gold,min(wall,min(ring,bail)));
    if(gold<res.x) res=vec2(gold,MAT_GOLD);
    if(clapper<res.x) res=vec2(clapper,LINING);

    // Head and haunches share the original two-glaze blend. The upper
    // chest narrows towards the neck beneath the separate rolled collar.
    vec3 q=vec3(abs(p.x),p.yz);
    float body=sdEllipsoid(p-vec3(0,.625,0),vec3(.576,.587,.48));
    body=smin(body,sdEllipsoid(q-vec3(.365,.433,.016),vec3(.31,.312,.357)),.1);
    body=smoothSubtract(body,p.y-.184,.024);
    vec3 foot=q-vec3(.338,.291,.434);
    foot.xz=rot2(.153)*foot.xz;
    foot.yz=rot2(-1.25)*foot.yz;
    float pads=pawForm(foot*vec3(.941,1.,1.24))*.80;
    pads=max(pads,.202-p.y);
    vec3 down=sleeveSpace(vec3(-abs(p.x),p.y,p.z));
    down.z=-down.z;
    float rest=pawForm((down-vec3(0,.022,0))*1.116)*.896;
    pads=min(pads,max(rest,p.x));
    if(pads<res.x) res=vec2(pads,PAWS);
    float head=sdEllipsoid(p-vec3(0,1.51,0),vec3(.679,.516,.52));
    vec3 e=earSpace(p);
    e.z*=1.42;
    float ear=sdRoundCone(e,.234,.052,.37)/1.42;
    float bowl=sdRoundCone(e-vec3(0,.104,.189),.137,.043,.211)/1.42;
    head=smin(head,smoothSubtract(ear,bowl,.033),.057);
    float muzzle=sdEllipsoid(p-vec3(0,1.409,.383),vec3(.22,.158,.135));
    head=smin(head,muzzle,.077);
    vec2 blob=sminBlend(head,body,BLEND);
    vec3 neck=p-vec3(0,1.099,0);
    neck.y+=.054*neck.z+.035*neck.z*neck.z;
    neck.x*=.915;
    float band=sdTorus(neck,vec2(.451,.075));
    band=min(band,sdTorus(vec3(neck.x,abs(neck.y)-.052,neck.z),vec2(.504,.011)));
    blob.x=smoothSubtract(blob.x,band-.001,.025);
    if(blob.x<res.x) res=vec2(blob.x,MAT_GLAZE+.99*blob.y);
    if(band<res.x) res=vec2(band,COLLAR);

    // Each sleeve is gathered under its cuff. The broader hanging fold
    // joins the shoulder, concealing the forepaw's spherical bearing.
    vec3 v=sleeveSpace(p);
    bool up=p.x>0.;
    float reach=up ? .318 : .209;
    vec3 gather=v;
    float fold=sin(28.*v.y+7.*v.x+3.*v.z);
    gather.z+=.014*fold+.009*sin(19.*v.x+4.*v.y);
    gather.x+=.012*sin(26.*v.y+9.*v.z);
    float tube=sdRoundCone(vec3(gather.x,-gather.y-.109,gather.z),.193,.216,reach-.094);
    tube=max(tube,v.y+.073);
    float shoulder=sdCapsule(p,up?vec3(.329,.819,.191):vec3(-.315,.791,.122),
                              up?vec3(.538,.712,.391):vec3(-.453,.782,.282),.21);
    float drape=smin(tube*.69,shoulder,.079);
    vec3 hem=v+vec3(0,.082,0);
    drape=min(drape,sdTorus(hem,vec2(.186,.034)));
    drape=smoothSubtract(drape,band-.003,.026);
    if(drape<res.x) res=vec2(drape,SLEEVE);

    vec3 a=armSpace(p);
    float arm=sdRoundCone(a,.165,.131,.324);
    arm=smin(arm,sdEllipsoid(a-vec3(0,.162,-.016),vec3(.164,.233,.139)),.049);
    vec3 paw=a-vec3(0,.433,.045);
    paw.yz=rot2(-.254)*paw.yz;
    arm=smin(arm,pawForm(paw),.066);
    float dewclaw=sdEllipsoid(paw-vec3(-.117,-.046,.089),vec3(.059,.069,.063));
    arm=smin(arm,dewclaw,.045);
    if(arm<res.x) res=vec2(arm,ARM);
    return res;
}

// Paint masks use world-space pixel widths, even inside material branches.
float paint(float d,float px) { return 1.0-smoothstep(-px,px,d); }
void leafGold(inout vec3 c,inout float metal,float mask) {
    c=mix(c,gilt,mask);
    metal=mix(metal,1.,mask);
}
void blossom(vec2 p,float px,inout vec3 c,inout float metal) {
    float a=atan(p.y,abs(p.x)+1e-6);
    if(p.x<0.) a=3.14159265-a;
    float r=length(p);
    float edge=r-.082-.019*cos(5.*a)+.005*cos(10.*a);
    float petals=paint(edge,px);
    c=mix(c,red*(1.+.42*cos(5.*a)),petals);
    metal*=1.-petals;
    float line=min(abs(edge)-.005,r-.018);
    line=min(line,max(abs(sin(5.*a))*r-.0025,r-.046));
    leafGold(c,metal,paint(line,px));
}
void material(float id,vec3 p,float footprint,out vec3 albedo,out float rough,out float metal){
    float m=floor(id), px=footprint*.72;
    metal=0.;
    rough=.235;
    vec3 c=ivory;
    vec3 q=vec3(abs(p.x),p.yz);
    if(m==PETAL){
        c=mix(vec3(.749,.132,.141),vec3(1.,.706,.642),smoothstep(.0,.016,p.y));
        rough=.61;
    }else if(m==MAT_FLOOR){
        float check=filteredChecker(p.xz*1.45,vec2(footprint*1.45));
        // A sawn growth cone and knot. Use the grazing footprint to
        // suppress latewood and pores before they become subpixel.
        vec2 w=rot2(-.353)*p.xz;
        vec2 knot=(w-vec2(-1.61,.173))*vec2(.76,1.96);
        float burl=length(knot);
        float warp=.16*valueNoise(w*1.28)+.048*valueNoise(w*3.91);
        float heart=length(vec2(.286*w.x,w.y+.31+warp));
        heart+=.18*exp(-3.*burl)+.007*valueNoise(w*15.);
        float fine=1.-smoothstep(.005,.023,footprint);
        float grain=.48+.27*sin(52.*heart+5.*valueNoise(w*2.));
        grain+=.16*valueNoise(vec2(5.*w.x,67.*heart));
        grain+=fine*.19*sin(183.*heart);
        grain*=1.-.58*exp(-10.*burl);
        c=mix(vec3(.033,.009,.004),vec3(.109,.039,.016),grain)*(.93+.10*check);
        c*=.83+.32*valueNoise(w*vec2(4.,28.));
        rough=.32+.125*grain;
    }else if(m==MAT_PLINTH){
        c=vec3(.047,.0028,.001)*(.71+.68*valueNoise(p*vec3(9,87,12)));
        leafGold(c,metal,paint(abs(p.y-.148)-.003,px));
        float radius=length(p.xz*vec2(1.,1.24));
        if(p.y>.20){
            float rule=abs(abs(radius-.915)-.025)-.005;
            // Sparse powdered gold between the two rings of lacquer.
            vec2 uv=vec2(atan(p.z,p.x+1.e-5)*.92,radius);
            float flakes=.56*smoothstep(.43,.86,valueNoise(uv*88.));
            leafGold(c,metal,max(paint(rule,px),flakes*paint(abs(radius-.915)-.02,px)));
        }
        float edgeWear=smoothstep(1.001,1.013,radius)*smoothstep(.36,.92,valueNoise(p*vec3(68.,183.,71.)));
        c=mix(c,vec3(.21,.066,.016),edgeWear*.142);
        rough=.195+.14*edgeWear+.05*valueNoise(p*68.);
    }else if(m==MAT_GOLD){
        c=gilt;
        metal=1.;
        vec3 b=pendant(p);
        float lathe=valueNoise(vec2(21.*p.x,155.*(p.y>.26?b.y:p.y)));
        rough=.23+.12*lathe;
        c*=.75+.43*lathe;
        if(p.y>.26){
            float angle=atan(b.z,b.x+1e-6);
            float chase=abs(b.y-.012*sin(12.*angle))-.004;
            float border=abs(abs(b.y)-.032)-.004;
            float patina=paint(min(chase,border),px);
            c*=mix(vec3(1.,.82,.62),vec3(.43,.215,.086),patina);
            if(b.y<.062 && length(b.xz)<.092-.31*b.y) c*=.23;
            rough+=.082*patina;
        }
    }else if(m==LINING){
        c=vec3(.87,.391,.071);
        metal=.77;
        rough=.32;
    }else if(m==COLLAR){
        float y=p.y-1.099+.054*p.z+.035*p.z*p.z;
        float braid=sin(143.*p.x+109.*y)*sin(84.*y-177.*p.x);
        c=red*(.68+.134*braid);
        rough=.48;
        float ridge=length(vec2(length(p.xz*vec2(.915,1.))-.504,abs(y)-.052));
        leafGold(c,metal,paint(ridge-.013,px));
    }else if(m==SLEEVE){
        vec3 v=sleeveSpace(p);
        float threads=sin(247.*v.y+21.*v.x)*sin(253.*v.x+37.*v.z);
        c=vec3(.005,.067,.073)*(.94+.192*threads);
        rough=.62;
        // Gilt leaf stitches follow the grain on each gathered cuff.
        float arc=atan(v.x,v.z+1.e-6);
        float lattice=.197*arc;
        vec2 sprig=vec2(mod(lattice+.067,.134)-.067,v.y+.245);
        sprig.x=abs(sprig.x);
        sprig=rot2(-.73)*(sprig-vec2(.021,.008));
        float leaf=length(sprig*vec2(.52,1.))-.013;
        float thread=paint(leaf,px)*smoothstep(.05,.12,abs(v.z))*smoothstep(-.33,-.293,v.y);
        c=mix(c,vec3(.49,.274,.082)*(.82+.148*threads),thread);
        float y=v.y+.082;
        float cuffMask=1.-smoothstep(.209,.227,length(v.xz));
        c=mix(c,red*.58,cuffMask*paint(abs(y)-.037,px));
        leafGold(c,metal,cuffMask*paint(abs(abs(y)-.026)-.005,px));
        leafGold(c,metal,cuffMask*paint(abs(y+.078+.014*cos(42.*v.x))-.003,px));
    }else if(m==ARM || m==PAWS){
        c=ivory;
        if(m==ARM){
            vec3 a=armSpace(p);
            float spot=length(a-vec3(.137,.129,-.051))-.138+.008*valueNoise(a*32.);
            c=mix(c,vec3(.817,.192,.031),paint(spot,px));
            leafGold(c,metal,paint(abs(spot)-.004,px));
        }
    }else{
        float w=fract(id)/.99;
        vec3 jade=srgbToLinear(vec3(.017,.263,.274));
        c=mixOklab(jade,ivory,w);
        if(p.y<1.08){
            // Staggered scallops wrap around the ceramic coat.
            float u=.51*atan(p.x,p.z+1e-6);
            float wave=1.;
            for(int i=0;i<2;i++){
                vec2 cell=mod(vec2(u,p.y)+float(i)*vec2(.104,.071),vec2(.208,.142));
                float radius=length(cell-vec2(.104,0));
                wave=min(wave,max(abs(mod(radius+.012,.024)-.012)-.002,abs(radius-.072)-.036));
            }
            c=mix(c,vec3(.10,.33,.28),.161*paint(wave,px));
            if(p.z>.38 && p.y>.43){
                float twig=sdSegment(p.xy,vec2(-.304,.823),vec2(-.032,.602));
                twig=min(twig,sdSegment(p.xy,vec2(-.032,.602),vec2(.166,.562)));
                twig=min(twig,sdSegment(p.xy,vec2(-.155,.684),vec2(.20,.746)));
                leafGold(c,metal,paint(twig-.006,px));
                blossom(p.xy-vec2(-.155,.684),px,c,metal);
                blossom(rot2(.4)*(p.xy-vec2(.088,.58))*1.25,px*1.25,c,metal);
                blossom((p.xy-vec2(.20,.746))*1.68,px*1.68,c,metal);
            }
        }else{
            vec3 ear=earSpace(p);
            float brush=.008*(valueNoise(p*61.)-.5)+.013*(valueNoise(p*12.)-.5);
            float marking=length(p-vec3(.42,1.98,.187))-.337+brush;
            c=mix(c,vec3(.82,.204,.027),paint(marking,px));
            c=mix(c,vec3(.017,.029,.036),paint(length(p-vec3(-.47,1.97,.19))-.355+brush,px));
            if(ear.z>0.){
                float well=sdRoundCone(ear*vec3(1.,1.,1.42)-vec3(0,.104,.189),.137,.043,.211);
                c=mix(c,vec3(.94,.138,.071),paint(well-.009,.012));
            }
            if(p.z>.12){
                vec2 tuft=rot2(.25)*(q.xy-vec2(.076,1.88));
                float stripe=min(length(tuft*vec2(1,.48))-.017,length((q.xy-vec2(0,1.86))*vec2(1,.42))-.021);
                leafGold(c,metal,paint(stripe,px));
                vec2 f=q.xy-vec2(.253,1.537)+.23*brush;
                float taper=1.-smoothstep(.012,.123,abs(f.x));
                float eye=length(vec2(max(abs(f.x)-.101,0.),f.y-.044+6.*f.x*f.x))-.01-.011*taper;
                float mouth=abs(length(q.xy-vec2(.06,1.427))-.06)-.009;
                mouth=max(mouth,p.y-1.435);
                mouth=min(mouth,sdSegment(q.xy,vec2(0,1.425),vec2(0,1.466))-.009);
                vec2 cheek=q.xy-vec2(.389,1.419);
                c=mix(c,vec3(.98,.14,.065),.86*paint(length(cheek*vec2(.70,1))-.064+brush,.014));
                float whisker=1.;
                float freckles=min(length(q.xy-vec2(.158,1.427)),length(q.xy-vec2(.207,1.411)));
                freckles=min(freckles,length(q.xy-vec2(.167,1.385)));
                c=mix(c,vec3(.266,.065,.019),paint(freckles-.008,px));
                for(int i=-1;i<=1;i++){
                    float j=float(i);
                    float along=clamp((cheek.x+.012)/(.197-.02*j*j),0.,1.);
                    vec2 stroke=vec2(-.012+(.197-.02*j*j)*along,
                       .029*j+(.047*j-.012)*along+.027*along*along);
                    whisker=min(whisker,length(cheek-stroke)-mix(.011,.002,along));
                }
                c=mix(c,ink,paint(min(eye,min(mouth,whisker)),px));
                c=mix(c,red,paint(length((q.xy-vec2(0,1.466))*vec2(.68,1.))-.029,px));
            }
        }
    }
    vec3 clay = m==ARM ? armSpace(p) : p;
    if(m==ARM || m==PAWS || m==MAT_GLAZE){
        // Broken hairlines in translucent glaze. The coarser fired pigment
        // pools independently of the outer varnish.
        vec2 coord=clay.xy+clay.z*vec2(.31,-.17);
        float pool=valueNoise(clay*13.);
        float enamel=valueNoise(clay*51.);
        vec2 warp=vec2(valueNoise(coord*28.),valueNoise(coord*35.+4.));
        float edge=voronoiBorder(coord*11.+.18*warp+.034*enamel,1.).x;
        float craze=paint(edge-.012,px*12.)*smoothstep(.22,.78,pool);
        c*=1.+.105*(pool-.5)+.072*(enamel-.5)-.274*craze;
        rough=.132+.08*enamel+.081*craze;
    }
    albedo=c;
}

// Paper lantern, shelves and a backlit lattice at different depths.
// Blur widths are in each plane's coordinates, increasing with distance.
float softBox(vec2 p,vec2 b,float blur){
    vec2 d=abs(p)-b;
    return paint(length(max(d,0.))+min(max(d.x,d.y),0.),blur);
}
vec3 lantern(vec3 bg,vec2 q,float blur){
    float bulb=length(vec2(q.x,max(abs(q.y)-.143,0.)));
    float radius=.274-.06*q.y*q.y;
    float paper=paint(bulb-radius,blur);
    float ribs=.95-.19*pow(.5+.5*cos(q.y*113.+2.2*q.x*q.x),3.);
    float side=clamp(1.-bulb*bulb*12.,.0,1.);
    vec3 color=mix(vec3(.33,.012,.002),vec3(2.12,.194,.014),side);
    color*=ribs*(.86+.19*valueNoise(q*vec2(19,7)));
    // Painted double stripe and a five-lobed plum crest.
    float stripe=paint(abs(abs(q.y)-.279)-.021,blur);
    stripe+=.78*paint(abs(abs(q.y)-.225)-.006,blur*.69);
    vec2 f=q-vec2(.036,.006);
    float phaseAngle=atan(f.y,f.x+1e-6);
    float petals=length(f)-.085-.023*cos(5.*phaseAngle);
    float crest=paint(abs(length(f)-.142)-.012,blur*.72);
    crest=max(crest,paint(petals,blur)*(1.-paint(length(f)-.028,blur*.61)));
    color=mix(color,vec3(.063,.005,.001),clamp(stripe+crest,0.,1.)*.962);
    float cap=softBox(vec2(q.x,abs(q.y)-.417),vec2(.145,.043),blur);
    float cord=softBox(q,vec2(.012,.97),blur);
    bg=mix(bg,vec3(.011,.004,.003),cord);
    bg=mix(bg,color,paper);
    float trim=paint(abs(abs(abs(q.y)-.417)-.031)-.005,blur*.61);
    vec3 end=vec3(.011,.003,.002)+vec3(.105,.037,.008)*exp(-23.*abs(q.x+.091));
    bg=mix(bg,end+trim*vec3(.168,.053,.014),cap);
    float tassel=softBox(q-vec2(0,-.544),vec2(.025,.074),blur);
    bg=mix(bg,vec3(.25,.014,.003),tassel);
    return bg+vec3(.102,.017,.001)*exp(-8.*max(bulb-.222,0.));
}
// A row of nested tea bowls catches the spill from the paper lantern.
vec3 bowls(vec3 wall,vec2 q,float blur){
    float rim=abs(q.x)-.122;
    for(int i=0;i<3;i++){
        float y=q.y-.036*float(i);
        float side=rim-.78*y;
        float mask=paint(max(side,abs(y+.045)-.046),blur);
        float line=paint(abs(y)-.008,blur);
        vec3 porcelain=vec3(.037,.023,.016)+
            vec3(.21,.088,.035)*exp(-17.*abs(q.x+.048));
        wall=mix(wall,porcelain+line*vec3(.31,.133,.054),mask);
    }
    return wall;
}
vec3 setting(vec3 ro,vec3 rd){
    vec2 slope=rd.xy/min(-.001,rd.z);
    vec2 q=(ro.xy+(-3.3-ro.z)*slope-vec2(.879,1.04))*.43;
    vec2 pane=q-vec2(1.68,.17);
    float backing=softBox(pane,vec2(.65,.69),.044);
    vec2 cell=abs(mod(pane+vec2(.157,.094),vec2(.314,.188))-vec2(.157,.094));
    float grate=paint(min(cell.x,cell.y)-.018,.033);
    float shade=valueNoise(4.*q)+.4*valueNoise(11.*q);
    vec3 sky=mix(vec3(.012,.045,.048),vec3(.139,.306,.368),smoothstep(.32,1.12,shade));
    vec3 room=mix(vec3(.017,.005,.003),sky,backing*(1.-.81*grate));
    float beam=softBox(q-vec2(1.534,0),vec2(.069,1.5),.034);
    room=mix(room,vec3(.019,.007,.004),beam);
    // Warm shelves recede towards the left.
    vec2 timber=vec2(q.x,mod(q.y+.53,.445)-.2225);
    float shelf=softBox(timber,vec2(2.7,.029),.028);
    if(q.x<.48){
        room=vec3(.027,.008,.004)*(.51+.43*cos(26.*q.x));
        room+=vec3(.075,.025,.008)*exp(-7.*abs(timber.y))*valueNoise(q*6.);
        room=mix(room,vec3(.009,.003,.002),shelf);
        room=bowls(room,q-vec2(-.801,-.19),.023);
        room=bowls(room,(q-vec2(-1.6,-.19))*1.27,.029);
    }
    vec2 back=(ro.xy+(-2.5-ro.z)*slope-vec2(.691,1.07))*.462;
    // A second paper screen sits in shadow behind the raised paw.
    float panel=softBox(q-vec2(.734,.16),vec2(.241,.695),.039);
    room=mix(room,vec3(.016,.040,.046)*(.76+.33*cos(34.*q.x)),panel);
    room=lantern(room,(back-vec2(-.739,.50))*1.86,.055);
    vec2 front=(ro.xy+(-1.34-ro.z)*slope-vec2(.36,1.07))*.546;
    room=lantern(room,(front-vec2(-1.229,.181))*1.09,.021);
    return room;
}

// Soft-edged strip lights and black flags reflected in fired glaze and gold.
vec3 studio(vec3 r,float rough){
    float blur=rough*rough*1.7;
    vec3 env=simpleSky(r,SUN_DIR)*.18;
    vec2 pane=r.zy/max(.2,-r.x);
    float frame=max(abs(pane.x-.4)-.39,abs(pane.y-.77)-.485);
    float bars=min(abs(pane.x-.14),abs(pane.y-.57));
    float card=paint(frame,blur)*(1.-.82*paint(bars-.038,blur));
    env+=vec3(6.6,5.2,4.1)*card*smoothstep(.22,.57,-r.x);
    env+=vec3(5.8,8.6,12.)*paint(abs(r.z+.565)-.217,blur)*smoothstep(.29,.79,r.x)*smoothstep(-.42,.29,r.y);
    env+=vec3(1.25,.49,.18)*exp(-15.*abs(r.y+.42));
    env+=vec3(6.,1.,.12)*paint(length(r-vec3(-.65,.21,-.73))-.193,blur);
    env+=vec3(4.,2.,.85)*paint(length(r-vec3(.52,.75,.4))-.114,blur);
    return env;
}
vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float an = -.269 + .026*sin(.47*iTime);
    vec3 ro = vec3(5.92 * sin(an), 1.802, 5.92 * cos(an));
    vec3 ta = vec3(.035, 1.068, 0.0);
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec3 rd = cameraRay(cam, uv, FOCAL);

#if DEBUG_MODE == 1
    return debugDistance(map(vec3(uv.x * 1.6, uv.y * 1.6 + 0.9, 0.0)).x);   // slice at z = 0
#endif

    vec3 sky=setting(ro,rd);
    float lens=exp(-.288*dot(uv,uv));
    vec3 hit = raymarch(ro, rd, 0.1, 30.0, .75);
#if DEBUG_MODE == 4
    return debugHeat(hit.z / float(RAYMARCH_MAX_STEPS));
#endif
    if (hit.x < 0.0) {
#if DEBUG_MODE == 0
        return sky*lens;
#else
        return vec3(0.);
#endif
    }

    float t = hit.x;
    vec3 p = ro + rd * t;
    vec3 n = calcNormal(p, 0.0004 * t);
    vec3 v = -rd;
    vec3 albedo;
    float rough, metal;
    material(hit.y, p, t * 2.0 / (iResolution.y * FOCAL), albedo, rough, metal);

    float sha = softShadow(p + n * 0.002, SUN_DIR, 0.01, 8.0, 6.5);
    float ao = mix(.092,1.,calcAO(p,n,.236));
    ao*=.59+.41*calcAO(p,n,.49);
    if(hit.y==MAT_PLINTH && n.y>.5){
        float gap=length(vec2(abs(p.x)-.344,p.z-.404)*vec2(1.,.92))-.153;
        ao*=.15+.85*smoothstep(-.01,.14,min(gap,length(p.xz)-.465));
    }
    // Shallow orange peel in the clear coat, limited to the reflected image.
    vec3 local = floor(hit.y)==ARM ? armSpace(p) : p;
    if(hit.y==MAT_GOLD && length(pendant(p))<.24) local=pendant(p);
    float ripple=valueNoise(local*33.)-.5;
    if(hit.y==MAT_GOLD) ripple=.65*(valueNoise(vec2(local.x*18.,local.y*307.))-.5);
    if(hit.y==MAT_FLOOR) ripple=.26*(valueNoise(p.xz*vec2(4.,93.))-.5);
    vec3 refl = reflect(rd, normalize(n+vec3(.046,-.035,.026)*ripple));
    vec3 f0 = mix(vec3(0.04), albedo, metal);

    // Approximate a broad key by wrapping a little diffuse light around
    // the terminator. Keep the metallic highlights on the geometric normal.
    vec3 key = shadePBR(n, v, SUN_DIR, albedo, max(.245,rough), metal) * SUN_COLOR * sha;
    float porcelain=float(floor(hit.y)==MAT_GLAZE || hit.y==ARM || hit.y==PAWS);
    float wrap=exp(-4.*abs(dot(n,SUN_DIR)));
    key+=.104*albedo*(1.-metal)*SUN_COLOR*sha*wrap;
    // Light scattered under the clear coat is tinted by the fired clay.
    key+=porcelain*albedo*(1.-metal)*vec3(.29,.155,.071)*ao*
         (.36+.64*wrap)*max(0.,dot(v,n));
    vec3 fill = albedo * (1.0 - metal) * hemisphereLight(n, SKY_FILL, GROUND_FILL) * ao;
    vec3 spec = envBRDFApprox(f0, max(dot(n, v), 0.0), rough) * studio(refl,rough)
              * ao * (hit.y==SLEEVE || hit.y==COLLAR ? .14 : 1.);
    if(hit.y==MAT_FLOOR) spec*=.44;
    if(hit.y==SLEEVE || hit.y==COLLAR){
        // Grazing silk sheen, with a warm response from couched thread.
        spec+=ao*(.016+.072*pow(1.-clamp(dot(n,v),0.,1.),3.))*sqrt(albedo);
        spec+=metal*albedo*vec3(.43,.327,.2)*(.6+.4*ao);
    }
    if(floor(hit.y)==MAT_GLAZE){
        float leaf=valueNoise(p*135.);
        spec+=metal*albedo*vec3(.49,.36,.23)*(.47+.91*leaf)*ao;
    }
    vec3 bounceDir = normalize(vec3(-SUN_DIR.x, 0.0, -SUN_DIR.z));
    vec3 bounce = albedo * (1.0 - metal) * vec3(.093,.061,.033) * clamp(dot(n, bounceDir), 0.0, 1.0) * ao;

    // Approximate two short diffuse paths, sleeve to cheek and
    // lacquer to porcelain. Let the contact occlusion localize them.
    bounce+=albedo*(1.-metal)*(1.-ao)*(.25+.75*ao)*
        mix(vec3(.21,.049,.021),vec3(.026,.106,.092),smoothstep(.48,1.,p.y));
    fill += albedo * vec3(.152,.387,.501) * max(0.,dot(n, normalize(vec3(.8,.4,-1.)))) * ao * (1.-metal);
#if DEBUG_MODE == 2
    return debugNormal(n);
#elif DEBUG_MODE == 3
    return debugIdColor(floor(hit.y));
#elif DEBUG_MODE == 5
    return vec3(sha, ao, fract(hit.y) / 0.99);
#elif DEBUG_MODE == 6
    return vec3(luminance(key), luminance(fill + bounce), luminance(spec));
#endif

    vec3 col = key + fill + spec + bounce;
    if(hit.y==MAT_FLOOR){
        float streak=.21+.79*valueNoise(rot2(-.353)*p.xz*vec2(7.,33.));
        col+=streak*(vec3(.37,.049,.005)*exp(-3.4*abs(p.x+1.58-.18*p.z))+
                       vec3(.027,.061,.087)*exp(-3.*abs(p.x-1.57+.25*p.z)));
    }

    // Trace the nearest reflection in the lacquered counter. Its low
    // grazing angle catches the stepped plinth and the brass reveal.
    if(hit.y==MAT_FLOOR && p.z>0. && abs(p.x)<1.17){
        vec3 mirror=normalize(refl+vec3(.009,.041,.011)*ripple);
        vec3 secondary=raymarch(p+vec3(0,.008,0),mirror,.009,3.,.84);
        if(secondary.x>0.){
            vec3 tint=secondary.y==MAT_GOLD ? vec3(.297,.115,.021) : vec3(.052,.003,.001);
            col=mix(col,tint,.61*exp(-1.6*secondary.x));
        }
    }
    if(floor(hit.y)==MAT_GLAZE) col*=.48+.52*smoothstep(.207,.249,p.y);
    if(hit.y==MAT_FLOOR) col*=.26+.74*smoothstep(.0,.52,length(p.xz*vec2(1.,1.24))-.934);
    return mix(col, sky, distanceFog(max(t-7.,0.), 1.57)) * lens;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 acc = vec3(0.0);
    for (int i = 0; i < AA; i++) {
        vec3 c = render(fragCoord + (AA > 1 ? aaOffset(i) : vec2(0.0)));
#if DEBUG_MODE == 0
        c = tonemapAgX(c * EXPOSURE);   // tonemap per sample so bright edges antialias
#endif
        acc += c;
    }
    vec3 col = acc / float(AA);
#if DEBUG_MODE == 0
    col = linearToSrgb(col) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
