// Low tide • Pecten
// @render time=2.65
#define DEBUG_MODE 0
const float cycle=6.2831853;
float probe(vec3 n,vec3 l){
    vec4 a,b,c,d;
    float e,f;
    shBasisL2(l,a,b,e);
    shBasisL2(n,c,d,f);
    return max(0.0,3.14159265*(a.x*c.x+2.0*dot(a.yzw,c.yzw)/3.0+0.25*(dot(b,d)+e*f)));
}
// Local coordinates start at the hinge. The fan grows in the +Y direction.
vec4 valve(vec2 p){
    float r=length(p);
    float a=atan(p.x,max(p.y,0.0001));
    float phase=a*49.0+0.48*sin(14.0*a)+0.32*sin(7.0*a+3.0*r);
    float rib=0.5+0.5*cos(phase);
    float u=length((p-vec2(0,0.644))*vec2(0.92,1.0));
    float edge=0.772-u+0.037*(rib-0.5)+0.003*sin(123.0*r+a);
    float side=p.y-0.77*abs(p.x)+0.016*sin(7.0*p.x);
    edge=min(edge,side);
    // Flared auricles and rounded hinge lip
    float wing=min(0.37-abs(p.x)-0.38*p.y+0.025*sin(8.0*p.x),
                   min(p.y+0.009,0.255-0.28*abs(p.x)-p.y));
    wing=min(wing,.335-abs(p.x)+.64*p.y);
    wing+=.006*sin(59.0*p.x+22.0*p.y)+.003*sin(122.0*p.y);
    edge=max(edge,wing);
    float mask=smoothstep(0.04,0.38,r)*smoothstep(-0.03,0.16,side);
    float h=0.37*sqrt(max(0.0,1.0-u*u/0.63))*smoothstep(-0.16,0.45,side);
    h+=0.071*mask*mix(rib, smoothstep(0.08,0.8,rib),0.33)*min(r,1.0);
    h=mix(.046+.006*sin(100.0*p.y+11.0*p.x),h,smoothstep(-.14,.15,side));
    h+=0.043*exp(-1400.0*(p.y-0.039)*(p.y-0.039));
    h*=0.55+0.45*smoothstep(0.0,0.048,edge);
    return vec4(edge,h,r,rib);
}
// Mantle growth layers carry both mineral colour and surface relief.
vec4 mineral(vec2 p){
    vec4 s=valve(p);
    float a=atan(p.x,max(p.y,0.001));
    float g=s.z-0.015*s.w*s.z+0.19*a*a*s.z;
    float grain=valueNoise(p*128.0);
    float fault=valueNoise(vec2(a*43.0,g*19.0));
    g+=0.009*fault+0.003*grain;
    float seam=sin(124.0*g+3.0*sin(11.0*g)+0.8*sin(39.0*g));
    float flake=pow(0.5+0.5*seam,5.0);
    float stria=valueNoise(vec2(166.0*a,14.0*g));
    float layer=valueNoise(vec2(g*105.0,3.0*a));
    float blush=valueNoise(vec2(a*12.0,7.0*g))+0.27*valueNoise(vec2(48.0*a,g*14.0))+0.24*sin(17.0*g+sin(3.0*a));
    float dye=blush+0.17*stria+0.13*layer+0.09*grain;
    vec3 rust=mix(vec3(.22,.019,.017),vec3(.92,.21,.054),clamp(.22+0.43*s.w+0.32*sin(8.0*g)+0.19*fault,0.0,1.0));
    vec3 ivory=mix(vec3(.89,.46,.24),vec3(1.0,.91,.74),fault);
    vec3 c=mix(rust,ivory,smoothstep(.91,1.14,dye));
    c=mix(c,ivory,0.61*(1.0-smoothstep(.0,.028,s.x))+.29*(1.0-smoothstep(.0,.3,s.z)));
    c=mix(c,vec3(.34,.085,.035)*(.68+grain*.61),.84*(1.0-smoothstep(.02,.115,p.y)));
    float fade=smoothstep(.12,.5,s.z);
    c*=.63+.29*grain+.24*layer+.16*flake;
    return vec4(c,s.y+fade*(.0022*flake+.0016*stria+.0015*layer)+.0012*grain);
}
// Broken beach aggregate. Each grain occupies a bounded cell with a
// displaced centre, a mineral class, a fracture plane and a lee shadow.
void gravel(vec2 localPoint, vec2 p, float freq, float density, float clearance, vec3 L,
            inout vec3 n,inout vec3 albedo,inout float ao,inout float shine){
    vec2 u=freq*p;
    vec2 id=floor(u);
    vec2 seed=hash22(id);
    if(seed.x>density)return;
    vec2 rnd=hash22(id+91.0);
    float radius=.084+.186*rnd.x*rnd.x;
    if(clearance*freq<2.1 && valve((id+.5-(seed.yx-.5)*(.76-2.0*radius))/freq-(p-localPoint)).x> -1.52*radius/freq)return;
    vec2 q=(fract(u)-.5+(seed.yx-.5)*(.76-2.0*radius))/radius;
    float a=rnd.y*cycle;
    vec2 axis=vec2(cos(a),sin(a));
    vec2 across=vec2(-axis.y,axis.x);
    float aspect=1.1+seed.y;
    vec2 v=vec2(dot(q,axis),dot(q,across)*aspect);
    float r=length(v)+.08*sin(4.0*v.x+2.0*v.y)*sin(3.0*v.y);
    float cover=1.0-smoothstep(.7,1.48,length(q+.31*L.xy));
    ao*=1.0-.78*cover;
    if(r<1.0){
        float grain=valueNoise(p*117.0);
        float k=hash12(id+24.0);
        vec3 stone=mix(vec3(.016,.036,.041),vec3(.15,.093,.058),k);
        if(k>.73)stone=mix(vec3(.32,.19,.081),vec3(.83,.72,.54),seed.y);
        float vein=abs(v.y+(rnd.x-.5)*1.65*v.x+grain*.33-seed.y+.27);
        albedo=stone*(.55+.77*grain)+.12*smoothstep(.53,.88,rnd.y)*(1.0-smoothstep(.0,.13,vein));
        n=normalize(vec3(axis*v.x+across*v.y*aspect+.26*(hash22(id+42.0)-.5),1.32*sqrt(1.02-r*r)));
        ao=.91-.35*r*r;
        shine=.32;
    }
}
// Refracted surface light, warped by two crossing wave trains
float pool(vec2 p,float t){
    vec2 w=p*3.6;
    w+=0.68*sin(w.yx*1.2+vec2(t,-t))+0.25*sin(w.yx*2.7-t);
    float v=sin(w.x+.8*cos(t))+sin(w.y+.7*sin(t))+.52*sin(w.x+w.y+t);
    return .43+.58*smoothstep(-1.1,0.55,v)+1.75*exp(-13.0*v*v);
}
vec3 render(vec2 uv,float t){
    vec2 p=mat2(.806,-.592,.592,.806)*(uv+vec2(.11,-.015))+vec2(0.0,.79);
    vec4 s=valve(p);
    vec3 L=normalize(vec3(-.82+.64*sin(t),.54+.59*cos(t),.72));
    vec3 V=vec3(0,0,1);
    vec3 n,albedo;
    float ao=1.0,shine=0.0,vis=1.0,h=0.0;
    if(s.x>0.0){
        vec2 e=vec2(0.002,0.0);
        n=normalize(vec3(mineral(p-e).w-mineral(p+e).w,mineral(p-e.yx).w-mineral(p+e.yx).w,0.004));
        albedo=mineral(p).rgb;
        ao=.66+.34*s.w;
        shine=.42;
        h=s.y;
    }else{
        vec3 sand=valueNoiseD(p*196.0);
        float drift=valueNoise(p*4.7);
        vec3 grit=valueNoiseD(p*77.0);
        n=normalize(vec3(sand.yz*.22+grit.yz*.25,1.0));
        albedo=mix(vec3(.005,.013,.019),vec3(.049,.081,.085),drift*drift);
        albedo*=.26+1.18*sand.x+.56*grit.x;
        ao=.12+.88*smoothstep(0.0,.15,-s.x);
        shine=.065;
        gravel(p,p+5.0,20.0,.26,-s.x,L,n,albedo,ao,shine);
        gravel(p,p-3.0,6.5,.25,-s.x,L,n,albedo,ao,shine);
        gravel(p,p+1.28,2.4,.31,-s.x,L,n,albedo,ao,shine);
    }
    // Height-field horizon and widening penumbra
    for(int i=1;i<=23;i++){
        float d=.008*float(i)+.0011*float(i*i);
        vec4 q=valve(p+L.xy*d);
        float spread=.006+.22*d;
        float blocker=min(q.x,q.y-h-d*L.z);
        vis=min(vis,1.0-smoothstep(-spread,spread,blocker));
    }
    float flux=pool(p+L.xy*(.57-h)/L.z,t);
    vec3 key=vec3(2.45,2.13,1.65)*probe(n,L)*flux*vis;
    vec3 fill=vec3(.18,.55,.78)*probe(n,normalize(vec3(1,-.7,.7)));
    vec3 light=key+fill+vec3(.048,.082,.095);
    float nh=max(dot(n,normalize(L+V)),0.0);
    vec3 col=ao*(light*albedo+vis*flux*shine*(pow(nh,85.0)+.22*pow(nh,16.0)));
    col+=ao*vec3(.084,.21,.27)*pow(1.0-n.z,3.0);
    if(DEBUG_MODE==2)return 0.5+0.5*n;
    if(DEBUG_MODE==6)return light*0.4;
    return tonemapAgX(col*1.18*exp(-.37*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        sum+=render(uv,cycle*fract(iTime/3.0));
    }
    fragColor=vec4(linearToSrgb(sum*.25),1);
}
