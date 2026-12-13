// Vigil — repoussé oil lamp, blue hour
// @render time=0.5
#define DEBUG_MODE 0
const float span=.72, countSteps=6., pitch=span/countSteps;
const float turn=6.283185307;
float phase, wind, power;

float easeCorner(float d,float w){
    float k=max(w-abs(d),0.);
    return k*k/(4.*w);
}
vec2 map(vec3 p){
    vec2 q=vec2(length(p.xz),p.y);
    float a=q.x-.305, b=q.y-.13;
    float foot=opStairsUnion(a,b,span,countSteps);
    // Round both folds of the triangular wave, leaving each flat intact.
    float fold=abs(mod(b-span-a+pitch,2.*pitch)-pitch);
    foot+=easeCorner(fold,.026)-easeCorner(pitch-fold,.013);
    foot=max(foot,max(q.x-1.04,max(.016-q.y,q.y-.86)))-.009;
    foot=min(foot,length(q-vec2(1.037,.035))-.035);
    foot=min(foot,length(q-vec2(1.04,.115))-.024);
    float cup=sdSegment(q,vec2(.22,.825),vec2(.515,1.01))-.029;
    cup=min(cup,length(q-vec2(.519,1.012))-.038);
    cup=min(cup,length(q-vec2(.454,.958))-.023);
    cup=min(cup,length(q-vec2(.319,.801))-.039);
    vec2 res=vec2(min(cup,foot),1.);
    // Match the underside of the oil to the turned cone.
    float oil=max(.85-q.y,max(.847+.627*max(0.,q.x-.22)-q.y,q.y-.999));
    if(oil<res.x) res=vec2(oil,2.);
    float wick=sdSegment(q,vec2(0,.98),vec2(0,1.066))-.017;
    if(wick<res.x) res=vec2(wick,3.);
    return res;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.0018,0);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
}

float bell(float x){return exp(-x*x);}
vec3 fire(vec3 p,vec3 ray){
    if(ray.z>-.01)return vec3(0);
    vec3 q=p-ray*p.z/ray.z;
    float h=(q.y-1.047)/(.51+.065*power);
    float x=abs(q.x-wind*h*h-.024*sin(7.*h-2.*phase)*h);
    float w=.105*pow(max(.0001,sin(3.14159*clamp(h,0.,1.))),.68)*exp(-1.42*h);
    float edge=x/max(.001,w);
    float core=smoothstep(.06,.32,h+.13*edge);
    float alpha=smoothstep(-.012,.019,h)*(1.-smoothstep(.93,1.,h))*(1.-smoothstep(w-.005,w+.005,x));
    vec3 heat=mix(vec3(.07,.34,1.7),vec3(18.,5.3,.38),core);
    heat*=.24+1.45*bell((edge-.72)*3.)+core;
    heat*=1.-.87*smoothstep(.38,1.,h);
    float d=length(vec2(q.x-.18*wind,(q.y-1.275)*.72));
    return power*(heat*alpha+vec3(1.,.245,.026)*(.76*exp(-10.*d)+.086*exp(-3.*d)));
}
// Reflected silk strips, window and dark flags.
vec3 studio(vec3 v,float rough){
    float u=atan(v.x,v.z+.00001);
    vec3 sky=vec3(.105,.16,.26)*(.22+.78*smoothstep(-.3,.6,v.y));
    float band=bell((v.y-.32)/(.52+rough));
    sky+=band*(vec3(2.9,5.2,10.)*bell((u+1.21)/(.24+rough))+
               vec3(5.,2.7,.94)*bell((u-1.62)/(.14+rough))+
               vec3(2.,1.3,.65)*bell((u-.44)/(.06+rough)));
    sky+=vec3(1.65,1.95,2.4)*bell((v.x+.55)/(.24+rough))*smoothstep(.0,.55,-v.z);
    sky+=vec3(2.2,1.35,.61)*bell((v.x-.35)/(.15+rough))*smoothstep(.18,.62,-v.z);
    return sky;
}
float stone(vec2 p){
    p=mat2(.85,.53,-.53,.85)*p;
    p.y*=2.;
    float f=valueNoise(p*1.8)+.46*valueNoise(p*6.)+.17*valueNoise(p*19.);
    return .26+.55*f+.46*valueNoise(p*90.)+.32*bell((f-.68)*55.);
}
vec3 altar(vec3 ro,vec3 rd,vec2 uv){
    vec3 p=ro-rd*ro.y/min(rd.y,-.001);
    float r=length(p.xz);
    float fade=smoothstep(1.35,4.6,r);
    float grit=mix(stone(p.xz),.95,fade);
    float shadow=smoothstep(1.03,1.46,r)*(.22+.78*smoothstep(.95,1.9,length(p.xz*vec2(1.,.65))));
    vec3 c=vec3(.035,.057,.08)*(.42+1.3*bell(p.x+1.6))*grit*grit;
    c+=vec3(.24,.074,.018)*bell((p.x-1.16)*2.)*grit;
    c*=shadow;
    c+=vec3(.105,.033,.006)*power*bell((p.x-.55*wind)*4.)*smoothstep(1.07,1.39,p.z)*grit;
    c=mix(c,vec3(.013,.022,.045)+vec3(.035,.089,.15)*bell(uv.x+1.),fade);
    for(int i=0;i<15;i++){
        vec3 id=hash33(vec3(i,7,54));
        vec2 pos=vec2((.68+id.x*1.25)*(mod(float(i),2.)*2.-1.),.11+.93*id.y);
        float rad=.035+.098*id.z;
        float d=length(uv-pos)/rad;
        c+=vec3(1.,.365,.066)*(.042+.42*id.z)*(.89+.11*sin(phase*3.+float(i)))*
           (exp(-.96*d)+.65*(1.-smoothstep(.81,1.12,d))+.18*bell(9.*(d-.93)));
    }
    return c;
}
// Chased lozenges on each riser, paired lathe cuts on the flats.
float chasing(vec2 s){
    vec2 a=abs(fract(s)-.5);
    float k=a.x*1.17+a.y*1.53;
    return .65*bell((k-.44)*11.)+.72*bell(k*5.)+.75*bell((a.y-.385)*25.);
}
vec3 shade(vec3 ro,vec3 rd,vec2 uv){
    float t=5.7;
    vec2 hit;
    for(int i=0;i<130;i++){
        hit=map(ro+t*rd);
        if(hit.x<.00018||t>8.7) break;
        t+=hit.x;
    }
    vec3 p=ro+t*rd;
    if(hit.x>.0002 || p.y<0.)return altar(ro,rd,uv);
    vec3 n=normalAt(p);
    if(DEBUG_MODE==2)return .5+.5*n;
    if(DEBUG_MODE==3)return hit.y==1.?vec3(.7,.3,.1):vec3(.1,.3,hit.y*.3);
    float r=length(p.xz);
    vec3 radial=vec3(p.x,0,p.z)/max(.0001,r);
    vec3 tangent=vec3(radial.z,0,-radial.x);
    float angle=atan(p.x,p.z+.00001)/turn;
    if(hit.y==3.)return vec3(.013,.004,.001)+vec3(1.,.09,.003)*smoothstep(1.04,1.08,p.y);
    if(hit.y==2.){
        float ripple=.023*sin(r*56.-phase*3.)*smoothstep(.04,.3,r)
                    +.009*sin(r*84.-phase*4.+p.x*12.);
        vec3 ref=reflect(rd,normalize(vec3(0,1,0)-radial*(ripple+.64*smoothstep(.394,.455,r))));
        // Reflected wick ends where the virtual flame begins.
        float wickImage=(1.-smoothstep(.014,.019,abs(p.x)))*step(0.,p.z)
                        *(1.-smoothstep(.15,.18,p.z));
        float lip=smoothstep(.37,.46,r);
        vec3 oil=vec3(.008,.004,.002)+.046*studio(ref,.03);
        oil+=vec3(.3,.44,.62)*bell((ref.y-.32)*39.)*bell((p.x+.29)*11.);
        oil+=vec3(.85,.34,.047)*lip*(.55+.54*sin(angle*turn*3.+ref.y*6.));
        oil+=vec3(.42,.125,.012)*bell((p.x-.22*wind)*21.)*smoothstep(.08,.39,p.z);
        return oil*(1.-.91*wickImage)+.13*fire(p,ref);
    }

    float row=floor((p.y-.019)/pitch);
    vec2 s=vec2(angle*floor(55.*(1.05-row*pitch)+.5)+.5*row,(p.y-.019)/pitch);
    float wall=(1.-smoothstep(.04,.55,abs(n.y)))*(1.-smoothstep(.73,.77,p.y));
    float cut=chasing(s)*wall;
    vec2 slope=vec2(chasing(s+vec2(.024,0))-chasing(s-vec2(.024,0)),chasing(s+vec2(0,.024))-chasing(s-vec2(0,.024)));
    float track=fract((r-.314)/pitch);
    float groove=(bell((track-.69)*34.)+bell((track-.82)*37.))*smoothstep(.7,1.,n.y);
    float grain=valueNoise(p*145.);
    float ox=.48*valueNoise(p*7.)+.32*valueNoise(p*37.)+.2*grain;
    float rings=valueNoise(vec2((r+p.y)*325.,angle*23.));
    float wear=smoothstep(.5,.79,ox+.14*cut+.13*groove);
    vec3 brass=mix(vec3(.86,.487,.165),vec3(.082,.037,.014),wear);
    brass=mix(brass,vec3(.052,.081,.058),smoothstep(.57,.74,ox+.12*(1.-n.y))*wear);
    brass*=.68+.39*rings+.21*grain;
    vec3 m=cross(tangent,n);
    float ao=clamp(.57*map(p+n*.068).x/.068+.43*map(p+n*.19).x/.19,.09,1.);
    n=normalize(n+.6*wall*(tangent*slope.x+vec3(0,slope.y,0))+m*(.094*(rings-.5)+.075*groove)+.04*(grain-.5)*tangent);
    vec3 ref=reflect(rd,n);
    vec3 l=normalize(vec3(wind*.36,1.26,0)-p);
    vec3 env=studio(ref,.072*wear);
    float flicker=power*bell((p.x-.55*wind)*3.8);
    env+=vec3(1.,.29,.04)*flicker*(.32*max(0.,dot(l,n))+1.65*pow(max(0.,dot(l,ref)),24.));
    // Warm bounce from the moving reflection on the altar.
    env+=vec3(.65,.218,.038)*power*bell((p.x-.69*wind)*13.)*bell((ref.y+.38)*2.);
    env+=vec3(.065,.035,.012);
    return brass*env*ao*(1.-.68*cut-.73*groove)*(.76+.24*ao);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=turn*mod(iTime,3.)/3.;
    wind=.135*sin(phase)+.038*sin(3.*phase+.7);
    power=1.+.19*sin(4.*phase)+.089*cos(7.*phase);
    vec3 ro=vec3(0,3.02,6.55),fw=normalize(vec3(0,.618,0)-ro);
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 off=vec2(mod(float(i),2.),floor(float(i)*.5))*.5-.25;
        vec2 uv=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y;
        vec3 rd=normalize(fw*5.95+vec3(uv.x,-fw.z*uv.y,fw.y*uv.y));
        vec3 c=shade(ro,rd,uv)+fire(ro,rd);
        sum+=tonemapAgXPunchy(c*1.24/(1.+.16*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(sum*.25)+ditherTPDF(fragCoord,0),1.);
}
