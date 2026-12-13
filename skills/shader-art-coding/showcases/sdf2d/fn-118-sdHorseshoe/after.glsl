// Night shift | travelling discharge in a bent test lamp
// @render time=1.2
#define DEBUG_MODE 0
#define AA 2
const float R = 0.515, L = 1.44, W = 0.092;
const float base = -0.234;
const vec3 gas = vec3(1.0,0.039,0.012);
float phase;
float sqr1(float x){return x*x;}
float gauss1(float x){return exp(-x*x);}
float track(vec2 p){
    return sdHorseshoe(vec2(p.y,-p.x),vec2(1.0,0.0),R,L,W);
}
// Signed arclength from the crown. Only sample near a single branch.
float along(vec2 p){
    return p.x>=0.0 ? sign(p.y)*(R*PI*0.5+min(p.x,L)) : R*atan(p.y,-p.x);
}
float discharge(float u){
    float wave=phase-1.82*u;
    return 0.004+1.2*pow(0.5+0.5*cos(wave),4.0)+0.038*(0.5+0.5*cos(wave-1.2));
}
float fillet(vec2 d,float b){
    d+=b;
    return length(max(d,0.0))+min(max(d.x,d.y),0.0)-b;
}
vec2 closer(vec2 a,vec2 b){return a.x<b.x?a:b;}
float turn(vec2 q,float x,float h,float r,float bevel){
    return fillet(vec2(abs(q.x-x)-h,q.y-r),bevel);
}
vec3 localEnd(vec3 p){
    return vec3(p.x-L,abs(p.y)-R,p.z);
}
float wire(float x){return 0.19*x*x;}
vec2 map(vec3 p){
    float tube=length(vec2(track(p.xy)+W,p.z))-W;
    vec2 hit=vec2(tube,1.0);
    vec3 a=localEnd(p);
    vec2 q=vec2(a.x,length(a.yz));
    // Porcelain sleeve and individual rolled insulating skirts.
    float shell=turn(q,0.02,0.24,0.135,0.015);
    float rib=-0.17+0.063*clamp(floor((q.x+0.17)/0.063+0.5),0.0,3.0);
    shell=min(shell,turn(q,rib,0.026,0.165,0.022));
    shell=min(shell,turn(q,0.212,0.035,0.149,0.014));
    shell=max(shell,0.099-q.y);
    hit=closer(hit,vec2(shell,2.0));
    // Brass retaining collar, inner ferrule and strain relief
    float metal=min(turn(q,0.104,0.062,0.155,0.006),turn(q,-0.182,0.047,0.108,0.005));
    metal=min(metal,turn(q,0.267,0.026,0.098,0.009));
    hit=closer(hit,vec2(metal,3.0));
    float lead=length(vec2(a.y+wire(max(a.x-0.31,0.0)),a.z))-0.045;
    hit=closer(hit,vec2(max(0.26-a.x,lead)*0.87,4.0));
    // Saddle bracket, mounting plate and a pair of slotted fasteners.
    float foot=fillet(vec2(abs(a.x-0.104)-0.079,abs(a.y)-0.267),0.07);
    float mount=fillet(vec2(foot,abs(p.z-base-0.021)-0.021),0.009);
    mount=min(mount,fillet(vec2(length(vec2(a.x-0.104,a.y))-0.06,abs(p.z+0.148)-0.073),0.009));
    hit=closer(hit,vec2(mount,5.0));
    vec3 s=vec3(a.x-0.104,abs(a.y)-0.207,p.z-base-0.052);
    float screw=fillet(vec2(length(s.xy)-0.039,abs(s.z)-0.014),0.012);
    screw=max(screw,min(0.005-abs(dot(s.xy,vec2(0.8,0.6))),s.z-0.003));
    return closer(hit,vec2(screw,3.0));
}
vec3 normalAt(vec3 p){
    vec2 h=vec2(0.0006,0.0);
    return normalize(vec3(map(p+h.xyy).x-map(p-h.xyy).x,map(p+h.yxy).x-map(p-h.yxy).x,map(p+h.yyx).x-map(p-h.yyx).x)+vec3(0.0,0.0,1e-8));
}
float visibility(vec3 p,vec3 l){
    float v=1.0,t=0.009;
    for(int i=0;i<24;i++){
        float d=map(p+l*t).x;
        v=min(v,3.3*d/t);
        t+=max(0.004,d);
        if(v<0.005||t>0.85)break;
    }
    return smoothstep(0.0,1.0,v);
}
// Reflected strip lights and dark flags in the workshop
vec3 studio(vec3 r){
    vec3 sky=vec3(0.27,0.54,0.89)*(0.07+0.42*max(r.y,0.0));
    sky+=vec3(1.9,3.7,5.1)*smoothstep(0.69,0.73,r.y)*(1.0-smoothstep(0.82,0.92,r.y))*(0.35+0.65*smoothstep(-0.5,0.2,-r.x));
    sky+=vec3(6.0,4.9,3.4)*gauss1((r.x+0.68)*12.0)*smoothstep(-0.1,0.6,r.z);
    sky+=vec3(1.9,1.2,0.8)*gauss1((r.y+0.63)*26.0);
    return sky;
}
// Integrate spill from a set of short emitting segments. No branch switch at y=0.
vec3 spill(vec3 p,vec3 n){
    float sum=0.0;
    for(int i=0;i<28;i++){
        float u=(float(i)+0.5-14.0)*0.145;
        float a=clamp(u/R,-0.5*PI,0.5*PI);
        vec3 delta=vec3(-R*cos(a)+max(0.0,abs(u)-R*0.5*PI),R*sin(a),0.0)-p;
        float d=dot(delta,delta)+0.011;
        sum+=discharge(u)*max(0.0,dot(delta,n))*inversesqrt(d)/d;
    }
    return gas*(0.018*sum);
}
vec3 tiles(vec3 p,vec3 v,vec3 l,float vis){
    vec2 x=p.xy;
    vec2 uv=(x+vec2(0.41,0.06))/vec2(1.07,0.71);
    uv.x+=floor(uv.y)*0.5;
    float seed=hash12(floor(uv));
    vec2 f=fract(uv)-0.5;
    vec2 e=(0.5-abs(f))*vec2(1.07,0.71);
    float fine=valueNoise(x*261.0);
    float d=min(e.x,e.y)+0.004*(valueNoise(x*83.0)-0.5);
    float glaze=smoothstep(0.005,0.011,d);
    vec2 slope=valueNoiseD(x*9.0).yz*0.044+valueNoiseD(x*42.0).yz*0.012;
    slope+=sign(f)*exp(-max(vec2(0.0),e-0.011)*89.0)*0.45;
    // Scattered condensation beads sit on the glaze. Bend reflected rays,
    // gather a small caustic opposite the key and darken the wet perimeter.
    vec2 cell=x*13.0+vec2(valueNoise(x*3.1),valueNoise(x*4.3+21.0))*1.15;
    vec2 id=floor(cell);
    vec2 offset=fract(cell)-0.5-0.54*(hash22(id)-0.5);
    float size=0.035+0.172*pow(hash12(id+19.0),4.0);
    float rr=length(offset)/size;
    float wet=(1.0-smoothstep(0.84,1.12,rr))*smoothstep(0.02,0.04,d)*smoothstep(0.22,0.72,hash12(id-2.0)+0.48*fbm(x*3.4,3));
    slope+=wet*offset/size*0.95;
    vec3 n=normalize(vec3(slope,1.0));
    vec3 albedo=mix(vec3(0.026,0.033,0.036)*(0.35+fine),vec3(0.022,0.094,0.12)*(0.29+seed+0.48*fbm(x*7.0,5)),glaze);
    vec3 ref=reflect(-v,n);
    vec2 rp=x-ref.xy*base/max(0.25,ref.z);
    float mirror=smoothstep(0.0,0.14,abs(rp.y)+max(0.0,-rp.x))*exp(-sqr1((track(rp)+W)/0.105))*discharge(along(rp));
    float ao=smoothstep(0.0,0.15,map(p).x);
    vec3 bead=wet*(vec3(1.2,1.9,2.3)*vis*gauss1(length(offset/size-vec2(-0.46,0.18))*6.5)
          +spill(p,n)*gauss1((rr-0.7)*5.0)*0.52);
    return bead+(albedo*(1.0-wet*0.52)*(0.23+vis*max(0.0,dot(n,l)))+spill(p,n)*(albedo*3.2+0.045)
      +glaze*(gas*mirror*0.85+studio(ref)*0.027*vis))*(0.22+0.78*ao);
}
vec3 lamp(vec3 p,vec3 n,vec3 v,float id,float vis,vec3 l){
    vec3 a=localEnd(p);
    float angle=atan(a.y,abs(a.z)<1e-7?1e-7:a.z);
    float grain=valueNoise(p*280.0);
    float patina=fbm(p.xy*33.0+p.z,4);
    float ao=clamp(0.24+0.76*map(p+n*0.045).x/0.045,0.0,1.0);
    if(id==1.0){
        float u=along(p.xy);
        // Impact parameter in the plane perpendicular to the tube.
        vec2 t=vec2(sin(clamp(u/R,-1.570796,1.570796)),cos(clamp(u/R,-1.570796,1.570796)));
        float b=abs(dot(n,normalize(cross(vec3(t,0.0),v))));
        // The pulse follows the closest point of the viewing ray to the axis.
        float tv=dot(vec3(t,0.0),v);
        u-=W*max(0.0,dot(n,v))*tv/(1.0-tv*tv);
        float power=discharge(u);
        float plasma=1.0+0.23*cos(51.0*u-3.0*phase+1.3*sin(u*12.0))*smoothstep(0.1,0.85,power);
        float core=sqrt(max(0.0,1.0-sqr1(b/0.61)));
        float cap=smoothstep(-0.39,-0.225,a.x);
        vec3 glow=gas*power*plasma*(core*core*core*42.0+1.65*gauss1(b*1.75)+2.1*gauss1((b-0.79)*27.0))*(1.0-cap*0.91);
        vec3 r=reflect(-v,n);
        float F=0.05+0.95*pow(1.0-clamp(dot(v,n),0.0,1.0),4.0);
        return glow+ao*(studio(r)*F*vis*1.9+vec3(0.015,0.032,0.041)+studio(reflect(v,n))*0.054+vec3(0.7,0.85,1.0)*gauss1((r.y-0.39)*27.0)*smoothstep(-0.3,0.6,r.z));
    }
    vec3 tint=vec3(0.78,0.69,0.52)*(0.88+0.14*patina+0.08*grain);
    float spec=0.065;
    if(id==2.0){
        float freckles=smoothstep(0.76,0.92,valueNoise(p*118.0));
        tint*=1.0-0.48*freckles;
        n=normalize(n+0.018*vec3(valueNoiseD(p.xy*62.0+p.z).yz,0.0));
    }
    vec3 metal=vec3(1.0);
    if(id==3.0||id==5.0){
        float brush=valueNoise(vec2(a.x*350.0,angle*3.0));
        float wear=clamp(0.65+0.42*patina+0.23*brush,0.05,1.0);
        metal=id==3.0?vec3(0.99,0.52,0.16):vec3(0.32,0.39,0.4);
        if(a.x>0.056&&a.x<0.152&&p.z> -0.16){
            float knurl=sin(36.0*angle+182.0*a.x)*sin(36.0*angle-182.0*a.x);
            float ridge=sin(72.0*angle);
            n=normalize(n+0.22*vec3(sin(364.0*a.x),cos(angle)*ridge,-sin(angle)*ridge));
            wear*=0.71+0.29*knurl;
        }
        tint=metal*0.24*wear;
        spec=wear*(0.5+0.35*grain);
        n=normalize(n+vec3(0.08*(brush-0.5),0.05*(grain-0.5),0.0));
    }
    if(id==4.0){
        angle=atan(a.y+wire(max(a.x-0.31,0.0)),abs(a.z)<1e-7?1e-7:a.z);
        float weave=sin(210.0*a.x+9.0*angle)*sin(210.0*a.x-9.0*angle);
        tint=vec3(0.027,0.033,0.04)*(1.0+0.52*weave);
        spec=0.018+0.011*weave;
    }
    vec3 r=reflect(-v,n);
    return ao*(tint*(vec3(0.11,0.16,0.21)+1.27*vis*max(0.0,dot(l,n))+spill(p,n))
        +spec*metal*(studio(r)*(0.24+0.76*vis)+spill(p,r)*1.5));
}
vec3 shoot(vec2 uv){
    vec3 v=normalize(vec3(-0.47,-0.29,1.0));
    vec3 right=normalize(cross(vec3(0,1,0),v));
    vec3 up=cross(v,right);
    vec2 xy=mat2(0.953,-0.303,0.303,0.953)*uv;
    vec3 origin=vec3(0.63,0.0,0.0)+right*xy.x+up*xy.y;
    vec3 center=origin-v*origin.z/v.z;
    vec3 p=center+v*0.23;
    vec2 h;
    int steps=0;
    for(int i=0;i<80;i++){
        h=map(p);
        steps=i;
        if(h.x<0.00032||p.z<base)break;
        p-=v*h.x*0.86;
    }
    vec3 l=normalize(vec3(-0.64,0.79,0.87));
    bool wall=p.z<base||h.x>0.0005;
    if(wall)p=center+v*base/v.z;
    vec3 n=wall?vec3(0,0,1):normalAt(p);
    float vis=visibility(p+n*0.002,l);
    vec3 c;
    if(wall)c=tiles(p,v,l,vis);
    else c=lamp(p,n,v,h.y,vis,l);
    float d=abs(track(center.xy)+W);
    float bloom=smoothstep(0.0,0.22,abs(center.y)+max(0.0,-center.x))*discharge(along(center.xy))*(exp(-14.0*d)*1.5+exp(-6.0*d)*0.19);
    c+=gas*bloom;
    if(DEBUG_MODE==1)return vec3(abs(h.x)*100.0);
    if(DEBUG_MODE==2)return n*0.5+0.5;
    if(DEBUG_MODE==3)return wall?vec3(0.0):fract(vec3(0.41,0.67,0.27)*h.y);
    if(DEBUG_MODE==4)return vec3(float(steps)/80.0);
    if(DEBUG_MODE==5)return vec3(bloom);
    if(DEBUG_MODE==6)return vec3(vis);
    return tonemapAgXPunchy(c*1.24/(1.0+0.25*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=mod(iTime,3.0)*TAU/3.0;
    vec3 c=vec3(0.0);
    for(int i=0;i<AA*AA;i++){
        vec2 jitter=(vec2(i%AA,i/AA)+0.5)/float(AA)-0.5;
        c+=shoot((2.0*(fragCoord+jitter)-iResolution.xy)/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1.0);
}
