// Heather honey
// @render time=0.35
#define DEBUG_MODE 0
const float blendWidth=.26;
float phase,tilt,lift,flow;
vec3 woodSpace(vec3 p){
    p.xy-=vec2(-.18,lift);
    p.xy=mat2(cos(tilt),-sin(tilt),sin(tilt),cos(tilt))*p.xy;
    return p;
}
// Turned beech, including both neighbors at the changing radius.
float ring(vec3 q,float i){
    float x=.24*i;
    float radius=.44-.26*x*x;
    vec2 v=vec2(abs(q.x-x)-.039,length(q.yz)-radius+.052);
    return length(max(v,0.))+min(max(v.x,v.y),0.)-.052;
}
float spindle(vec3 q){
    float i=clamp(floor(q.x/.24),-3.,2.);
    float stem=sdCapsule(q,vec3(-.63,0,0),vec3(3,0,0),.135);
    float collar=length(vec2(q.x-.95,length(q.yz)-.135))-.04;
    return min(min(stem,collar),min(ring(q,i),ring(q,i+1.)));
}
vec2 axisOffset(vec3 p){
    return p.xz+vec2(.676-.023*sin(phase-2.+3.*p.y),.012*cos(phase+4.*p.y));
}
float nectar(vec3 p,vec3 q){
    float h=p.y+.71;
    // The radius pulse travels downward while the impact wave travels outward.
    vec2 v=axisOffset(p);
    float w=cos(26.18*q.x);
    float edge=q.y+.022+.025*w+.044*sin(5.*q.x+phase)+.17*q.x;
    float radial=length(vec2(max(abs(q.x)-.58,0.),length(q.yz)));
    float shell=radial-.511+.20*q.x*q.x-.006*w-.012*sin(12.*q.x+flow);
    float coat=-sminCubic(-shell,-edge,.19);
    float stream=length(v)-.063-.018*cos(flow+10.*h)-.26*h*h;
    stream=max(stream,p.y+.015);
    float film=sminCubic(coat,stream,blendWidth);
    float d=length(v);
    float pool=h-.009*sin(19.*d-flow+1.)*exp(-2.15*d);
    return sminCubic(film,pool,.32);
}
vec2 map(vec3 p){
    vec3 q=woodSpace(p);
    float a=spindle(q),b=nectar(p,q);
    return vec2(min(a,b),a<b?1.:2.);
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.00045,0);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
}
float sqrH(float x){return x*x;}
vec3 orchard(vec2 uv){
    vec2 st=uv+vec2(.009*sin(phase),0);
    float sky=fbm(st*2.2+3.,4);
    vec3 c=mix(vec3(.002,.006,.008),vec3(.057,.145,.132),smoothstep(-.32,.55,sky))*(.5+.45*uv.y);
    for(int i=0;i<36;i++){
        vec3 a=hash33(vec3(i,4,9));
        float d=length(st-(a.xy-.5)*vec2(4.,2.3));
        float radius=.026+.11*a.z;
        c+=vec3(.98,.65,.23)*(.02+.14*a.z)*(1.-smoothstep(.75,1.32,d/radius))*smoothstep(-.47,.3,uv.y);
    }
    return c;
}
// Windows, flag and low amber rim reflected in the film.
vec3 studio(vec3 r){
    float x=dot(r,normalize(vec3(-.67,.55,.5)));
    float y=dot(r,normalize(vec3(.74,.15,.65)));
    float a=abs(r.y-.56-.12*r.x);
    float b=abs(r.x-.78+.12*r.y);
    vec3 c=vec3(.35,.52,.61)*smoothstep(.08,.87,r.y);
    c+=vec3(1.,.94,.81)*smoothstep(.55,.9,x)*(14.*exp(-sqrH(a/.074))+4.*exp(-sqrH((a-.14)/.025)));
    c+=vec3(1.,.78,.49)*smoothstep(.61,.87,y)*13.*exp(-sqrH(b/.052));
    c+=vec3(1.,.46,.085)*smoothstep(.05,.98,-r.z)*(.012+6.*exp(-sqrH((r.y-.37)/.18)-sqrH((r.x-.31)/.115)));
    // Slanted soft strip across the front and a low window in the pool.
    float strip=r.y+.27+.23*r.x;
    c+=vec3(1.,.84,.62)*smoothstep(.12,.72,r.z)
        *(5.4*exp(-sqrH(strip/.052))+1.55*exp(-sqrH(strip/.19)))*smoothstep(.18,.84,-r.x+.56);
    c+=vec3(1.,.61,.25)*smoothstep(.6,.97,-r.z)*
        (2.3*exp(-sqrH((r.x+.155)/.091)-sqrH((r.y-.39)/.081))+
        .54*exp(-sqrH((r.x+.12)/.31)-sqrH((r.y-.33)/.15)));
    return c;
}
float occlusion(vec3 p,vec3 n){
    float ao=1.;
    for(int j=1;j<=4;j++){
        float d=.014*float(j*j);
        ao-=.26*(1.-clamp(map(p+n*d).x/d,0.,1.));
    }
    return clamp(ao,.08,1.);
}
vec3 timber(vec3 p,vec3 n,vec3 rd){
    vec3 q=woodSpace(p);
    vec3 cells=q*vec3(3,12,12);
    float swirl=valueNoise(cells);
    float cut=length(q.yz+vec2(.16,.24))+.022*swirl+.012*sin(4.*q.x);
    float rings=fract(41.*cut);
    float fiber=valueNoise(q*vec3(8,113,113)+swirl*1.5);
    float pore=valueNoise(q*vec3(42,210,210));
    float grain=.48+.57*fiber+.24*pore+.32*swirl-.27*exp(-sqrH((rings-.75)/.136));
    vec3 albedo=mix(vec3(.24,.071,.018),vec3(.85,.46,.182),smoothstep(.42,1.55,grain));
    vec3 l=normalize(vec3(-.65,.8,.24));
    float light=max(dot(n,l),0.);
    float shadow=1.;
    for(int j=1;j<=9;j++){
        float t=.022*float(j*j);
        shadow=min(shadow,clamp(3.*spindle(woodSpace(p+n*.005+l*t))/t,0.,1.));
    }
    float ao=occlusion(p,n);
    float spec=pow(max(0.,dot(n,normalize(l-rd))),24.)*(.07+.21*pore);
    return ao*(albedo*(vec3(.235,.26,.29)*(.55+.45*n.y)+vec3(1.5,1.29,1.)*light*shadow
        +vec3(1.,.36,.053)*max(-n.y,0.)*.85)+spec*shadow);
}
vec3 qBubble(vec3 p){
    vec3 q=woodSpace(p);
    return vec3(q.xy*18.+vec2(.14*sin(phase),.26*cos(phase)),0.);
}
vec3 amber(vec3 p,vec3 n,vec3 rd){
    vec3 r=reflect(rd,n),t=refract(rd,n,.672);
    float f=.039+.961*pow(1.-clamp(-dot(rd,n),0.,1.),5.);
    float ao=.17+.83*occlusion(p,n);
    vec3 reflected=studio(r)*ao;
    // Broken reflection of the ribs, stretched by the wave normals.
    if(p.y<-.57 && r.y>0.){
        float start=.018;
        for(int j=0;j<48;j++){
            vec3 hit=p+r*start;
            float d=map(hit).x;
            if(d<.001){
                vec3 hn=normalAt(hit);
                reflected=mix(reflected,vec3(.093,.022,.002)+.20*studio(reflect(r,hn)),.91);
                break;
            }
            if(hit.z< -1. || hit.y>1.)break;
            start+=.79*d;
        }
    }
    float dist=.003;
    vec3 transmitted=vec3(.11,.035,.005);
    for(int i=0;i<44;i++){
        vec3 pos=p+t*dist,q=woodSpace(pos);
        float wood=spindle(q),air=-nectar(pos,q);
        if(wood<.0006){
            transmitted=vec3(.64,.175,.012)*(.65+.48*valueNoise(q*vec3(10,125,125)));
            break;
        }
        if(air<.0006){
            vec3 back=normalAt(pos);
            vec3 outRay=refract(t,-back,1.488);
            float beam=max(0.,dot(outRay,normalize(vec3(-.4,.31,-1))));
            transmitted=vec3(1.,.74,.32)*(.045+.62*pow(beam,5.)+2.*pow(beam,40.));
            transmitted+=studio(outRay)*.28;
            // Finite angular spread close to the critical angle.
            vec3 bounce=reflect(t,back);
            vec3 internal=vec3(.37,.127,.012)*(.36+.58*bounce.y*bounce.y)+.09*studio(bounce);
            transmitted=mix(internal,transmitted,smoothstep(.741,.88,dot(t,back)));
            break;
        }
        dist+=.72*min(wood,air);
        if(dist>1.1)break;
    }
    // Entrained air close to the surface, drifting with the coating.
    vec3 local=qBubble(p+t*.025);
    vec3 id=floor(local);
    vec3 seed=hash33(id);
    vec2 xy=fract(local.xy)-.23-.54*seed.xy;
    float rad=.045+.135*seed.z*seed.z*seed.z;
    float bubble=(1.-smoothstep(rad-.034,rad+.035,length(xy)))*smoothstep(.44,.84,seed.z)
        *smoothstep(.025,.056,dist)*smoothstep(-.61,-.44,p.y)*smoothstep(.15,.48,n.z);
    vec3 volume=transmitted*exp(-vec3(.74,3.6,16.)*dist);
    volume=mix(volume,vec3(.085,.018,.001)+vec3(.67,.22,.02)*smoothstep(.53,.91,length(xy)/rad)+vec3(1.9,1.24,.6)*exp(-6.*sqrH(length(xy/rad-vec2(-.32,.51)))),bubble*.65);
    return mix(volume,reflected,f)+vec3(.021,.002,.0001)*ao;
}
vec3 scene(vec2 uv){
    vec3 rd=normalize(vec3(uv.x*.133,uv.y*.133-.305,-1));
    vec3 p=vec3(0,2.35,7.7)+rd*5.;
    vec2 m;
    for(int i=0;i<190;i++){
        m=map(p);
        if(m.x<.0002||p.z< -3.2)break;
        p+=rd*m.x*.68;
    }
    vec3 bg=orchard(uv);
    if(m.x>.0009||p.z< -3.2)return bg;
    vec3 n=normalAt(p);
    if(DEBUG_MODE==2)return n*.5+.5;
    if(DEBUG_MODE==3)return m.y==1.?vec3(1):vec3(.5,.1,.02);
    vec3 c=m.y==1.?timber(p,n,rd):amber(p,n,rd);
    return mix(c,bg,smoothstep(.12,3.2,-p.z)*smoothstep(.54,.69,-p.y));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*mod(iTime,3.)/3.;
    tilt=.255+.028*sin(phase);
    lift=.27+.043*cos(phase);
    flow=phase*2.;
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(float(i)-1.5,float((i*2+1-i/2)%4)-1.5)*.25;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        sum+=tonemapACES(scene(uv));
    }
    fragColor=vec4(linearToSrgb(sum*.25),1.);
}
