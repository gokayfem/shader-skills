// Resonance | HB on ivory engineering stock
// @render time=1.2
#define DEBUG_MODE 0
const float cycle = 6.283185307;
const float period = 2.4;     // advance per three seconds
const float H = 1.56, R = .414;
const float bevel = .024;
const float core = .108;
vec3 axis,tip;
float travel;

vec3 localP(vec3 p){
    p-=tip;
    return vec3(dot(p,vec3(-axis.y,axis.x,0)),dot(p,axis),p.z);
}
// Intersect the sharpener's cut with a rounded hexagonal blank.
// The barrel continues past the base, with clearance around all six corners.
float pencil(vec3 p){
    vec3 q=localP(p);
    float taper=sdCone(vec3(q.x,H-q.y,q.z),H,R);
    float barrel=sdHexPrism(q.zxy,vec2(.321,8.));
    float continuation=max(H-.08-q.y,length(q.xz)-.38);
    return max(barrel,min(taper,continuation))-bevel;
}
vec3 normalP(vec3 p){
    vec2 e=vec2(.0012,0);
    return normalize(vec3(pencil(p+e.xyy)-pencil(p-e.xyy),
                          pencil(p+e.yxy)-pencil(p-e.yxy),
                          pencil(p+e.yyx)-pencil(p-e.yyx)));
}
float shadowP(vec3 p,vec3 l){
    float s=1.,t=.002;
    for(int i=0;i<38;i++){
        float d=pencil(p+t*l);
        s=min(s,3.4*d/t);
        t+=max(.002,d);
        if(t>4. || d<.0001) break;
    }
    return smoothstep(0.,1.,s);
}
float track(float x){
    float a=cycle*x/period;
    return .285*sin(a)+.113*sin(2.*a+.45)+.038*sin(3.*a);
}
// Paper coordinates wrap only along the direction of feed.
float stock(vec2 p,vec2 f){
    p.x=mod(p.x,period);
    return mix(valueNoise(p*f),valueNoise((p-vec2(period,0))*f),smoothstep(.0,period,p.x));
}
float band(float d,float w,float blur){
    return 1.-smoothstep(w-blur,w+blur,abs(d));
}
vec3 sheet(vec3 p,vec3 l){
    vec2 st=p.xz+vec2(travel,0);
    float blur=.0025+.011*pow(min(2.,abs(p.z-tip.z)),2.);
    float grain=stock(st,vec2(221,164));
    float fibre=stock(st+vec2(0,st.y*.21),vec2(48,109));
    float tooth=mix(.5,.6*grain+.4*fibre,.003/blur);
    vec3 c=vec3(.85,.755,.57)*(.53+.83*tooth+.09*stock(st,vec2(6.)));
    // Printed ruling and compass construction, seen through the focus falloff.
    vec2 grid=abs(mod(st+.1,.2)-.1);
    vec2 center=vec2(mod(st.x+.55,period)-1.2,st.y);
    float radius=length(center);
    float rule=band(min(grid.x,grid.y),.0016,blur)*.0025/blur;
    float arc=band(radius-.67,.003,blur)*.003/blur;
    float dash=band(st.y,.004,blur)*smoothstep(.38,.52,fract(st.x*10.));
    c*=1.-vec3(.62,.31,.14)*min(.85,rule+.88*arc+dash*.6);
    // Soft graphite rides the high fibres. Loose crumbs stay behind the point.
    float delta=st.y-track(st.x);
    float slope=(track(st.x+.003)-track(st.x-.003))/.006;
    float dist=abs(delta)*inversesqrt(1.+slope*slope);
    float past=1.-smoothstep(-.009,.01,p.x-tip.x);
    float width=.013+.012*tooth+.003*sin(st.x*cycle*6./period);
    float mark=band(dist,width,blur+.004);
    float dust=smoothstep(.82,.97,grain)*exp(-15.*dist);
    float smear=.35*exp(-36.*dist)*fibre;
    float ink=clamp(mark*(.63+.64*tooth)+smear+dust,0.,1.)*past;
    c=mix(c,vec3(.013,.017,.022)+.12*(1.-grain)*(1.-grain),ink);
    float sh=shadowP(p,l);
    float ao=1.-.94*exp(-7.*max(.0,pencil(p)));
    float window=.31+.69*smoothstep(-1.65,-.12,p.z-.48*p.x);
    return c*(vec3(.18,.22,.28)*ao+sh*vec3(1.26,1.14,.94)*window);
}
float boxMark(vec2 p,vec2 r){
    vec2 d=abs(p)-r;
    return max(d.x,d.y);
}
// Foil stamp in face coordinates. Two bowls share the vertical stem of B.
float stamp(vec2 uv){
    vec2 v=uv+vec2(.09,0);
    float h=min(boxMark(vec2(abs(v.x)-.048,v.y),vec2(.012,.09)),
                boxMark(v,vec2(.05,.012)));
    v=uv-vec2(.022,0);
    float b=boxMark(v,vec2(.012,.09));
    v.y=abs(v.y)-.042;
    v.x-=.054;
    b=min(b,abs(length(vec2(max(v.x,0.),v.y))-.036)-.012);
    b=max(b,-v.x-.066);
    return min(min(h,b),abs(length(uv*vec2(.66,1.))-.144)-.005);
}
vec3 finishP(vec3 p,vec3 n,vec3 view,vec3 l){
    vec3 q=localP(p);
    float rad=length(q.xz);
    vec2 face=vec2(q.y-1.816,dot(q.xz,vec2(.8660254,-.5)));
    float a=atan(q.z,q.x+.000001);
    vec3 g=q*vec3(130.,6.,115.);
    float broad=valueNoise(g*.37);
    float grain=valueNoise(g+2.*broad);
    float pores=valueNoise(g*2.3);
    float scratch=valueNoise(vec2(q.y*126.,a*2.));
    float paint=sdHexPrism(q.zxy,vec2(.321,8.))-.017+.004*(grain-.5)+.002*(pores-.5);
    bool lead=rad<core+.003*(grain-.5);
    bool enamel=paint>0.;
    float foil=1.-smoothstep(-.002,.002,stamp(face));
    float trim=band(abs(face.y)-.168,.003,.002)*smoothstep(.32,.34,dot(q.xz,vec2(.5,.8660254)));
    foil=max(foil,trim)*smoothstep(.09,.34,pores);
    // Longitudinal cedar cells and transverse blade striations.
    vec3 wood=mix(vec3(.23,.075,.026),vec3(.97,.63,.34),
                  clamp(.23*broad+.54*grain+.22*pores+.18*scratch,0.,1.));
    wood*=1.-.36*smoothstep(.68,.88,grain);
    vec3 c=wood;
    vec3 spec=vec3(.048);
    float rough=.33;
    if(lead){
        c=vec3(.021,.022,.026)*(.45+grain);
        rough=.19;
        spec=vec3(.36,.4,.45)*(.53+.43*pores);
    }else if(enamel){
        c=mix(vec3(.003,.045,.052),vec3(.009,.145,.136),.4*grain+.6*broad);
        c=mix(c,vec3(.45,.22,.046),foil);
        rough=.125;
        spec=mix(vec3(.088),vec3(.95,.58,.19),foil);
    }
    vec3 tangent=normalize(cross(axis,n)+vec3(.00001));
    vec3 cut=tangent*(grain-.5)+axis*(scratch-.5);
    vec3 polish=tangent*(pores-.5)+axis*(broad-.5);
    n=normalize(n+(enamel?.014*polish:lead?.082*cut:.094*cut));
    vec3 refl=reflect(-view,n);
    float key=max(0.,dot(n,l));
    float bounce=max(0.,-n.y);
    float edge=pow(1.-clamp(dot(n,view),0.,1.),4.);
    // Reflected strip lights, flag and the warm desk under the barrel.
    float strip=band(refl.y-.69+.36*p.x,.075,rough);
    float rim=band(refl.y-.93,.05,rough);
    float panel=smoothstep(.15,.94,refl.z+.31*refl.x);
    vec3 env=vec3(.74,.91,1.)*(strip*2.9+rim*3.3+.13*panel)
             +vec3(.43,.35,.23)*max(0.,-refl.y);
    if(lead)env+=vec3(.83,.92,1.)*1.8*band(refl.y-.39,.081,.18);
    env+=vec3(1.,.79,.52)*4.*pow(max(0.,dot(refl,l)),18.);
    vec3 lit=c*(vec3(.14,.18,.23)+vec3(1.74,1.48,1.22)*key+vec3(.69,.43,.21)*bounce);
    lit+=env*(spec+edge*.25)*(enamel?1.:lead?.75:.44);
    lit+=foil*vec3(.71,.36,.08)*(.44+.48*grain);
    if(DEBUG_MODE==2)return .5+.5*n;
    if(DEBUG_MODE==3)return lead?vec3(.08):enamel?vec3(.1,.4,.5):vec3(.8,.4,.2);
    return lit*(1.-.85*exp(-21.*max(p.y,0.)));
}
vec3 photo(vec2 uv){
    vec3 view=vec3(0,.48,.8772685);
    vec3 p=vec3(uv.x,.38+view.z*uv.y,-view.y*uv.y)+view*3.;
    float t=p.y/view.y;
    float a=0.;
    for(int i=0;i<88;i++){
        float d=pencil(p-view*a);
        if(d<.00018||a>=t)break;
        a+=d;
    }
    vec3 l=normalize(vec3(-.88,1.,-.28));
    if(a>=t)return sheet(p-view*t,l);
    p-=view*a;
    return finishP(p,normalP(p),view,l);
}
void mainImage(out vec4 color,in vec2 fragCoord){
    float phase=fract(iTime/3.);
    travel=period*phase;
    axis=normalize(vec3(.81,.586+.043*sin(cycle*phase),0));
    tip=vec3(-.58,bevel,track(travel-.58));
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(.75,.25);
        if(i==1)offset=vec2(-.25,.75);
        if(i>=2)offset=i==2?vec2(-.75,-.25):vec2(.25,-.75);
        offset/=iResolution.y;
        col+=.25*tonemapAgXPunchy(photo(uv+offset)*(1.-.105*dot(uv,uv)));
    }
    color=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
