// PHANTOM | fluorite between a pair of lapidary jaws
// @render time=1.2
const float reach=.915; // small flats ground at the two contact vertices
const float bevel=.014;
const float ior=1.435;
float phase;
mat3 world;
mat2 twist(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float bell(float x){return exp(-x*x);}
float band(float x,float w,float aa){return 1.-smoothstep(w-aa,w+aa,abs(x));}

// Clip against the forward supports only. Keep the actual exit normal,
// including the twelve narrow polished edge facets.
void clipFace(vec3 p,vec3 d,vec3 n,float limit,inout float t,inout vec3 face){
    float v=dot(d,n);
    if(v>.00001){
        float s=(limit-dot(p,n))/v;
        if(s<t){t=s;face=n;}
    }
}
float leave(vec3 p,vec3 d,out vec3 face){
    float t=100.;
    face=vec3(sign(d.x),0,0);
    if(abs(d.x)>.00001)t=(reach-sign(d.x)*p.x)/abs(d.x);
    for(int i=0;i<8;i++){
        vec3 n=2.*vec3(i&1,(i>>1)&1,i>>2)-1.;
        clipFace(p,d,n,1.,t,face);
        if(i<4){
            vec3 e=vec3(n.xy,0);
            clipFace(p,d,e,1.-bevel,t,face);
            clipFace(p,d,e.yzx,1.-bevel,t,face);
            clipFace(p,d,e.zxy,1.-bevel,t,face);
        }
    }
    face=normalize(face);
    return max(0.,t);
}
float stone(vec3 p){
    vec3 q=abs(p);
    vec3 edges=q+q.yzx;
    return max(max(sdOctahedron(p,1.),q.x-reach),
               (max(edges.x,max(edges.y,edges.z))-1.+bevel)*.70710678);
}
// Rounded tapered shanks, two relief cuts and a ribbed grip.
float jaw(vec3 p){
    float x=abs(p.x)-reach;
    float w=.132+.147*x+.025*smoothstep(.29,.43,x);
    float cut=.011*bell((x-.19)/.013)+.005*bell((x-.23)/.009);
    float ribs=.004*smoothstep(.47,.5,x)*(.5+.5*cos(108.*x));
    // A soft crown keeps a long moving reflection on the filed face.
    float crown=.28*p.y*p.y/max(w,.08);
    vec3 b=vec3(-x,abs(p.y)-w+ribs,abs(p.z)-.83*w+crown+.09*ribs)+.034+cut;
    return length(max(b,0.))+min(max(b.x,max(b.y,b.z)),0.)-.034;
}
vec3 normalAt(vec3 p,bool g){
    vec3 h=vec3(.002,0,0);
    if(g)return normalize(vec3(stone(p+h)-stone(p-h),stone(p+h.yxy)-stone(p-h.yxy),stone(p+h.yyx)-stone(p-h.yyx)));
    return normalize(vec3(jaw(p+h)-jaw(p-h),jaw(p+h.yxy)-jaw(p-h.yxy),jaw(p+h.yyx)-jaw(p-h.yyx)));
}
vec3 studio(vec3 d,vec3 p,float blur){
    vec3 r=world*normalize(d+.52*p/max(1.,length(p)));
    r.yz=twist(.045)*r.yz;
    vec3 c=vec3(.018,.03,.05)+vec3(.31,.48,.61)*smoothstep(.08,.9,r.y);
    c+=vec3(4.,5.,6.)*band(r.y-.59+.21*r.x,.135,.052+blur)*smoothstep(-.5,.4,r.z);
    c+=vec3(9.,7.,4.)*band(r.x+.55,.07,.04+blur)*smoothstep(-.15,.6,r.y);
    c+=vec3(.98,.51,.29)*bell((r.y+.7+.16*r.x)/(.145+blur));
    c+=vec3(.13,.55,.78)*smoothstep(.27,.97,-r.z);
    c+=vec3(3.,4.,4.)*bell((r.x-.24)/.104)*smoothstep(.6,.95,-r.z);
    return c;
}
vec3 metal(vec3 p,vec3 d){
    float x=abs(p.x)-reach;
    vec3 n=normalAt(p,false);
    // Wrap file marks around the crown without stretching across a corner.
    vec2 uv=vec2(p.x,.17*atan(p.y,max(.00001,p.z)));
    float scratch=bell((fract(uv.y*18.+.8*p.x+.065*valueNoise(uv*19.))-.5)/.034)
                 *smoothstep(.44,.75,valueNoise(uv*24.));
    vec3 grain=valueNoiseD(uv*vec2(16.,285.));
    float stain=valueNoise(uv*17.)*.6+valueNoise(uv*59.)*.4;
    vec3 m=normalize(n+vec3(.013*grain.y,.043*grain.z,-.022*grain.z));
    vec3 r=reflect(d,m);
    float ao=.21+.79*smoothstep(.0,.31,x+.32*length(p.yz));
    float pits=smoothstep(.62,.91,valueNoise(uv*146.)*.65+.35*stain);
    vec3 brass=mix(vec3(.67,.335,.105),vec3(.20,.112,.055),smoothstep(.48,.94,stain));
    brass*=.69+.58*stain-.67*pits;
    vec3 col=studio(r,p,.043)*brass+vec3(.068,.045,.022)*max(m.y+.35,0.);
    col*=.74+.46*grain.x-.46*scratch;
    col+=scratch*vec3(.14,.093,.049);
    col*=1.-.54*bell((x-.19)/.012);
    float shade=smoothstep(.0,.09,stone(p+.095*vec3(-sign(p.x),.35,.01)));
    return col*ao*(.55+.45*shade)*(1.-.57*smoothstep(.64,1.39,x));
}
// A pair of torn cleavage veils. Sample in object space at the actual
// intersection along each refracted segment.
vec3 veil(vec3 p,vec3 d,float t,vec3 n,float h){
    float v=dot(n,d);
    if(abs(v)<.001)return vec3(0);
    float u=(h-dot(n,p))/v;
    if(u<0.||u>t)return vec3(0);
    vec3 q=p+u*d;
    vec2 a=vec2(q.x-q.y,q.z+.53*q.x);
    vec2 split=twist(h*5.)*a;
    split*=vec2(2.4,8.5);
    float f=fbm(split,5);
    float edge=f-.19+.18*q.x;
    float fracture=smoothstep(.22,.76,valueNoise(split*1.48));
    float flake=valueNoise(a*vec2(62.,183.));
    float torn=smoothstep(-.14,.19,edge)*(.065+1.4*pow(max(0.,flake),5.))+.17*bell(edge/.036)*fracture;
    float z=sdOctahedron(q,.69)+.009*f;
    torn+=(.12+.32*fracture)*bell(z/.007)+.12*bell((z+.034)/.005);
    return vec3(.68,.94,1.)*torn*(.28+2.*v*v);
}
vec3 crystal(vec3 p,vec3 d){
    vec3 n=normalAt(p,true);
    vec2 a=vec2(p.x-p.z,p.y-p.z);
    float etch=fbm(a*13.,4);
    vec2 plane=vec2(p.x*n.x-p.y*n.y,p.z*n.z);
    float frost=smoothstep(.38,.78,etch+.32*valueNoise(plane*96.));
    float steps=bell((fract(plane.y*57.+.19*etch)-.5)/.135);
    float worn=1.-smoothstep(.0,.068,min(abs(p.x),min(abs(p.y),abs(p.z))));
    float scuff=(.055+.25*steps)*frost+.095*worn*valueNoise(a*174.);
    float fres=.034+.966*pow(clamp(1.+dot(n,d),0.,1.),5.);
    vec3 c=studio(reflect(d,n),p,.026)*(fres+.021*etch)+scuff*vec3(.72,.92,1.);
    d=refract(d,n,1./ior);
    vec3 energy=vec3(1.-fres);
    for(int i=0;i<7;i++){
        float t=leave(p,d,n);
        vec3 middle=p+.5*t*d;
        float zone=sdOctahedron(middle,.65);
        vec3 absorb=mix(vec3(2.25,.25,.68),vec3(1.58,1.77,.49),smoothstep(-.1,.08,zone));
        vec3 att=exp(-t*absorb);
        vec3 haze=veil(p,d,t,vec3(1,1,-1)*.57735,.16)+veil(p,d,t,vec3(-1,1,1)*.57735,-.235);
        c+=energy*(sqrt(att)*haze+(1.-att)*vec3(.004,.026,.044));
        energy*=att;
        p+=t*d;
        if(abs(n.x)>.99){c+=energy*vec3(.42,.185,.04);break;}
        vec3 outRay=refract(d,-n,ior);
        if(dot(outRay,outRay)>.1){
            float F=.034+.966*pow(max(0.,1.-dot(outRay,n)),5.);
            c+=energy*(1.-F)*studio(outRay,p,.024);
            energy*=F;
            if(energy.g+energy.b<.085)break;
        }
        d=reflect(d,n);
    }
    return c;
}
vec3 bench(vec2 uv){
    vec2 q=uv+vec2(.04*cos(phase),.025*sin(phase));
    vec3 bg=vec3(.011,.025,.038)+vec3(.075,.142,.18)*bell((q.x+.95+.49*q.y)/.56)*bell((q.y-.45)/.89);
    for(int i=0;i<19;i++){
        vec2 id=vec2(i,36);
        vec2 loc=(hash22(id)-.5)*vec2(4.,2.4);
        float r=.026+.111*hash12(id+3.);
        float s=length(q-loc);
        bg+=vec3(.74,.31,.085)*pow(hash12(id+8.),3.)*(.35*band(s,r,.046)+.14*bell((s-r)/.035));
    }
    return bg*exp(-.42*dot(q,q));
}
vec3 scene(vec2 uv){
    float angle=-.32-.041*cos(phase);
    vec2 q=twist(angle)*uv;
    vec3 ro=vec3(0,0,5.8),rd=normalize(vec3(q*1.11,-5.8));
    mat2 yaw=twist(.275+.108*cos(phase));
    ro.xz=yaw*ro.xz;rd.xz=yaw*rd.xz;
    mat2 roll=twist(.39+.172*sin(phase));
    ro.yz=roll*ro.yz;rd.yz=roll*rd.yz;
    vec3 up=vec3(0,1,0);
    up.yz=roll*up.yz;

    // Undo the object's rotation for the fixed light rig.
    vec3 side=vec3(yaw[0].x,0.,yaw[0].y);
    side.yz=roll*side.yz;
    world=transpose(mat3(side*cos(angle)+up*sin(angle),up*cos(angle)-side*sin(angle),cross(side,up)));
    float t=4.25;
    for(int i=0;i<104;i++){
        vec3 p=ro+t*rd;
        float a=stone(p),b=jaw(p);
        if(min(a,b)<.00008){
            if(a<b)return crystal(p,rd);
            return metal(p,rd);
        }
        t+=min(a,.71*b);
        if(t>7.4)break;
    }
    return bench(uv);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 off=vec2(.125,.375);
        off=twist(float(i)*1.5707963)*off;
        vec2 uv=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y;
        c+=.25*tonemapACES(scene(uv));
    }
    fragColor=vec4(linearToSrgb(c),1);
}
