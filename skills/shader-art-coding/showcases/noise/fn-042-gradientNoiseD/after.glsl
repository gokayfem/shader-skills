// Sepia • light through the shallows
// @render time=0.18
#define DEBUG_MODE 0
#define AA 4
const float relief=1.0;
const float exposure=1.18;
float grain(vec2 p){return gradientNoise(vec3(p,3.71));}
float bell(float x){return exp(-x*x);}

// Pigment sacs with variable expansion, a dark core and a pale collar.
vec3 sacs(vec2 p,float expansion){
    vec2 id=floor(p);
    vec3 best=vec3(2.,0.,0.);
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 cell=id+vec2(i,j);
        vec2 h=hash22(cell);
        vec2 v=p-cell-.12-.76*h;
        float d=length(v)/(.56+.48*h.y);
        if(d<best.x)best=vec3(d,h);
    }
    float radius=.09+.32*expansion;
    return vec3(1.-smoothstep(radius-.07,radius+.07,best.x),
                bell((best.x-radius)*9.),best.y);
}

// Displacement is evaluated on a curved chart. Pull back the full XYZ
// gradient to the two surface tangents before adding the orbital folds.
vec3 mantle(vec2 q,float d,vec2 dr,vec4 broad,float t,float light){
    vec3 p=vec3(q,.7*d+.012*sin(t+q.x*3.));
    vec4 m=gradientNoiseD(p*17.);
    vec4 f=gradientNoiseD(p*63.);
    vec4 g=gradientNoiseD(p*156.);
    vec3 G=.36*m.yzw+.16*f.yzw+.085*g.yzw;
    vec2 slope=G.xy+G.z*(.7*dr+vec2(.036*cos(t+q.x*3.),0.));
    float fold=d+.024*m.x;
    float ridge=2.65*bell((d-.026)*27.)-1.65*bell((d-.129)*15.);
    ridge+=.56*sin(48.*fold+1.3)*exp(-max(0.,d)*3.2);
    slope=relief*(slope+.34*broad.yz)+dr*ridge-q*vec2(.48,.66);
    vec3 n=normalize(vec3(-slope,1.));
    if(DEBUG_MODE==2)return n*.5+.5;
    float band=.5+.5*cos(14.*q.x+6.*q.y+4.*broad.x+1.2*m.x);
    float expand=smoothstep(-.55,.47,broad.x+.27*m.x+.24*sin(t-3.*q.x)+.25*band);
    vec3 sac=sacs(q*37.+broad.x*1.8,expand);
    vec3 freckles=sacs(q*81.+m.x,.48);
    vec3 base=mix(vec3(.63,.37,.19),vec3(.18,.041,.019),expand);
    base=mix(base,vec3(.024,.012,.015),.77*sac.x);
    base+=vec3(.32,.12,.024)*sac.y*sac.z;
    base*=1.+.47*f.x+.28*g.x-.48*freckles.x;
    float pearl=smoothstep(.06,.4,m.x+.32*f.x-.31*band+.21*broad.x);
    base=mix(base,vec3(.32,.95,.88),pearl*(.52+.48*freckles.z));
    vec3 L=normalize(vec3(-.61,.86,.33));
    vec3 H=normalize(L+vec3(0,0,1));
    float key=max(0.,.24+.76*dot(n,L));
    float rim=max(0.,dot(n,normalize(vec3(.85,.38,.1))));
    float wet=pow(max(0.,dot(n,H)),64.);
    float ao=.06+.94*smoothstep(-.01,.062,d);
    ao*=1.-.56*bell((fold-.206)*19.);
    vec3 c=base*(vec3(.065,.11,.16)+key*light*vec3(1.,.77,.54));
    c+=vec3(.21,.71,1.21)*rim*(base+.28*rim*rim);
    c+=vec3(.62,.87,1.)*light*(.77*wet+1.8*wet*wet*wet);
    return c*ao;
}

vec3 lens(vec2 q,float d,float t,float light){
    vec2 u=q-vec2(.031*sin(t),.018*cos(t));
    float r=length(u*vec2(1.,1.39));
    u*=.94+.13*r*r;
    float x=u.x/.72;
    float bend=.21*cos(5.72*x)-.065+.075*x*x;
    float wave=grain(u*10.);
    float dilation=.5-.5*sin(t-.53);
    float y=u.y-bend*(.69-.25*dilation);
    float aperture=.052+.082*dilation+.15*x*x;
    float k=length(vec2(x,y/aperture))-.99+.038*wave+.011*grain(u*64.);
    float edge=k*aperture;
    // Fibrous fan anchored along the pupillary margin
    vec2 fan=vec2(u.x/(.65+.55*r),u.y);
    fan.x+=.036*wave+.009*grain(u*33.);
    float fibers=grain(fan*vec2(42.,9.))+.62*grain(fan*vec2(122.,25.));
    float dust=grain(u*124.)+.56*grain(u*237.);
    float curl=grain(u*19.)+.46*grain(u*43.);
    float fleck=smoothstep(.12,.48,curl+.35*fibers+.53*dust);
    vec3 c=mix(vec3(.092,.038,.016),vec3(1.08,.59,.16),
               smoothstep(-.55,.41,fibers+.35*wave+.32*dust));
    c=mix(c,vec3(.55,.77,.55),fleck*.71);
    c*=.71+.21*sin(46.*r+3.*curl+fibers)+.16*wave;
    c*=.24+.76*smoothstep(.003,.06,edge+.019*curl);
    c+=vec3(1.2,.73,.25)*bell((edge-.012-.006*curl)*192.)*(.62+fibers);
    c*=vec3(1.34,1.17,.91)*light*(.24+.76*smoothstep(-.13,.24,-q.y+.24*q.x));
    c=mix(vec3(.0013,.003,.0036),max(c,vec3(0.)),smoothstep(-.002,.002,edge));
    c*=smoothstep(-.01,.16,-d-.07*q.y);

    // Curved cornea reflecting a rippled canopy of light
    vec3 n=normalize(vec3(q*vec2(.97,1.28),sqrt(max(.04,1.-r*r))));
    vec3 R=reflect(vec3(0,0,-1),n);
    vec2 sky=R.xy+vec2(.042*cos(t),.044*sin(t));
    float rip=grain(sky*vec2(6.,19.)+vec2(sin(t),cos(t))*.44);
    rip+=.46*grain(sky*vec2(23.,64.));
    float line=sky.y+.1*sky.x+.14*rip;
    float window=smoothstep(.26,.44,line)*smoothstep(-.1,.29,R.z);
    float glint=bell((sky.x+.42)*3.)*bell((line-.66)*6.);
    glint*=smoothstep(.01,.33,R.z);
    vec3 water=vec3(.17,.54,.73)*(.024+.48*window)*(.74+rip);
    water+=vec3(.68,.92,1.)*glint*(.53+9.*smoothstep(.08,.36,rip));
    c+=water*light*smoothstep(0.,.09,-d);
    c+=vec3(.21,.55,.56)*bell((d+.023)*125.)*max(0.,-q.y+.16*wave);
    return max(c,vec3(0.));
}

vec3 portrait(vec2 p,float t){
    vec2 q=mat2(.984,.178,-.178,.984)*p+vec2(-.18,.01);
    float r=length(q*vec2(1.,1.4));
    vec2 dr=q*vec2(1.,1.96)/max(.001,r);
    vec4 broad=gradientNoiseD(vec3(4.1*q,1.7));
    vec4 crease=gradientNoiseD(vec3(q*28.,3.71));
    float d=r-.935+.07*broad.x+.009*crease.x;
    dr+=.287*broad.yz+.252*crease.yz;
    float light=1.05+.43*sin(t)+.32*cos(4.*q.x-3.*q.y-t+1.7*broad.x);
    light*=.38+.86*bell((q.x-.36*q.y+.28)*1.34);
    vec3 c=vec3(0.);
    if(DEBUG_MODE==2)return d>0.?mantle(q,d,dr,broad,t,light):vec3(.12);
    if(d<.005)c=lens(q,d,t,light);
    if(d>-.005)c=mix(c,mantle(q,d,dr,broad,t,light),smoothstep(-.005,.005,d));
    return c*exp(-.58*dot(p,p));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 offset=(vec2(i,j)+.5)/float(AA)-.5;
        vec2 p=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        // Disc of confusion grows along the receding mantle.
        float falloff=length((p-vec2(.18,-.02))*vec2(1.,1.34));
        float blur=0.024*smoothstep(.95,1.89,falloff);
        float idx=float(i*AA+j);
        float theta=2.39996*idx+6.283185*hash12(floor(fragCoord));
        p+=blur*sqrt((idx+.5)/float(AA*AA))*vec2(cos(theta),sin(theta));
        vec3 sampleColor=portrait(p,6.2831853*fract(iTime/3.));
        c+=DEBUG_MODE==2?sampleColor:tonemapAgXPunchy(exposure*sampleColor);
    }
    c/=float(AA*AA);
    fragColor=vec4(DEBUG_MODE==2?c:linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
