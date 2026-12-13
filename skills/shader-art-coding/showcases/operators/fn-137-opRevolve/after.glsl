// LOW REGISTER | slow-motion excursion study
// @render time=0.33
#define DEBUG_MODE 0
#define AA 2
const float travel=.082;
float lift, lag;
float squareF(float x){return x*x;}
float band(float x,float w,float blur){return 1.-smoothstep(w-blur,w+blur,abs(x));}

// Fold the bolt circle into one octant, then cut a recessed hex socket.
vec2 boltXY(vec3 p){
    vec2 b=abs(p.xz);
    b=vec2(max(b.x,b.y),min(b.x,b.y));
    if(b.y>.41421356*b.x)b=vec2(b.x+b.y,b.y-b.x)*.70710678;
    return b-vec2(1.107,0);
}
vec2 map(vec3 p){
    vec2 q=opRevolve(p,0.);
    float r=q.x;
    vec2 hit=vec2(max(p.y,1.175-r),1.);
    if(r>.93){
        vec2 a=opRevolve(p,1.095);
        float frame=sdBox(a-vec2(0,.014),vec2(.096,.045))-.012;
        vec2 b=boltXY(p);
        float u=length(b);
        frame=max(frame,-sdBox(vec2(u,p.y-.08),vec2(.055,.032))+.002);
        frame=max(frame,.006-length(a-vec2(.076,.071)));
        if(frame<hit.x)hit=vec2(frame,2.);
        vec2 z=abs(b);
        float socket=max(z.y,dot(z,vec2(.8660254,.5)))-.026;
        float bolt=sdBox(vec2(u,p.y-.051),vec2(.042,.019));
        bolt=max(bolt,min(-socket,p.y-.047))-.007;
        if(bolt<hit.x)hit=vec2(bolt,6.);
        float lip=min(sdSegment(a,vec2(.084,.069),vec2(.096,.069))-.0055,
                      sdSegment(a,vec2(-.094,.07),vec2(-.071,.07))-.0055);
        if(lip<hit.x)hit=vec2(lip,5.);
    }
    // Outer bead anchored at r=1. Inner bead follows the cone at r=.76.
    vec2 s=opRevolve(p,.88);
    float blend=clamp(.5-s.x/.24,0.,1.);
    s.y-=.045+lift*blend+lag*4.*blend*(1.-blend);
    float roll=max(length(s)-.12,-s.y)-.009;
    roll=min(roll,sdBox(q-vec2(.991,.042),vec2(.01,.03))-.005);
    if(roll<hit.x) hit=vec2(roll,3.);
    vec2 m=q-vec2(0,lift);
    float cone=sdSegment(m+vec2(0.,.022*sin(5.984*clamp(r-.235,0.,.525))),vec2(.235,-.24),vec2(.76,.045))-.012;
    if(cone<hit.x)hit=vec2(cone,4.);
    float collar=min(sdSegment(m,vec2(.234,-.4),vec2(.234,-.222))-.012,
                     length(m-vec2(.255,-.217))-.016);
    collar=min(collar,length(m-vec2(.748,.05))-.014);
    if(collar<hit.x)hit=vec2(collar,3.);
    // Rounded ogive and a shallow shoulder on the fixed pole piece.
    float plug=length(vec2(sqrt(r*r+.0025)+.217,max(q.y+.115,0.)))-.44;
    plug=max(plug,.009-length(q-vec2(.22,-.125)));
    if(plug<hit.x)hit=vec2(plug,5.);
    return hit;
}

float shadeRay(vec3 p,vec3 l){
    float t=.005,b=1.;
    for(int i=0;i<38;i++){
        float d=map(p+t*l).x;
        b=min(b,4.2*d/t);
        t+=clamp(d*.84,.004,.22);
        if(b<.005||t>.98)break;
    }
    return smoothstep(0.,1.,b);
}
float powerSpot(vec3 r,vec3 dir,float k){
    return pow(max(0.,dot(r,normalize(dir))),k);
}
// A pair of strip lights, a white overhead card and the amber cone below.
vec3 studio(vec3 r,float rough){
    float w=.055+rough;
    vec3 c=vec3(.036,.046,.065)*(.6+.45*r.y);
    c+=vec3(1.,.85,.66)*band(r.x+.69,.118,w)*smoothstep(-.15,.55,r.y)*3.6;
    c+=vec3(.55,.77,1.)*band(r.x-.82,.067,w)*smoothstep(-.2,.28,r.y)*2.7;
    c+=vec3(1.,.97,.9)*band(r.z+.88,.097,w)*smoothstep(-.26,.3,r.y)*2.2;
    return c;
}
vec3 veneer(vec2 x){
    vec2 u=mat2(.81,.586,-.586,.81)*x;
    u.y+=.065*valueNoise(u*vec2(1.5,2.4))+.009*valueNoise(u*vec2(2,9));
    float g=valueNoise(u*vec2(1.4,28.));
    float line=valueNoise(u*vec2(12,195));
    float pore=valueNoise(u*vec2(57,205));
    float ring=sin(89.*u.y+g*3.+valueNoise(u*6.));
    return vec3(.061,.032,.019)*(.32+g*.37+line*.41+.12*ring+.47*valueNoise(u*3.))
            *(1.-.54*smoothstep(.62,.94,pore));
}
vec3 photo(vec2 uv){
    vec3 ro=vec3(0,2.82,4.3);
    vec3 f=normalize(-ro),right=vec3(1,0,0);
    uv=mat2(.96377,-.26673,.26673,.96377)*uv;
    vec3 rd=normalize(f*5.92+uv.x*right+(uv.y-.112)*cross(right,f));
    float t=2.65;
    vec2 h;
    for(int i=0;i<144;i++){
        h=map(ro+rd*t);
        if(h.x<.00018 || t>11.)break;
        t+=h.x*.79;
    }
    if(t>11.||h.x>.001)return vec3(.0005);
    vec3 p=ro+t*rd,n=calcNormal(p,.00055);
    float rad=length(p.xz);
    vec3 L=normalize(vec3(-.78,1.,-.87)),r=reflect(rd,n);
    float sh=shadeRay(p+.0016*n,L);
    float ao=clamp(.44*map(p+n*.028).x/.028+.56*map(p+n*.135).x/.135,.045,1.);
    float grain=valueNoise(p.xz*258.);
    float brush=valueNoise(vec2(415.*rad,9.*p.x+5.*p.z));
    float fres=pow(1.-clamp(-dot(rd,n),0.,1.),4.);
    vec3 albedo=vec3(.018);
    vec3 spec=vec3(.025);
    float rough=.23;
    if(h.y==1.){
        albedo=veneer(p.xz);
        spec=vec3(.003);
        ao*=smoothstep(1.192,1.23,rad);
    }else if(h.y==2.){
        albedo=vec3(.018,.022,.028)*(.54+.76*brush);
        spec=vec3(.06,.076,.091)*(.42+.84*brush)*(.8+.36*grain);
        rough=.16;
    }else if(h.y==3.){
        albedo=vec3(.013,.015,.019)*(.66+.64*grain);
        spec=vec3(.018+.009*grain);
        rough=.29;
    }else if(h.y==4.){
        vec2 a=mat2(.94,-.341,.341,.94)*p.xz;
        a+=.0018*valueNoise(a*32.);
        float filterW=smoothstep(380.,820.,iResolution.y);
        vec2 thread=sin(183.*a);
        float weave=thread.x*thread.y;
        // Alternating warp and weft, with darker resin in the gaps.
        vec2 yarn=abs(thread);
        float ridge=mix(yarn.x,yarn.y,smoothstep(-.3,.3,weave));
        float fiber=mix(1.,.33+.74*ridge+.31*weave,filterW);
        albedo=vec3(.76,.304,.026)*(.63+.32*grain)*fiber;
        spec=vec3(.085,.053,.02)*fiber*fiber;
        rough=.32;
    }else{
        float lathe=valueNoise(vec2(rad*562.+p.y*351.,p.x*13.));
        spec=vec3(.54,.59,.65)*(.67+.52*lathe);
        albedo=vec3(.009);
        rough=.046;
        if(rad<.4){
            spec*=vec3(1.48,.76,.34);
            rough=.022;
        }
        if(h.y==6.){
            float head=length(boltXY(p));
            spec*= (.54+.41*grain)*(.12+.88*smoothstep(.018,.027,head));
        }
    }
    vec3 diffuse=vec3(1.,.84,.68)*2.5*sh*max(dot(n,L),0.);
    diffuse+=vec3(.19,.27,.41)*(.68+.32*n.y)*ao;
    vec3 env=studio(r,rough);
    if(rad<.4 && h.y==5.){
        // Approximate the moving cone in the curved metal reflection.
        float slope=.543;
        // Only advance along the reflected ray. A ray that clears
        // the mouth of the driver sees the studio instead.
        vec3 bounce=p;
        for(int j=0;j<7;j++){
            float radius=length(bounce.xz);
            float y=lift-.23+slope*(radius-.235)-.022*sin(5.984*clamp(radius-.235,0.,.525));
            bounce+=r*clamp((bounce.y-y)/max(.22,.64-r.y),0.,.3);
        }
        float radius=length(bounce.xz);
        float lit=.5+.5*dot(normalize(bounce.xz+vec2(.0001)),vec2(.75,.66));
        vec3 amber=vec3(.51,.32,.095)*(.08+lit*.94)*smoothstep(.237,.325,radius);
        float visible=(1.-smoothstep(.68,.8,radius))*(1.-smoothstep(.04,.12,bounce.y-lift));
        env=mix(env,amber,visible);
        env+=vec3(.23,.24,.25)*band(r.z-.8,.095,.16);
        env+=vec3(1.8,1.44,1.19)*powerSpot(r,vec3(.28,.56,.87),11.);
        env+=vec3(.46,.54,.65)*band(r.x+.39,.044,.084)*smoothstep(-.5,.25,r.y);
    }
    float shaft=.22+.78*exp(-squareF((p.x-.52*p.z-.14)*1.32));
    if(h.y==1.)shaft*=.48+.52*smoothstep(-1.6,.9,-p.z);
    if(h.y==4.)diffuse+=vec3(.19,.064,.007)*(1.-sh);
    if(h.y==2. || h.y==6.){
        // Anodized flange catches the broad window across its tool marks.
        float glint=powerSpot(r,vec3(-.13,.45,-.89),35.);
        env+=vec3(1.73,1.84,2.02)*glint;
    }
    vec3 c=albedo*diffuse*shaft*sqrt(ao)+env*(spec+fres*.09)*ao*mix(.31,1.,sh)*(.58+.42*shaft);
    c+=vec3(.58,.76,1.)*powerSpot(r,vec3(.82,.5,-.6),14.)*ao*(spec+fres*.11);
    if(h.y==1.)c+=vec3(.033,.049,.069)*pow(max(0.,dot(r,normalize(vec3(-.26,.55,-.87)))),36.)*sh*(.64+.36*grain);
    if(h.y==5. && rad<.4)c*=smoothstep(-.137,-.072,p.y);
    c*=exp(-.39*dot(uv,uv));
    if(DEBUG_MODE==2)return .5+.5*n;
    if(DEBUG_MODE==3)return fract(h.y*vec3(.31,.52,.73));
    if(DEBUG_MODE==6)return vec3(sh,ao,0.);
    return tonemapAgXPunchy(c*1.34);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float phase=6.2831853*fract(iTime/3.);
    lift=travel*(.69*sin(phase*2.)+.31*sin(phase*3.+.42));
    lag=-.007*cos(phase*2.)-.0047*cos(phase*3.+.42);
    vec3 color=vec3(0.);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 sub=(vec2(i,j)+.5)/float(AA)-.5;
        color+=photo((2.*(fragCoord+sub)-iResolution.xy)/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(color/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
