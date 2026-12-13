// The Ghost Waltz | player piano, one revolution every six notes
// @render time=1.04
#define DEBUG_MODE 0
// travel in key pitches, aperture in scene units.
const float aperture=.098;
const float travel=.43;
float beat;
float score(float i){
    return i==-3.?0.:i==-1.?1.:i==1.?2.:i==2.?3.:i==0.?4.:i==-2.?5.:-1.;
}
float strike(float i){
    float start=score(i);
    if(start<0.)return 0.;
    float t=mod(beat-start,6.);
    return smoothstep(0.,.19,t)*(1.-smoothstep(.59,1.13,t));
}
bool sharpAt(float i){float k=mod(i+3.,7.);return k!=2. && k!=6.;}
vec3 pivot(vec3 p,float i){
    float a=travel*strike(i)/5.45;
    p.y-=2.75;
    p.yz=mat2(cos(a),-sin(a),sin(a),cos(a))*p.yz;
    p.y+=2.75;
    return p;
}
// Full-width head, with a shoulder cut for each adjacent accidental.
float blank(vec2 q,float i){
    float d=sdBox(q,vec2(.484,2.7));
    if(sharpAt(i))d=max(d,-sdBox(q-vec2(.5,1.4),vec2(.308,1.67)));
    if(sharpAt(i-1.))d=max(d,-sdBox(q-vec2(-.5,1.4),vec2(.308,1.67)));
    return d;
}
void addPart(inout vec2 h,float d,float id){if(d<h.x)h=vec2(d,id);}
vec2 map(vec3 p){
    vec2 h=vec2(p.z+1.32,0.);
    float j=floor(p.x+.5);
    for(int k=-1;k<=1;k++){
        float i=j+float(k);
        vec3 q=pivot(p,i);
        q.x-=i;
        float d=blank(q.xy,i);
        addPart(h,opExtrude(q+vec3(0,0,.065),d+.046,.019)-.046,1.);
        addPart(h,opExtrude(q+vec3(0,0,.475),d+.049,.310)-.035,2.);
    }
    float b=floor(p.x);
    vec3 s=p-vec3(b+.5,1.25,.15);
    if(!sharpAt(b))s.x=abs(s.x)-1.;
    s.x*=1.+.16*clamp(s.z+.10,0.,.53);
    addPart(h,opExtrude(s,sdBox(s.xy,vec2(.19,1.343))-.022,.354)-.067,3.);
    addPart(h,sdBox(p.yz-vec2(3.55,.01),vec2(.62,.92))-.12,4.);
    addPart(h,sdBox(p.yz-vec2(2.81,.566),vec2(.055,.075))-.025,5.);
    addPart(h,length(p.yz-vec2(2.81,.893))-.055,6.);
    addPart(h,3.42-p.y,7.);
    addPart(h,length(p.yz-vec2(3.376,1.31))-.052,6.);
    addPart(h,length(p.yz-vec2(2.83,.746))-.023,6.);
    addPart(h,length(p.yz-vec2(-3.06,-.88))-.032,6.);
    addPart(h,sdBox(p.yz-vec2(-3.32,-1.14),vec2(.38,.18))-.09,4.);
    addPart(h,sdBox(p.yz-vec2(3.369,1.14),vec2(.034,.116))-.021,6.);
    return h;
}
// Soft rectangular source with two muntins, in reflected ceiling coordinates.
float panes(vec2 w,float blur){
    vec2 a=abs(w);
    return (1.-smoothstep(0.,blur,max(a.x-2.6,a.y-1.8)))*
        mix(.18,1.,smoothstep(.01,.075+blur,min(abs(a.x-.87),a.y)));
}
float paper(vec3 p){
    float lane=floor(p.x/.56+.5);
    float phase=score(lane);
    if(phase<0.)return 1.;
    vec2 u=vec2(p.x-lane*.56,(mod((p.z-1.31)/.69+beat-phase+2.6,6.)-3.)*.69);
    return smoothstep(-.012,.012,sdBox(u,vec2(.064,.206))-.03);
}
vec3 shade(vec3 p,vec3 v,float id){
    vec3 n=calcNormal(p,.004);
    if(DEBUG_MODE==2)return n*.5+.5;
    if(DEBUG_MODE==3)return .5+.5*cos(id+vec3(0,2,4));
    vec3 l=normalize(vec3(-1.,.29,.86));
    float sh=softShadow(p+n*.006,l,.009,6.,4.);
    float ao=calcAO(p,n,.65);
    vec3 base=vec3(.014,.007,.004),spec=vec3(.036);
    float i=floor(p.x+.5);
    vec3 q=p;
    if(id==1. || id==2.)q=pivot(p,i);
    vec2 u=vec2(q.x+.11*q.z,q.y+q.z);
    float grain=valueNoise(u*76.);
    float rough=.24;
    if(id==1. || id==2.){
        float age=hash12(vec2(i,41));
        float vein=valueNoise(u*vec2(7,1.7));
        float fiber=valueNoise(vec2(u.x*83.+3.*vein,u.y*2.));
        float worn=smoothstep(.25,.48,abs(q.x-i));
        float seam=1.-smoothstep(.001,.014,abs(q.y+.49));
        base=mix(vec3(.89,.83,.69),vec3(.51,.28,.098),age*.45+.19*fiber+.24*worn+.11*vein);
        base*=1.-.39*seam;
        if(id==2.)base*=vec3(.71,.65,.58);
        rough=.62+.12*grain+.29*vein;
        // Hairline polish marks along the player's reach.
        float scuff=smoothstep(.72,.94,valueNoise(u*vec2(96.,5.)+vein));
        spec*=.88+.45*scuff;
        base*=1.-.15*scuff;
        float edge=smoothstep(2.45,2.68,-q.y);
        float patina=smoothstep(.46,.83,grain*.42+.58*vein);
        base*=1.-vec3(.13,.28,.51)*patina*(edge+.55*worn);
        float split=abs(q.x-i-.52*(age-.5)+.019*valueNoise(q.xy*9.));
        base*=1.-.51*(1.-smoothstep(.001,.009,split))*smoothstep(2.62-age*.39,2.69,-q.y)*step(.83,age)*(2.-id);
        n=normalize(n+vec3(.019*(vein-.5)+.007*(fiber-.5),.007*(grain-.5),0));
    }else if(id==3.){
        float fiber=valueNoise(u*vec2(62,1.8));
        base=vec3(.013,.007,.004)*(.34+fiber);
        rough=.38+.11*grain;
        spec=vec3(.052,.057,.064);
        base+=vec3(.006,.006,.007);
        n=normalize(n+vec3(.012*(fiber-.5),.005*(grain-.5),0));
    }else if(id==4.){
        vec2 wood=u*vec2(.7,6.);
        wood.y+=valueNoise(wood*.32)*3.+.22*valueNoise(wood);
        float pore=valueNoise(wood*vec2(6.,18.));
        float vein=valueNoise(wood*vec2(1.,2.))+.43*pore+.42*valueNoise(wood*.53);
        base=vec3(.087,.016,.006)*(.18+vein*vein);
        rough=.19+.22*pore;
    }else if(id==5.){
        base=vec3(.32,.002,.006)*(.13+1.6*grain);
        spec*=.04;
    }else if(id==6.){
        base=vec3(.21,.092,.014)*(.3+grain);
        spec=vec3(.61,.33,.081)*(.81+.2*grain);
    }else if(id==7.){
        float theta=6.2831853*(p.z/.69+beat)/6.;
        float paperFiber=valueNoise(vec3(p.x*58.,4.*cos(theta),4.*sin(theta)));
        base=vec3(.69,.49,.29)*(.78+.21*paperFiber)*mix(.01,1.,paper(p));
        base*=.58+.42*smoothstep(.01,.032,abs(mod(p.x,.56)-.28));
        spec*=0.;
    }
    vec3 r=reflect(-v,n);
    vec2 w=p.xy+r.xy*(3.3-p.z)/max(.1,r.z);
    float window=panes(w-vec2(.24,5.4),rough)*smoothstep(.05,.5,r.z);
    float refl=1.;
    if(window>.002)refl=softShadow(p+n*.007,r,.016,3.65,4.);
    float fres=pow(1.-clamp(dot(n,v),0.,1.),5.);
    float glint=pow(max(dot(r,l),0.),35.);
    float beam=1.-smoothstep(1.2,3.6,abs(p.x+1.18*p.y+.84*p.z+.1));
    float sun=beam*sh;
    vec3 diffuse=vec3(.118,.172,.264)*(.59+.41*n.z)*ao*ao+
       vec3(3.6,2.29,1.19)*sun*max(dot(l,n),0.)+
       vec3(.54,.26,.114)*max(dot(n,normalize(vec3(.52,-1.,.1))),0.)*ao;
    vec3 env=vec3(.11,.16,.23)+vec3(3.4,4.,5.1)*window*refl+
        vec3(28,17,9)*glint*sun+vec3(3.,1.62,.68)*pow(max(dot(r,normalize(vec3(.48,-.82,.32))),0.),16.);
    // Narrow overhead bounce card above the fallboard.
    float card=exp(-1.22*abs(w.y-4.15)-.066*abs(w.x));
    env+=vec3(1.3,1.59,2.1)*card*smoothstep(.1,.48,r.z);
    env+=vec3(1.5,1.09,.72)*pow(max(0.,dot(r,normalize(vec3(-.85,.13,.51)))),8.);
    return base*diffuse+mix(spec,vec3(1.),fres*.65)*env*ao;
}
vec3 renderKey(vec2 uv,vec2 lens){
    vec3 eye=vec3(-4.65,-10.,7.15);
    vec3 rd=normalize(-eye);
    vec3 rt=normalize(cross(rd,vec3(0,0,1)));
    vec3 ro=eye+vec3(-.53,-.38,.12);
    vec3 up=cross(rt,rd);
    vec3 shift=(rt*lens.x+up*lens.y)*aperture;
    rd=normalize((rd*3.76+rt*uv.x+up*uv.y)*3.28-shift);
    ro+=shift;
    ro+=rd*min((1.42-ro.z)/rd.z,(3.1-ro.y)/max(.001,rd.y));
    vec3 hit=raymarch(ro,rd,0.,16.,.88);
    if(hit.x<0.)return vec3(.01);
    return shade(ro+rd*hit.x,-rd,hit.y);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    beat=mod(iTime,3.)*2.+.34;
    vec3 c=vec3(0.);
    for(int k=0;k<20;k++){
        float a=float(k)*2.39996+.87*hash12(floor(fragCoord));
        vec2 lens=vec2(cos(a),sin(a))*sqrt((float(k)+.5)/20.);
        vec2 offset=vec2((float(k%4)+.5)/4.,(float(k/4)+.5)/5.)-.5;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        c+=tonemapAgXPunchy(renderKey(uv,lens)*max(.45,1.-.12*dot(uv,uv)))/20.;
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
