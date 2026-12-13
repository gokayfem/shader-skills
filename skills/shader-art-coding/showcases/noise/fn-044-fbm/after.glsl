// Low water • a basalt cove
// @render time=0.45
const float RUNUP=.107;
const float PERIOD=6.283185307;
float bell(float x){return exp(-x*x);}
float sat01(float x){return clamp(x,0.,1.);}
mat2 turn2(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}

// Eroded ridge and detached blocks, in metres scaled to frame height.
float block(vec2 p,vec2 center,vec2 span){
    vec2 q=abs(turn2(.58)*(p-center)/span);
    return (1.-max(max(q.x,q.y),.77*(q.x+q.y)))*span.y;
}
float reef(vec2 p){
    float h=max(block(p,vec2(-1.04,.045),vec2(.42,.235)),
                block(p,vec2(-.81,.24),vec2(.24,.153)));
    h=max(h,block(p,vec2(-1.43,-.21),vec2(.16,.111)));
    h=max(h,block(p,vec2(-.53,.29),vec2(.089,.075)));
    h=max(h,block(p,vec2(1.52,.64),vec2(.38,.158)));
    h=max(h,block(p,vec2(1.24,.62),vec2(.13,.081)));
    if(h<-.24)return h;
    vec2 s=turn2(.35)*p;
    float mass=fbm(s*vec2(6.,10.),6);
    float fault=abs(fbm(s*vec2(14.,5.)+3.,4));
    return h*.74+.164*mass-.085*fault-.036*bell(fault/.043)+.023*fbm(p*67.,2);
}
float naturalShadow(vec2 p,float h){
    float vis=1.;
    float r=.005;
    for(int i=0;i<13;i++){
        float slope=(reef(p+vec2(-.82,.57)*r)-h)/r;
        vis=min(vis,smoothstep(-.24,.21,.68-slope));
        r*=1.44;
    }
    return vis;
}
// Water in shoaling coordinates. Each crest fades as it spends itself.
float sea(vec2 q,float t){
    vec2 w=vec2(cos(t),sin(t));
    float a=q.y*8.6+t;
    return .025*sin(a)+.007*sin(2.*a+.7)+.010*fbm(q*vec2(7.,15.)+.42*w,4)
           +.003*fbm(q*vec2(28.,52.)+.32*w.yx,3);
}
// Local space along the keel. Negative x points to the bow.
float hull(vec2 q){
    float side=.101*(1.-.44*q.x*q.x-.51*pow(max(0.,-q.x),3.));
    return max(abs(q.y)-side,max(-q.x-1.,q.x-1.)*.28);
}
float strip(float x,float width,float aa){return 1.-smoothstep(width-aa,width+aa,abs(x));}
vec3 shoreBoat(vec3 sand,vec2 p,float aa){
    vec2 center=vec2(.835,-.51);
    vec2 v=turn2(.63)*(p-center);
    // Alternating heel and forefoot impressions on a curved path up the beach.
    float path=p.x-center.x-.274;
    float stepID=floor(path/.079+.5);
    float shift=hash12(vec2(stepID,9.));
    vec2 foot=vec2(path-stepID*.079,p.y+.666-.061*sin(path*5.)+.016*cos(stepID*3.14159));
    foot=turn2(-.35*cos(path*5.)+.29*(shift-.5))*foot;
    float toe=length((foot-vec2(.006,0.))*vec2(.73,1.));
    float heel=length(foot+vec2(.009,0.));
    float mark=min(toe-.008,heel-.006);
    if(stepID>=0.)sand*=1.-.38*(1.-smoothstep(-.003,.003,mark))+.19*bell((mark-.003)/.003);

    // Stern painter pulled up to a short wooden peg.
    vec2 line=v-vec2(.25,0.);
    float rope=line.y-.26*line.x+.024*sin(12.3*line.x);
    if(line.x>0. && line.x<.257){
        sand*=1.-.53*strip(rope+.004,.002,.0025);
        sand=mix(sand,vec3(.75,.55,.32),strip(rope,.0016,aa));
    }
    vec2 peg=line-vec2(.254,.066);
    sand*=1.-.66*strip(length(peg-vec2(.017,0.) )*.65,.009,.005);
    sand=mix(sand,vec3(.19,.082,.032),strip(length(peg),.009,aa));

    if(abs(v.y)>.19 || abs(v.x)>.43)return sand;
    vec2 q=v/vec2(.293,1.);
    float rim=hull(q);
    // Sun from upper left, nearly along the keel.
    float shade=hull((v-vec2(.069,.001))/vec2(.282,.94));
    sand*=mix(vec3(.21,.29,.42),vec3(1.),smoothstep(-.008,.012,shade));
    sand*=.31+.69*smoothstep(-.012,.024,rim);
    if(rim>aa)return sand;

    float wood=fbm(v*vec2(14.,142.),2);
    float plank=abs(fract(v.y*52.+.5)-.5);
    float rib=abs(fract(v.x*16.+.5)-.5);
    float seat=abs(v.x+.012)-.101;
    vec3 timber=vec3(.63,.277,.092)*(.93+.42*wood);
    vec3 inside=timber*(.7+.3*smoothstep(.02,.14,plank));
    inside*=.33+.67*smoothstep(.012,.065,-rim);
    inside*=.24+.76*(1.-smoothstep(-.03,-.006,hull(q-vec2(.20,.005))));
    inside*=.4+.6*smoothstep(.015,.027,abs(abs(v.x-.019)-.101));
    inside=mix(inside,inside*1.55,strip(rib,.038,aa*16.));
    // One blue canvas bundle, two ash thwarts and a triangular foredeck.
    float bag=length((v-vec2(.181,.007))*vec2(1.45,1.));
    inside*=.36+.64*smoothstep(.041,.054,bag);
    inside=mix(inside,vec3(.022,.104,.17)*(.57+.48*bell((bag-.024)/.018)+wood*.4),strip(bag,.04,aa));
    vec3 ash=vec3(1.,.66,.31)*(.89+.32*fbm(v*vec2(101.,11.),2));
    inside=mix(inside,ash*(.58+.42*smoothstep(.0,.01,-rim-.016)),strip(seat,.018,aa));
    float bolt=length(vec2(seat,abs(v.y)-.056));
    inside=mix(inside,vec3(.09,.052,.016),strip(bolt,.0037,aa));
    // Oars laid across both seats, tips nested in the bow.
    for(int i=0;i<2;i++){
        vec2 oar=turn2(.04+.055*float(i))*(v-vec2(0.,.029*float(i)-.009));
        float blade=1.-smoothstep(-.139,-.078,oar.x);
        float radius=.0043+.008*blade;
        float ends=abs(oar.x+.014)-.18;
        float mask=max(ends,abs(oar.y)-radius);
        float castDist=max(abs(oar.x-.002)-.18,abs(oar.y+.003)-radius);
        inside*=.35+.65*smoothstep(-.003,.006,castDist);
        vec3 shaft=mix(vec3(.97,.43,.096),vec3(.045,.125,.15),blade);
        shaft*=.66+.57*bell((oar.y-.002)/.003);
        if(abs(oar.x+.154)<.005)shaft=vec3(1.33,.88,.42);
        inside=mix(inside,shaft,1.-smoothstep(-aa,aa,mask));
    }
    float deck=max(-q.x-.66,q.x-.83);
    inside=mix(inside,timber*1.5,smoothstep(-.005,.005,deck));
    // Painted strake with rolled ivory gunwale and a narrow shaded inner lip.
    vec3 paint=vec3(1.34,.041,.009)*(.84+.19*wood+.33*sign(v.y));
    paint*=.77+.23*bell((rim+.009)/.003);
    paint+=vec3(.52,.19,.057)*bell((rim+.006)/.003);
    paint=mix(paint,vec3(1.74,1.41,.97),strip(rim+.003,.0026,aa));
    paint*=.44+.56*smoothstep(-.017,-.011,rim);
    inside=mix(inside,paint,smoothstep(-.018-aa,-.018+aa,rim));
    return mix(inside,sand,smoothstep(-aa,aa,rim));
}

vec3 cove(vec2 p,float t){
    vec2 w=vec2(cos(t),sin(t));
    float h=reef(p);
    float shadow=naturalShadow(p,max(h,0.));
    float grain=fbm(p*135.,2);
    float stone=fbm(p*21.,4);
    if(h>0.){
        float dx=reef(p+vec2(.003,0.))-h;
        float dy=reef(p+vec2(0.,.003))-h;
        vec3 normal=normalize(vec3(-dx,-dy,.004));
        float light=max(0.,dot(normal,vec3(-.68,.47,.56)));
        vec3 basalt=mix(vec3(.025,.022,.019),vec3(.24,.133,.066),smoothstep(-.24,.55,stone+.3*grain+.6*h));
        vec3 sun=vec3(2.6,1.96,1.36)*light*shadow;
        vec3 sky=vec3(.32,.53,.81)*(.28+.72*normal.z);
        float glint=pow(max(0.,dot(normal,vec3(-.385,.267,.883))),23.);
        return (basalt*(sun+sky)+.31*shadow*glint)*(.52+.48*smoothstep(0.,.038,h));
    }
    float beach=fbm(p*1.7,6);
    float d=p.y-.41*p.x+.31+.17*beach+.014*stone;
    float wet=.5+.5*smoothstep(.14,.37,-d+.04*stone);
    float swash=RUNUP*cos(t+p.x*1.3+.6*beach);
    vec2 whirl=vec2(fbm(4.*p+.19*w,5),fbm(4.*p-2.+.19*w,5));
    vec2 q=p+.085*whirl;
    float edge=d+swash+.043*fbm(q*13.+.16*w,4);
    float deposit=fbm(vec2(p.x*3.,d*32.),4);
    vec3 sand=mix(vec3(.31,.144,.06),vec3(.98,.64,.33),.66+.41*beach+.3*deposit+.24*grain);
    // Heavy mineral seams and scattered dark grains at the high tide line.
    float drift=bell((d+.27+.026*deposit)/.036);
    float grit=smoothstep(.35,.64,grain-.33*stone);
    sand*=wet*wet*(1.-.72*grit*(.23+.77*drift)-.13*drift);
    sand+=vec3(.07,.109,.143)*(1.-wet)*1.8;
    float contact=exp(32.*h);
    float cover=smoothstep(-.004,.004,edge);
    vec3 light=mix(vec3(.26,.35,.48),vec3(1.27,1.,.79),shadow);
    sand*=light*(1.-.7*contact)*(1.-.51*bell((edge+.007)/.009));
    if(cover<=0.)return shoreBoat(sand,p,1./iResolution.y);
    vec2 u=vec2(p.x,d-.06*beach+.038*whirl.x);
    float height=sea(u,t);
    vec2 slope=vec2(sea(u+vec2(.004,0.),t),sea(u+vec2(0.,.004),t))-height;
    slope=vec2(slope.x-.41*slope.y,slope.y)/.004;
    float depth=max(0.,d+.13+height*2.+.19*stone-.29*contact);
    vec3 water=mix(vec3(.001,.041,.073),vec3(.018,.49,.39),exp(-2.8*depth));
    water*=1.+.29*stone+.27*whirl.y+.27*slope.y;
    water=mix(sand*.55+vec3(0.,.087,.094),water,smoothstep(0.,.38,edge));
    water*=1.-.77*smoothstep(-.22,.01,h);
    float spec=bell(length(slope-vec2(.31,-.21))/.131);
    water+=vec3(1.27,1.03,.77)*spec*(.058+.81*bell((p.x+.42)/.58));
    water+=vec3(.018,.038,.055)*(.6+slope.y);
    float wave=8.6*u.y+t+.69*whirl.y;
    float breaker=bell((sin((wave-.62)*.5))/.45)*smoothstep(.14,.43,d)*(1.-smoothstep(.79,1.31,d));
    vec2 flow=q+vec2(.025*w.y,.72*swash);
    float strand=fbm(flow*8.,6);
    float lace=fbm(flow*29.+.08*w,4);
    float froth=fbm(flow*93.,2);
    float wash=.39*bell(edge/.155)+.21*bell(edge/.43)+.34*bell(edge/.019);
    float density=wash+breaker*.68+.68*exp(h*16.)+.61*strand+.36*lace+.24*froth;
    float foam=smoothstep(.39,.65,density);
    vec3 white=vec3(1.85,2.11,2.27)*(.84+.31*froth+.32*lace+.27*slope.y);
    water=mix(water,white*.48,smoothstep(.29,.58,density)*.54);
    water=mix(water,white,foam);
    return mix(sand,water*light*(1.-.58*contact),cover);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(fragCoord*2.-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=turn2(.46)*(vec2(i%2,i/2)-.5);
        c+=.25*cove(p+offset/iResolution.y,PERIOD*fract(iTime/3.));
    }
    c*=1.12-.112*dot(p,p);
    fragColor=vec4(linearToSrgb(tonemapAgX(max(c,vec3(0.))))+ditherTPDF(fragCoord,0),1.);
}
