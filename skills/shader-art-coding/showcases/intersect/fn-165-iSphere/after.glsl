// REDD / the hour before hatching
// @render time=0.45
const float cycle=6.283185307;
const float radius=.895;
const float eta=.955; // water / effective chorion index
const float exposure=1.18;
float wave,beat;
float sq(float x){return x*x;}
float bell(float x){return exp(-x*x);}
mat2 spin(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}

// Out of focus bed of eggs and suspended silt
vec3 roe(vec2 p,float r,float blur){
    float d=length(p);
    float hot=bell((d-r*.86)/blur);
    float mask=1.-smoothstep(r-blur,r+blur,d);
    return mask*(vec3(.62,.098,.009)*(.22+hot+.65*max(p.y/r,0.))
         +vec3(.52,.81,1.)*bell(length(p-vec2(-.43,.67)*r)/blur));
}
vec3 stream(vec2 p){
    p+=.024*vec2(sin(wave),cos(wave));
    vec3 col=vec3(.001,.019,.029)*exp(.92*p.y+.98*fbm(p*2.,4));
    col+=roe(p-vec2(-1.63,-.53),.83,.16)*.48;
    col+=roe(p-vec2(1.35,-.88),.79,.125)*.57;
    col+=roe(p-vec2(1.98,.56),.67,.23)*.32;
    col+=roe(p-vec2(-.32,-1.54),.73,.09);
    for(int i=0;i<48;i++){
        vec2 id=vec2(i,31);
        vec2 q=p-(hash22(id)-.5)*vec2(4,2.6);
        float z=hash12(id+4.);
        q+=vec2(.064*sin(wave+z*8.),.055*cos(wave+z*5.));
        float r=length(q)/(.004+.071*z*z);
        col+=vec3(.37,.75,.86)*(.3+.35*z)*(1.-smoothstep(.4,1.4,r))*(.28+.18*bell((r-.78)*5.));
    }
    return col;
}
vec3 glints(vec3 n){
    vec3 d=reflect(vec3(0,0,-1),n);
    vec2 q=spin(-.32)*(d.xy-vec2(-.38,.832));
    float slit=bell(q.x*5.5)*bell(q.y*44.);
    return vec3(.64,.89,1.)*(6.*slit*smoothstep(.06,.4,d.z)
        +1.1*bell((d.y-.93)*53.)*smoothstep(-.25,.36,d.x)
        +.065*max(d.y,0.))+vec3(1.,.44,.12)*bell((d.x-.94)*47.)*bell((d.y+.22)*5.);
}
// Fine round inclusions, with bright lower meniscus and dark upper lip
vec3 oil(vec2 p,vec3 base,float strength){
    vec2 id=floor(p);
    vec2 q=fract(p)-.5-.47*(hash22(id)-.5);
    float r=.04+.215*sq(hash12(id+3.));
    float d=length(q)/r;
    float lip=bell((d-.84)*4.);
    return base*(1.-strength*(.52*lip+.22*bell(d)))+
        strength*(vec3(1.,.59,.19)*lip*max(0.,-q.y/r)+vec3(2.,2.,1.4)*bell(length(q/r-vec2(-.36,.42))*4.));
}
// Blood distributes from a common sinus into successively thinner forks.
float vessel(vec2 p){
    float x=p.x;
    float dist=10.;
    for(int i=-2;i<=2;i++){
        float k=float(i);
        float y=p.y-.39*k*x-.085*sin(x*5.+k)*x;
        float h=max(0.,x-.27-.09*sin(k*7.));
        float j=max(0.,h-.21-.06*cos(k*5.));
        for(int s=-1;s<=1;s+=2){
            float branch=y-float(s)*h*.177;
            float v=abs(abs(branch)-j*.094);
            dist=min(dist,min(abs(branch),v*1.65)+.011*h);
        }
    }
    return bell(dist/(.009+.003*beat))*smoothstep(-.03,.055,x)*(1.-smoothstep(.48,1.19,x));
}
vec3 sac(vec3 n,float thick,vec2 p){
    float g=fbm(n.xy*5.,5);
    vec2 v=p+vec2(.447,-.084);
    v+=.038*vec2(fbm(v*9.,4),fbm(v*9.+12.,4))+.006*gradientNoise(v*64.);
    float blood=vessel(v);
    float shadow=bell((length(p)-.564)/.102)*smoothstep(-.22,.34,p.y-.45*p.x);
    vec3 col=vec3(3.3,.98,.113)*exp(-vec3(1.7,4.3,6.)*thick);
    col*=exp(.67*n.x-.57*n.y+.66*g-2.68*shadow);
    col+=vec3(.125,.007,.001);
    col=oil(n.xy*9.,col,.39*smoothstep(-.28,.32,g));
    col=oil(n.xy*32.,col,.11);
    col*=1.-blood*vec3(.69,.95,.91);
    return col+glints(n)*.054;
}
vec3 fry(vec2 p,vec3 col){
    float a=2.74-atan(p.y,p.x+1e-7);
    if(a>5.55)a-=cycle;
    float end=5.02+.095*sin(wave);
    float u=clamp(a,0.,end);
    float kick=sin(wave-2.*u+.52*sin(wave))*smoothstep(2.55,5.,u);
    float mid=.55+.123*smoothstep(0.,2.,u)+.060*kick;
    float w=.221-.103*smoothstep(.05,1.,u)-.099*smoothstep(1.2,5.25,u);
    vec2 q=vec2(length(p)-mid,(a-u)*mid);
    float r=length(q)/w;
    float b=fbm(p*24.,3);
    float phase=24.*u+q.y*30.+abs(q.x+.005)*21.+.34*b;
    // Fin fold bridges the segmented trunk and yolk.
    float fin=length(q)-w-(.048+.014*sin(4.*u)+.006*b)*(1.-.66*smoothstep(4.56,5.12,u));
    float veil=smoothstep(.08,.7,u)*(1.-smoothstep(-.004,.004,fin));
    col=mix(col,vec3(.57,.315,.116),veil*(.17+.21*sq(sin(2.*phase))+.48*bell(fin/.006)));
    if(r<1.){
        float z=sqrt(1.-r*r);
        vec3 n=vec3(spin(2.74-u)*vec2(q.x,-q.y)/w,z);
        float stripes=bell(5.*sin(phase));
        float m=valueNoise(p*112.);
        float spine=bell((q.x+.011)/.012);
        float trunk=smoothstep(.3,.85,u);
        vec3 meat=mix(vec3(.22,.052,.009),vec3(1.1,.65,.29),m*.41+.18+.35*b);
        meat*=1.-trunk*(.42*stripes+.58*spine);
        meat+=vec3(.78,.54,.19)*trunk*(bell(q.x/.005)+.32*bell(6.*sin(phase+.42)));
        float light=dot(n,normalize(vec3(.62,.8,-.37)));
        meat*=.24+1.2*max(0.,light)+.94*pow(1.-z,2.);
        // Pigment concentrated along the dorsal ridge and cranium.
        vec4 cell=voronoi(p*45.+b*.6,.97);
        float pigment=bell(cell.x/(.065+.21*hash12(cell.zw)));
        meat*=1.-.93*pigment*smoothstep(-.45,.45,q.x/w+b*2.);
        float arch=length((p-vec2(-.54,.17))*vec2(1.,.82));
        meat*=1.-.49*bell(4.*sin(arch*78.))*bell((arch-.225)/.049)*smoothstep(.08,.39,a);
        col=mix(col,meat,.36+.64*z)+glints(n)*.084;
        col+=vec3(1.,.72,.32)*bell(z/.26)*.32;
        col*=.54+.46*smoothstep(-.3,.7,n.y+n.x*.56);
    }
    vec2 h=spin(.64)*(p-vec2(-.406,.088));
    float hr=length(h/vec2(.051,.076))/(.88+.16*beat);
    col=mix(col,vec3(.45,.006,.001)*(1.+beat)+vec3(.93,.22,.05)*bell((hr-.79)*9.),.86*(1.-smoothstep(.78,1.07,hr)));
    return col;
}
vec3 eye(vec3 n){
    float r=length(n.xy);
    vec2 dir=n.xy/max(.001,r);
    float fleck=fbm(n.xy*14.,3);
    float fibers=valueNoise(49.*dir+r*4.)+.35*valueNoise(94.*dir);
    float pupil=length(n.xy-vec2(-.068,-.039))+.036*fleck;
    vec3 col=vec3(.001,.002,.003)+vec3(.009,.034,.046)*max(n.y,0.);
    vec3 iris=mix(vec3(.27,.104,.025),vec3(1.75,1.32,.52),fibers*.84);
    iris*=.14+.88*max(dot(dir,vec2(.64,-.72)),0.);
    iris*=exp(1.48*fleck-.62*bell((r-.816)/.038));
    col+=iris*smoothstep(.594,.648,pupil)*(1.-smoothstep(.84,.965,r));
    col+=vec3(.56,.32,.12)*bell((pupil-.627)*49.)*fibers;
    col+=vec3(.024,.079,.12)*bell((n.y-.34+.45*n.x*n.x)*8.)*bell(n.x*1.6);
    col+=vec3(.56,.84,1.)*bell((r-.91)*69.)*.23;
    col+=vec3(.68,.87,1.0)*2.3*bell(length(n.xy-vec2(-.34,.26))/.083);
    return col+glints(n)*.65;
}
vec3 photo(vec2 uv){
    vec3 ro=vec3(uv,3.), rd=vec3(0,0,-1), c=vec3(.105,.012,0);
    vec2 t=iSphere(ro,rd,c,radius);
    if(t.x<0.)return stream(uv);
    vec3 pos=ro+t.x*rd, n=(pos-c)/radius;
    vec3 ray=refract(rd,n,eta);
    float chord=iSphere(pos,ray,c,radius).y;
    vec3 back=pos+chord*ray;
    vec3 exitRay=refract(ray,normalize(c-back),1./eta);
    vec3 col=stream(back.xy+exitRay.xy*1.5)*exp(-vec3(.34,.67,1.)*chord);
    col+=vec3(.034,.009,.001)*chord;
    mat2 rot=spin(.14+.048*sin(wave));
    pos-=c;
    pos.xy=rot*pos.xy;
    ray.xy=rot*ray.xy;
    vec3 yolk=vec3(.01,-.047,-.168);
    vec2 y=iSphere(pos,ray,yolk,.582);
    if(y.x>0.){
        vec3 yp=pos+y.x*ray;
        col=sac(normalize(yp-yolk),y.y-y.x,yp.xy);
    }
    vec2 p=(pos+ray*((.275-pos.z)/ray.z)).xy;
    col=fry(p,col);
    vec3 retina=vec3(-.507,.229,.372);
    vec2 e=iSphere(pos,ray,retina,.143);
    // Occlusion under the protruding eye.
    col*=1.-.75*bell((length(p-retina.xy)-.128)/.043);
    if(e.x>0.)col=eye(normalize(pos+ray*e.x-retina));
    // Grazing reflections and light concentrated by the far wall.
    float g=fbm(n.xy*45.,4);
    float rim=n.z+.022*g;
    col*=1.-.72*bell((rim-.228)/.092);
    col+=vec3(1.,.43,.098)*bell((rim-.32)/.046)*(.23+max(-n.y,0.));
    vec3 micro=normalize(n+.009*gradientNoiseD(n.xy*77.).yzx);
    // Light trapped at the shell edge, with a cool overhead strip.
    col+=vec3(.09,.29,.43)*bell((rim-.51)*16.)*sq(max(n.y,0.));
    col+=glints(micro)*.39+vec3(.29,.66,.84)*(max(.15,1.+.68*n.y+g))*(.22*bell(rim/.41)+1.8*bell((rim-.126)/.046));
    col=oil(n.xy*28.,col,.035+.15*bell(rim/.45));
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    wave=cycle*fract(iTime/3.);
    beat=pow(.5+.5*sin(4.*wave),4.);
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        vec2 off=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y;
        col+=.25*tonemapAgX(photo(uv)*exposure*exp(-.26*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
