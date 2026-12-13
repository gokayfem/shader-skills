// Rain at dusk | a vented, brass-bound andon
const vec3 B=vec3(1.12,.73,.62);
const float rail=.046; // half width before rounding
const float bevel=.012;
float phase;
const int AA=3; // samples per axis
void joinPart(inout vec2 h,float d,float id){
    if(d<h.x)h=vec2(d,id);
}
// 1 lacquered timber, 2 paper, 3 brass, 4 vent diffuser
vec2 map(vec3 p){
    vec2 h=vec2(sdBoxFrame(p,B-bevel,rail)-bevel,1.);
    vec3 q=abs(p);
    joinPart(h,sdBox(p,B-.059),2.);
    // Inner brass bead on the panel rebate
    joinPart(h,sdBoxFrame(p,B-.043,.042)-.005,3.);
    float cap=sdBox(vec3(p.x,q.y-.755,p.z),vec3(1.155,.032,.655));
    float slot=abs(p.x-.105*clamp(floor(p.x/.105+.5),-8.,8.))-.039;
    cap=max(cap,-max(max(slot,q.z-.393),.70-p.y));
    joinPart(h,cap-.009,1.);
    joinPart(h,sdBox(p-vec3(0,.737,0),vec3(.94,.046,.46)),4.);
    joinPart(h,sdBox(vec3(p.x,q.y-.737,p.z),vec3(1.165,.003,.665))-.003,3.);
    joinPart(h,max(sdBoxFrame(p,vec3(1.118,.81,.618),.027),.8-q.y)-.008,1.);
    vec3 foot=vec3(q.x-.96,p.y+.861,q.z-.48);
    joinPart(h,sdBox(foot,vec3(.093,.057,.09))-.012,1.);
    joinPart(h,sdBox(foot+vec3(0,.046,0),vec3(.103,.006,.1))-.005,3.);
    // Folded corner shoes with round-headed pins on both faces
    vec3 a=B-q;
    float edge=min(a.x,a.z),s=max(a.x,a.z);
    float shoe=max(max(abs(edge)-.009,abs(a.y-.102)-.071),s-.109);
    shoe=min(shoe,max(max(abs(edge)-.009,abs(a.y-.071)-.04),s-.218));
    joinPart(h,shoe-.004,3.);
    vec2 pin=vec2(s,a.y);
    joinPart(h,length(vec2(edge+.01,min(length(pin-vec2(.169,.071)),length(pin-vec2(.056,.133)))))-.019,3.);
    return h;
}
float blade(vec2 p,vec2 v,float w,float bow){
    float t=clamp(dot(p,v)/dot(v,v),0.,1.);
    return length(p-t*v-vec2(-v.y,v.x)*bow*t*(1.-t))-w*4.*t*(1.-t);
}
float grove(vec2 p){
    float wind=sin(phase+.8*p.y);
    p.x+=.045*wind*(p.y+.75);
    float node=abs(fract((p.y+.11*p.x)*2.94)-.5);
    float d=abs(p.x+.61-.21*p.y)-.034-.009*exp(-node*23.);
    // A finer shoot reaches back from the opposite edge.
    vec2 tip=p-vec2(1.04,-.52);
    d=min(d,blade(tip,vec2(-.58,.18),.007,-.31));
    for(int j=0;j<6;j++){
        float t=.29+.137*float(j);
        vec2 v=vec2(-.58,.18);
        vec2 s=tip-v*t+vec2(-v.y,v.x)*.31*t*(1.-t);
        vec2 l=vec2(-.16-.06*sin(25.*t),.14*cos(22.*t)+.038*sin(phase+4.*t));
        d=min(d,blade(s,l,.019+.006*sin(16.*t),.52));
    }
    d=min(d,abs(p.x+.91-.33*p.y)-.017);
    for(int i=0;i<4;i++){
        float k=float(i);
        vec2 a=vec2(-.61,-.43)+vec2(.21,1.)*(k*.34)-vec2(.09,0.);
        vec2 v=vec2(1.26-.22*k,.46-.05*k);
        if(i==1)v.x=-.62;
        vec2 r=p-a;
        d=min(d,blade(r,v,.011,.19));
        for(int j=0;j<7;j++){
            float t=.29+.111*float(j)+.037*sin(13.*float(j)+k);
            vec2 s=r-v*t-vec2(-v.y,v.x)*.19*t*(1.-t);
            float side=mod(float(j),2.)*2.-1.;
            vec2 l=vec2(.27+.1*sin(17.*t+k),.23*side+.09*cos(k+t*7.)+.05*sin(phase+3.*t+k));
            d=min(d,blade(s,l,.032+.014*cos(t*22.),-.52+.22*sin(k+t*16.)));
        }
    }
    return 1.-smoothstep(-.008,.014,d);
}
vec3 garden(vec3 r){
    vec2 u=vec2(dot(r,vec3(.87,0,-.493)),r.y+.26);
    float fog=valueNoise(12.*u)+.48*valueNoise(32.*u);
    float trunks=valueNoise(vec2(53.*u.x+u.y*4.,u.y*2.));
    vec3 c=vec3(.017,.069,.09)*(.11+fog*fog)*(.06+trunks*trunks);
    for(int i=0;i<29;i++){
        vec3 h=hash33(vec3(float(i),4,2));
        float dist=length(u-vec2(h.x*.92-.46,.15*h.y+.054));
        float rad=.004+.014*h.z;
        c+=vec3(1.,.39,.096)*(.04+1.2*h.z*h.z)*(.1*exp(-dist*36.)+1.-smoothstep(rad*.75,rad*1.22,dist));
    }
    return c;
}
vec3 shade(vec3 p,vec3 n,vec3 rd,float id){
    vec3 q=abs(p);
    vec3 a=B-q;
    bool side=abs(n.x)>.5;
    vec2 u=side?vec2(-p.z,p.y):p.xy;
    float margin=min((side?.488:.988)-abs(u.x),.598-abs(u.y));
    float fire=1.+.069*sin(phase*4.)+.03*sin(phase*7.);
    vec3 delta=p-vec3(.15*sin(phase),-.13+.04*cos(phase*3.),0);
    float light=fire/(.12+dot(delta,delta));
    if(id==4.)return vec3(2.,.57,.095)*light;
    if(id==2.){
        float shadow=grove(side?u-vec2(.3,.05):u);
        float fiber=valueNoise(124.*u)+.45*valueNoise(u*vec2(50,290));
        float pulp=valueNoise(26.*u);
        float sun=1.-smoothstep(.277,.284,length(u-vec2(.532,.158))+.005*pulp);
        vec3 tint=mix(vec3(3.6,1.24,.236),vec3(2.3,.175,.024),side?0.:sun);
        return tint*light*(1.-.974*shadow)*(.66+.27*fiber+.23*pulp)*(.33+.67*smoothstep(-.014,.074,margin));
    }
    bool post=a.y>.116&&q.y<.73;
    vec3 grain=post?p.yxz:p.xyz;
    grain.yz+=.012*valueNoise(grain*vec3(4,15,15));
    float streak=valueNoise(grain*vec3(7,185,185));
    float ring=valueNoise(grain*vec3(2,56,56));
    vec3 r=reflect(rd,n);
    float rim=pow(1.-clamp(dot(n,-rd),0.,1.),4.);
    float key=max(0.,dot(n,normalize(vec3(-.52,.8,.32))));
    float sky=smoothstep(.1,.85,r.y);
    float softbox=exp(-38.*pow(abs(r.x+.52-.26*p.x),2.))*smoothstep(.15,.85,r.z);
    float strip=exp(-64.*pow(abs(r.z+.78-.22*p.z),2.));
    float bounce=max(0.,dot(n,-normalize(p)))*exp(-8.*abs(margin));
    vec3 env=vec3(.055,.088,.14)*(.45+sky*2.)+vec3(.84,1.1,1.38)*(softbox+.7*strip)
            +vec3(2.8,1.1,.22)*(bounce+pow(max(0.,-dot(r,normalize(p))),6.));
    float occlusion=.45+.55*smoothstep(.0,.055,abs(a.y-.015));
    float clearance=clamp(map(p+.052*n).x/.052,0.,1.);
    occlusion*=.28+.72*clearance;
    occlusion*=.38+.62*smoothstep(-.93,-.82,p.y);
    if(id==3.){
        float tarnish=valueNoise(p*47.)*.56+valueNoise(p*167.)*.44;
        return occlusion*vec3(1.,.52,.138)*(.32+tarnish*tarnish*1.85)*(.043+env*1.65+.27*key+1.35*pow(softbox,8.)+1.8*rim);
    }
    vec3 wood=mix(vec3(.034,.006,.003),vec3(.36,.097,.021),ring*(.43+.57*streak));
    return occlusion*(wood*(.47+key+.5*streak)+env*(.054+.42*rim+.06*streak));
}
vec3 lantern(vec3 ro,vec3 rd){
    float t=max(0.,length(ro)-1.65);
    for(int i=0;i<112;i++){
        vec3 p=ro+rd*t;
        vec2 h=map(p);
        if(h.x<.00032){
            vec2 e=vec2(.0006,0);
            vec3 n=normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,
                                  map(p+e.yxy).x-map(p-e.yxy).x,
                                  map(p+e.yyx).x-map(p-e.yyx).x));
            return shade(p,n,rd,h.y);
        }
        t+=h.x;
        if(t>length(ro)+1.65)break;
    }
    return vec3(-1.);
}
vec2 ripple(vec2 u,float age){
    float d=length(u);
    float x=d-.72*age;
    return .049*u/max(.001,d)*sin(86.*x)*exp(-18.*abs(x))*smoothstep(0.,.1,age)*(1.-smoothstep(.42,1.,age));
}
vec3 scene(vec2 uv){
    vec3 ro=vec3(3.3,2.14,5.8);
    vec3 f=normalize(-ro-vec3(0,.055,0)),r=normalize(cross(f,vec3(0,1,0)));
    vec3 rd=normalize(4.53*f+r*uv.x+cross(r,f)*uv.y);
    vec3 hit=lantern(ro,rd);
    if(hit.x>=0.)return hit;
    if(rd.y>-.15)return garden(rd);
    float t=(-.93-ro.y)/rd.y;
    vec3 p=ro+t*rd;
    vec2 u=p.xz;
    if(t>10.)return garden(rd);
    vec2 slope=.013*(vec2(valueNoise(u*19.),valueNoise(u*22.))-.5);
    float age=phase/6.2831853;
    slope+=ripple(u-vec2(-.82,1.09),fract(age+.16))+ripple(u-vec2(1.48,.24),fract(age+.61));
    vec3 rr=reflect(rd,normalize(vec3(slope.x,1.,slope.y)));
    vec3 refl=lantern(p,rr);
    if(refl.x<0.)refl=garden(rr);
    float dist=length(max(abs(u)-B.xz,0.));
    float feet=length(max(abs(abs(u)-vec2(.96,.48))-.1,0.));
    float ao=(.16+.84*smoothstep(0.,.4,dist))*(.04+.96*smoothstep(0.,.16,feet));
    float stone=valueNoise(u*7.)*.55+valueNoise(u*55.)*.26+valueNoise(u*121.)*.19;
    vec3 base=vec3(.022,.039,.055)*stone+vec3(.13,.049,.011)*exp(-2.*dist)*stone;
    return mix(base*ao+refl*(.048+.64*pow(1.+rd.y,5.))*(.8+.2*ao),garden(rd),smoothstep(7.6,10.,t));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*mod(iTime,3.)/3.;
    vec3 c=vec3(0);
    for(int j=0;j<AA*AA;j++){
        vec2 offset=(vec2(float(j%AA),float(j/AA))+.5)/float(AA)-.5;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        c+=tonemapAgXPunchy(scene(uv)*exp(-.185*dot(uv,uv)))/float(AA*AA);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
