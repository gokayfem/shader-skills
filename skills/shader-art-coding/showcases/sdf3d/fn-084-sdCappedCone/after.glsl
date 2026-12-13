// Carmine / The solar ephemeris
// @render time=1.94
#define AA 3
const float tau=6.2831853;
vec3 tip,axis,U,V;
float phase;
const vec2 center=vec2(-.78,0.);
const float orbit=.48;
float focus(vec3 p){
    return .001+.019*smoothstep(.28,2.6,abs(p.z-tip.z));
}
vec3 localPoint(vec3 p){
    p-=tip;
    return vec3(dot(U,p),dot(axis,p),dot(V,p));
}
// Single sharpening cut through a rounded hexagon. The core ends in
// a small disk. Rounding is applied after the intersection.
float blade(vec3 q){
    return sdCappedCone(q-vec3(0,1.35,0),1.35,.028,.678);
}
float hexBody(vec3 q){
    return sdHexPrism(q.xzy,vec2(.417,8.))-.028;
}
float pencil(vec3 p){
    vec3 q=localPoint(p);
    return max(hexBody(q),min(blade(q),2.48-q.y))-.005;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.0003,0);
    return normalize(vec3(pencil(p+e.xyy)-pencil(p-e.xyy),pencil(p+e.yxy)-pencil(p-e.yxy),pencil(p+e.yyx)-pencil(p-e.yyx)));
}
float shade(vec3 p,vec3 l){
    float t=.001,s=1.;
    for(int i=0;i<56;i++){
        float d=pencil(p+t*l);
        s=min(s,3.3*d/t);
        t+=max(.0003,d*.7);
        if(s<.001||t>6.)break;
    }
    return clamp(s,0.,1.);
}
float line(float d,float w,float blur){
    return (1.-smoothstep(max(0.,w-blur),w+blur,abs(d)))*min(1.,1.6*w/blur);
}
// Blue cotton rag with a two-colour celestial chart
vec3 paper(vec3 p,vec3 l){
    vec2 u=p.xz-center;
    float r=length(u), a=atan(u.y,u.x+.000001);
    float blur=focus(p)+1.18/iResolution.y;
    float fibre=valueNoise(p.xz*vec2(90,166)+valueNoise(p.xz*33.)*2.);
    float fine=valueNoise(p.xz*218.);
    float tooth=mix(.5,.65*fibre+.35*fine,min(1.,.004/blur));
    float stain=valueNoise(p.xz*3.)+.45*valueNoise(p.xz*14.);
    vec3 c=vec3(.012,.039,.069)*(.47+.49*stain+.57*tooth);
    // Parallels, ecliptic, right ascension and minute divisions
    vec2 v=u-vec2(.12,-2.08);
    float R=length(v), A=atan(v.x,v.y+.00001);
    float grid=line(fract(R*2.4)-.5,.005,2.4*blur);
    grid+=line(sin(12.*A)*R/12.,.0018,blur);
    float rim=line(R-2.88,.005,blur)+line(R-3.02,.002,blur);
    float tick=mod(A*240./tau+.5,1.)-.5;
    float mark=1.-smoothstep(.04,.045,abs(mod(A*48./tau+.5,1.)-.5));
    rim+=line(tick*R*tau/240.,.003,blur)*(1.-smoothstep(.028,.028+blur,abs(R-2.925)-.024*mark));
    c+=vec3(.12,.24,.31)*grid*.42+vec3(.49,.30,.119)*rim;
    // Printed stars with varied ink coverage
    vec2 st=p.xz*3.4;
    vec2 id=floor(st);
    vec2 d=(fract(st)-.18-.64*hash22(id))/3.4;
    float w=hash12(id+14.);
    float radius=.003+.023*pow(w,8.);
    float star=line(length(d),radius,blur);
    if(w>.96)star+=line(min(abs(d.x),abs(d.y)),.003,blur)*line(length(d),.049,blur);
    c+=vec3(.86,.76,.53)*star;
    float rings=line(r-.57,.003,blur)+line(r-.605,.0016,blur);
    rings+=line(r-.24,.002,blur)+line(r-.205,.004,blur);
    float rays=sin(12.*a)*r/12.;
    rings+=line(rays,.004,blur)*line(r-.126,.052+.025*cos(12.*a),blur);
    c+=vec3(.85,.49,.155)*(rings+.84*line(r,.055,blur));
    c*=.65+.7*tooth;
    // Fresh wax burnishes the existing line, fading as the tool returns
    float age=fract((phase-a)/tau);
    float fresh=exp(-4.*age)+smoothstep(.985,1.,age)*(1.-exp(-4.));
    float dr=r-orbit+.003*sin(8.*a)+.002*sin(19.*a);
    float ink=line(dr,.014+.006*fresh+.008*sin(a*2.+1.),blur+.004);
    ink*=smoothstep(.17,.55,tooth+.11*fresh);
    c=mix(c,vec3(1.55,.114,.018)*(.65+tooth+fresh),ink);
    float dust=valueNoise(p.xz*124.);
    c+=vec3(1.,.085,.008)*smoothstep(.76,.95,dust)*exp(-abs(dr)*18.);
    float vis=shade(p,l);
    float light=exp(-.27*pow(abs(p.z+.44*p.x-.04),2.));
    return c*(vec3(.115,.17,.25)+vis*vec3(1.5,1.34,1.16)*light)*(1.-.94*exp(-9.*pencil(p)));
}
vec3 paint(vec3 p,vec3 rd,vec3 l){
    vec3 q=localPoint(p);
    vec3 n=normalAt(p);
    float a=atan(q.z,q.x+1.e-8);
    float grain=valueNoise(q*135.);
    // Longitudinal cedar fibres, cut across growth rings
    vec2 g=q.xz+vec2(.013,-.03)*q.y;
    float strata=length(g+vec2(.49,-.21))+.007*valueNoise(g*19.);
    float growth=valueNoise(vec2(strata*103.,q.y*1.7));
    float pores=valueNoise(g*184.+.8*valueNoise(q*12.));
    float tool=sin(214.*q.y+4.*a+2.*valueNoise(q*21.));
    vec3 c=mix(vec3(.32,.108,.025),vec3(1.24,.79,.41),growth*.55+pores*.45);
    c*=.78+.36*grain+.063*tool;
    float rough=.35, foil=0.;
    float edge=min(blade(q),2.48-q.y)-hexBody(q)+.006*(grain-.5);
    if(length(q.xz)<.151+.004*(grain-.5)){
        c=vec3(1.12,.044,.007)*(.44+grain+.11*tool);
        rough=.26;
    }else if(edge<.0){
        c=vec3(.78,.025,.005)*(.84+.24*grain);
        rough=.175;
        // Hot stamped double rule and lozenge on each facet
        float f=cos(3.*a)*.148;
        float gold=line(abs(q.y-2.34)-.061,.009,.003);
        gold+=line(abs(f)+abs(q.y-2.34)-.038,.008,.003);
        gold*=smoothstep(.08,.28,grain);
        c=mix(c,vec3(1.34,.68,.134),gold);
        foil=gold;
        rough-=.05*gold;
    }
    n=normalize(n+(vec3(grain,valueNoise(q*64.),valueNoise(q*43.))-.5)*rough*.14);
    vec3 refl=reflect(rd,n);
    float key=max(0.,dot(n,l));
    float rim=pow(max(0.,dot(n,normalize(vec3(-.2,.48,-1)))),3.);
    vec3 diffuse=c*(vec3(.16,.153,.165)+key*vec3(1.52,1.29,1.05)+rim*vec3(1.3,.7,.34));
    float strip=exp(-abs(refl.y-.78)/(rough*.85));
    float side=exp(-abs(refl.y+.57)/(rough*.42));
    vec3 spec=(vec3(1.,.92,.77)*strip+vec3(.32,.46,.61)*side)*(.048/rough);
    // A long softbox reflected across the rolled arris
    float bar=exp(-pow(abs(refl.y-.25)/(.045+.29*rough),2.));
    spec+=vec3(1.,.87,.69)*bar*.014/(rough*rough);
    spec+=foil*vec3(1.,.56,.11)*(.22+.7*abs(refl.y));
    return (diffuse+spec)*(.19+.81*smoothstep(0.,.24,p.y));
}
vec3 photo(vec2 uv){
    vec3 rd=normalize(vec3(0,-.77,-1));
    vec3 ro=vec3(0,.57,0)-rd*5.+1.21*vec3(uv.x,-rd.z*uv.y,rd.y*uv.y);
    vec3 l=normalize(vec3(-.69,1.,-.46));
    float end=-ro.y/rd.y,t=0.;
    for(int i=0;i<100;i++){
        vec3 p=ro+t*rd;
        float d=pencil(p);
        if(d<.00025)return paint(p,rd,l);
        t+=d;
        if(t>end)break;
    }
    return paper(ro+rd*end,l);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=tau*fract(iTime/3.);
    axis=normalize(vec3(.86,.55+.038*sin(phase),.05+.066*cos(phase)));
    U=normalize(cross(axis,vec3(0,0,1)));
    V=cross(U,axis);
    float roll=.23+.091*sin(phase+.7);
    U=U*cos(roll)+V*sin(roll);
    V=cross(U,axis);
    // Lowest point on the rim follows the pigment path even as the grip rolls.
    vec3 low=normalize(axis*axis.y-vec3(0,1,0));
    tip=vec3(center.x,.005,0)-.028*low+orbit*vec3(cos(phase),0,sin(phase));
    vec3 c=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        c+=tonemapAgXPunchy(photo(uv)*max(.18,1.38-.21*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
