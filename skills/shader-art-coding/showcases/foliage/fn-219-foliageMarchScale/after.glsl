// Copper rain | a hornbeam in the last light after a shower
// @render time=1.2
#define DEBUG_MODE 0
#define AA 2
const float span=3.22;
const vec2 anchorUV=vec2(-1.46,.66);
vec2 pose;
float press,phase;
float sq(float a){return a*a;}
float bell(float a){return exp(-a*a);}
float fb(vec2 u){
    return .49*valueNoise(u)+.28*valueNoise(2.15*u)+.15*valueNoise(5.2*u)+.08*valueNoise(11.1*u);
}
vec3 orchard(vec2 p){
    vec2 h=p+vec2(.018*sin(phase+p.y),0.);
    float m=.72*valueNoise(rot2(.7)*h*2.2)+.28*valueNoise(rot2(-.53)*h*4.2);
    float gap=bell(length((p-vec2(1.29,.64))*vec2(.77,1.)));
    vec3 c=mix(vec3(.002,.006,.009),vec3(.068,.166,.123),smoothstep(.35,.83,m));
    c+=vec3(.62,.54,.19)*gap*sq(m);
    for(int i=0;i<96;i++){
        float f=float(i);
        vec2 center=(hash22(vec2(f,37))-.5)*vec2(4.2,2.6);
        float r=.02+.19*hash11(f+120.);
        float d=length(h-center)/r;
        float blur=.12+.64*hash11(f+33.);
        float iris=(1.-smoothstep(1.-blur,1.+blur,d))*(.68+.32*d);
        c+=mix(vec3(.08,.21,.25),vec3(1,.74,.38),hash11(f+28.))*
           iris*sq(hash11(f+54.))*(.12+gap*2.2);
    }
    return c*(.39+.26*(p.y+1.));
}
// A bark cylinder turning away from the focal plane at the leaf scar.
vec3 twig(vec2 uv,vec3 bg){
    vec2 q=uv-anchorUV;
    float x=q.x+ .54*abs(q.y)-.09*q.y-.048*sin(6.*q.y);
    float w=.083-.044*q.y+.033*bell(q.y/.08)+.012*(fb(q*23.)-.5);
    float a=x/w;
    if(abs(a)>1.04)return bg;
    float b=sqrt(max(0.,1.-a*a));
    vec2 u=vec2(atan(a,b)*.13,q.y);
    float bark=fb(u*vec2(98.,16.)+fb(u*9.)*2.);
    float fleck=smoothstep(.63,.79,fb(u*vec2(39.,234.)));
    vec3 c=mix(vec3(.016,.007,.005),vec3(.28,.13,.059),bark*bark)+.12*fleck;
    c*=.19+.59*max(a,0.)+2.4*pow(max(a,0.),8.);
    c*=1.-.88*bell(length(q)/.085);
    vec2 scar=rot2(.39)*q/vec2(.061,.049);
    float ring=length(scar);
    float scale=bell((ring-.82)/.19);
    c+=vec3(.41,.123,.029)*scale*(.6+bark)*clamp(.46+.57*scar.y+.43*scar.x,0.,1.);
    return mix(c,bg,smoothstep(.975,1.025,abs(a)));
}
float widthAt(vec2 u){
    float t=(u.y-.52)/2.7;
    float s=clamp(t,0.,1.);
    float tooth=sin(83.*u.y+1.9*sin(9.*u.y)+3.*u.x);
    return 2.4*t*(1.-t)*(1.38-.86*t)+
        (.009*tooth+.013*sin(17.*u.y+5.*u.x)+.045*u.x)*sin(s*3.14159265);
}
float fold(vec2 u){
    u.x=clamp(u.x,-.68,.68);
    float a=abs(u.x);
    return .24*a+.068*sin(3.*u.y)+.049*sin(8.*u.y+4.*u.x)*u.x+
           .10*a*a*sin(13.*u.y-7.*a)+.007*sin(29.*(u.y-.74*a));
}
vec3 rest(vec3 p){
    return foliageRestPoint(p,vec3(0),mat3(1),span,pose,press);
}
vec2 distances(vec3 q){
    float rib=length(vec2(q.x-fold(vec2(0.,q.z)),q.y))-(.031-.009*q.z);
    float blade=max(.47*(abs(q.x-fold(q.yz))-.006),.32*(abs(q.y)-widthAt(q.yz)));
    return max(vec2(rib*.79,blade),abs(q.z-span*.5)-span*.5);
}
float field(vec3 p){
    vec2 d=distances(rest(p));
    return min(d.x,d.y);
}
// Reticulate minor veins. Gap between the two nearest growth sites.
float lace(vec2 p){
    vec2 best=vec2(4.);
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 g=vec2(i,j);
        vec2 d=g+.13+.74*hash22(floor(p)+g)-fract(p);
        float v=dot(d,d);
        best=vec2(min(v,best.x),min(best.y,max(v,best.x)));
    }
    return 1.-smoothstep(.0,.125,sqrt(best.y)-sqrt(best.x));
}
vec3 pigment(vec2 u,out float bump){
    float a=abs(u.x);
    float edge=widthAt(u)-a;
    float b=u.y-.65*a-.44*a*a+.038*sign(u.x);
    b+=.021*sin(9.*b+3.*u.x)+.008*valueNoise(u*19.);
    float x=fract(b*4.65);
    float v=min(x,1.-x);
    float thick=.012+.028*exp(-a*6.);
    float vein=bell(v/thick);
    float fork=abs(fract(a*19.+.63*abs(x-.5)+.29*valueNoise(u*18.))-.5);
    float net=lace(vec2(a,b)*vec2(48.,29.)+.45*valueNoise(u*19.));
    float m=fb(u*5.7)+.24*fb(u*41.)+.12*valueNoise(u*167.);
    float stain=fb(u*22.)+.08*valueNoise(u*127.)+.18*bell(edge/.054);
    float gold=smoothstep(.51,.86,m+.12*bell(edge/.082)+.096*bell(v/.19));
    vec3 c=mix(vec3(.24,.003,.001),vec3(1.07,.188,.002),gold);
    c*=.38+.86*m;
    c*=1.-.87*smoothstep(.71,.84,stain);
    c*=1.-.21*net-.24*bell(fork/.058);
    c*=1.-.67*vein;
    c+=vec3(.21,.064,.003)*(bell((v-thick*1.6)/.024)+1.5*bell(edge/.009));
    bump=.56*bell(v/.083)+vein+.14*net+.09*bell(fork/.09)+.43*m;
    return c;
}
// Spherical caps pin to material coordinates. Intersect them in camera
// space so the bending sheet cannot stretch the water into an ellipsoid.
vec3 rain(vec3 p,vec3 q,vec3 color,vec3 normal,float light){
    float closest=0.;
    vec3 water=color;
    for(int j=0;j<48;j++){
        float id=float(j);
        vec2 seed=hash22(vec2(id,103.));
        float z=.96+1.80*(floor((id-4.)/4.)+.5+.44*(seed.x-.5))/11.;
        float y=(mod(id,4.)-1.5+.48*(seed.y-.5))*widthAt(vec2(0,z))*.48;
        float r=.006+.019*sq(hash11(id+27.));
        if(j==0){y=-.245;z=1.76;r=.095;}
        if(j==1){y=.24;z=2.27;r=.056;}
        if(j==2){y=-.37;z=1.09;r=.043;}
        if(j==3){y=-.142;z=1.96;r=.033;}
        if(j>=4 && (abs(y)<.05 || length(vec2(y+.142,z-1.96))<.084 || length(vec2(y+.245,z-1.76))<.15 ||
           length(vec2(y-.24,z-2.27))<.12 || length(vec2(y+.37,z-1.09))<.1))continue;
        if(abs(q.z-z)>2.3*r)continue;
        vec2 yz=vec2(y,z);
        vec3 center=foliageDeformPoint(vec3(fold(yz)+.006,yz),vec3(0),mat3(1),span,pose,press);
        vec2 v=(p.yz-center.yz)/r;
        float rad=length(v);
        if(rad>2.1)continue;
        water*=1.-.69*bell(length(v+vec2(.29,.42))/.91);
        water+=color*vec3(1.,.62,.19)*.95*bell((length(v+vec2(.18,.29))-.94)/.135);
        if(rad>=1.)continue;
        vec3 n=vec3(sqrt(max(0.,1.-rad*rad)),v);
        float depth=center.x+n.x*r;
        if(depth<p.x||depth<closest)continue;
        closest=depth;
        vec3 refl=reflect(vec3(-1,0,0),n);
        vec3 ray=refract(vec3(-1,0,0),n,.752);
        float dummy;
        vec3 under=pigment(rest(center+r*(n+ray*max(.0,dot(n,normal)))).yz,dummy);
        float sky=smoothstep(-.18,.34,refl.y+.46*refl.z+.13*sin(9.*refl.z));
        float fres=.022+.978*pow(1.-n.x,5.);
        vec3 env=mix(vec3(.013,.035,.045),vec3(2.4,3.1,3.5),sky);
        float sun=max(0.,dot(n,normalize(vec3(.66,.62,.54))));
        float pool=bell(length(v+vec2(.41,.54))/.27);
        water=under*light*(.055+.27*n.x+pool*2.9)*(.22+.78*smoothstep(.0,.53,n.x))
             +env*fres+vec3(1.,.85,.58)*(65.*pow(sun,360.)+.53*pow(sun,19.));
    }
    return water;
}
vec3 study(vec2 uv,vec3 bg){
    vec2 u=rot2(.39)*(uv-anchorUV);
    vec3 p=vec3(.76,u.y,u.x);
    if(abs(p.y)>1.06||p.z<0.||p.z>span)return bg;
    // Extra compression guard for the unpatched library.
    float k=foliageMarchScale(1.31,span,pose,press)*(1.-.42*press);
    for(int i=0;i<150;i++){
        float d=field(p);
        if(d<.00018){
            vec2 e=vec2(.00013,0);
            vec3 n=normalize(vec3(field(p+e.xyy)-field(p-e.xyy),
                                  field(p+e.yxy)-field(p-e.yxy),
                                  field(p+e.yyx)-field(p-e.yyx)));
            vec3 q=rest(p);
            vec2 ds=distances(q);
            if(DEBUG_MODE==2)return .5+.5*n;
            if(DEBUG_MODE==4)return vec3(float(i)/150.);
            vec3 l=normalize(vec3(-.87,.88,1.));
            if(ds.x<ds.y){
                float grain=fb(q.yz*vec2(274.,26.));
                vec3 stalk=vec3(.39,.105,.014)*(.28+grain)*(.26+2.6*max(dot(n,l),0.))+
                       vec3(.55,.31,.069)*pow(max(dot(n,normalize(vec3(1.,.52,.16))),0.),16.);
                return mix(bg,stalk,smoothstep(.0,.038,q.z+.013*n.y));
            }
            float h,hx,hy;
            vec3 base=pigment(q.yz,h);
            pigment(q.yz+vec2(.002,0),hx);
            pigment(q.yz+vec2(0,.002),hy);
            n=normalize(n+vec3(0.,h-hx,h-hy)*.59);
            float shadow=1.-.86*bell((q.y+.019)/.046)*(1.-q.z/span);
            float through=.20+3.55*max(.0,-dot(l,n));
            vec3 c=base*through*shadow;
            float wax=pow(max(0.,dot(n,normalize(vec3(1.,-.51,.34)))),48.);
            c+=vec3(.14,.19,.22)*wax*(.3+.8*valueNoise(q.yz*126.));
            return rain(p,q,c,n,through*shadow);
        }
        p.x-=k*d;
        if(p.x<-.76)break;
    }
    return bg;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    pose=vec2(.245*sin(phase)-.052+.05*sin(2.*phase+.5),.54*sin(phase-.7));
    press=.08+.07*sin(phase-.6);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=twig(uv,orchard(uv));
    vec3 col=vec3(0);
    for(int y=0;y<AA;y++)for(int x=0;x<AA;x++){
        vec2 du=((vec2(x,y)+.5)/float(AA)-.5)*2./iResolution.y;
        col+=tonemapAgX(study(uv+du,bg));
    }
    fragColor=vec4(linearToSrgb(col/float(AA*AA)),1);
}
