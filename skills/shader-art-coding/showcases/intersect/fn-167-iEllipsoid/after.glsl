// After the shower — focus on the virtual image in a bead of dew
// @render time=0.35
#define AA 2
const float cycle=6.283185307;
const float leafY=-.49;
const float eta=.75019;
const vec3 eye=vec3(0,.28,.96);
const vec3 up=vec3(0,.96,-.28);
float phase;
vec2 film(vec3 p){return vec2(p.x,dot(p,up));}
float sq(float x){return x*x;}
float bell(float x){return exp(-x*x);}

// Defocused reed beds, two depths of sunlit glints
vec3 meadow(vec2 p){
    vec2 v=p+vec2(1.25,-.75);
    float sun=exp(-1.8*dot(v,v));
    float m=fbm(p*vec2(1.7,.95)+vec2(.3*p.y,3),4);
    vec3 c=mix(vec3(.002,.008,.017),vec3(.025,.24,.26),smoothstep(-.6,.74,m+.39*p.y));
    c+=vec3(2.2,1.04,.24)*sun*(.25+.75*abs(m));
    for(int i=0;i<58;i++){
        vec3 h=hash33(vec3(i,12,3));
        vec2 center=(h.xy-.5)*vec2(4.2,2.65);
        center.x+=.021*sin(phase+h.z*5.);
        float r=length(p-center)/(.025+.205*h.z*h.z);
        float f=.08+.45*fract(h.z*3.);
        float a=1.-smoothstep(1.-f,1.+f,r);
        c+=mix(vec3(.023,.26,.32),vec3(3.,1.7,.46),smoothstep(-.7,1.5,-center.x+center.y))
            *a*(.065+.54*hash11(float(i)))*(1.+.34*bell((r-.88)*11.));
    }
    return c;
}

// Overlapping ray florets. Veins follow the lateral curl of each petal.
vec3 daisy(vec2 p, vec3 c){
    p.y*=1.12;
    float r=length(p), a=atan(p.y,p.x+1e-6);
    if(r>1.28)return c;
    for(int layer=0;layer<2;layer++){
        float l=float(layer), count=16.-3.*l;
        float id=floor((a+.18*l)*count/cycle+.5);
        for(int j=-1;j<=1;j++){
            float k=id+float(j);
            vec3 h=hash33(vec3(mod(k,count),layer,87));
            float b=a-k*cycle/count+.18*l+.11*(h.x-.5)+.13*(h.y-.5)*r*r;
            float u=(r*cos(b)-.07)/(.84+.29*h.y-.14*l);
            if(u<=0.||u>=1.)continue;
            float w=(.12+.067*h.z)*sqrt(max(0.,4.*u*(1.-u)))*(.57+.89*u);
            float v=r*sin(b)/w;
            float edge=abs(v)+.023*sin(26.*u+h.y*14.)+.12*bell(v*6.)*smoothstep(.9,1.,u);
            float vein=cos(29.*v+2.*sin(6.*u+h.z)+h.x*15.);
            float light=(.55+.76*h.z)*(.36+.64*smoothstep(.12,.65,u))*(1.+.36*v+.049*vein+.15*cos(v*7.));
            vec3 petal=mix(vec3(.59,.033,.012),vec3(3.9,2.8,1.68),smoothstep(.04,.89,u+.13*v+.05*vein));
            petal*=light*(.58+.48*l);
            petal+=vec3(1.1,.7,.33)*bell((v+.9)*10.);
            c=mix(c,petal,1.-smoothstep(.92,1.02,edge));
        }
    }
    if(r<.34){
        float z=33.*r;
        vec2 grid=vec2(z,0.);
        grid.y=a*max(6.,floor(cycle*floor(z+.5)))/cycle+floor(z+.5)*.38;
        vec2 q=fract(grid+.5)-.5;
        float pip=length(q);
        float seed=hash12(floor(grid+.5));
        vec3 pollen=mix(vec3(.085,.018,.004),vec3(2.6,.93,.025),smoothstep(.08,.26,r+.055*seed));
        pollen*=.38+1.1*bell((pip-.28)*6.)*(.45+seed);
        c=mix(c,pollen,1.-smoothstep(.264,.31,r+.025*seed));
    }
    return c;
}
vec3 garden(vec2 p){
    vec2 q=p-vec2(-.23+.24*sin(phase-.45),.13+.12*cos(phase));
    vec3 c=meadow(.68*p);
    c=mix(c,vec3(.024,.084,.021)*(.7+.4*cos(46.*(q.x+.23*q.y))),smoothstep(.1,.4,-q.y)*(1.-smoothstep(.024,.045,abs(q.x+.23*q.y))));
    return daisy(q*1.85,c);
}

// In blade coordinates, the water is clipped at the cuticle.
void bead(int i,out vec3 center,out vec3 R){
    float f=float(i);
    float x=i==0?-.31:(i==1?.83:(i==2?-1.31:1.24));
    float radius=i==0?.633:(i==1?.255:(i==2?.114:.069));
    float z=i==0?0.:(i==1?.079:-.093);
    if(i>=4){
        vec3 h=hash33(vec3(i,57,12));
        // Staggered contact sites clear of the four larger footprints.
        const vec2 sites[9]=vec2[9](
            vec2(-1.59,.17),vec2(-1.14,.21),vec2(-1.073,.14),
            vec2(-.986,-.28),vec2(.394,.29),vec2(.55,-.22),
            vec2(1.12,.25),vec2(1.41,-.17),vec2(1.52,.09));
        x=sites[i-4].x;
        z=sites[i-4].y+.10*sin(1.6*x)-.055*x;
        radius=.013+.027*h.y;
    }
    float s=1.+(.023*sin(phase+f)+.007*sin(phase*2.+f))*(i==0?1.:.42);
    R=radius*vec3(s,.94/(s*s),s);
    center=vec3(x,leafY+.872*R.y,z);
}
float border(vec3 p){
    float mid=.10*sin(1.6*p.x)-.055*p.x;
    return abs(p.z-mid)-.508+.052*p.x+.008*valueNoise(vec2(p.x*80.,4.));
}
vec3 blade(vec3 p){
    float t=p.z-.10*sin(1.6*p.x)+.055*p.x;
    float mid=bell(t*20.);
    float v=t*24.+.045*valueNoise(vec2(p.x*4.,t*31.));
    float rib=bell(6.*(fract(v)-.5));
    float cell=valueNoise(vec2(p.x*29.,t*175.));
    float fiber=valueNoise(vec2(p.x*3.,t*187.));
    float shade=.38+.41*fiber+.29*cell+.36*rib+.68*mid;
    shade*=.64+.47*smoothstep(-.47,.5,-t)+.105*cos(v*.9);
    vec3 c=mix(vec3(.011,.126,.093),vec3(.264,.54,.034),clamp(shade-.27,0.,1.))*shade;
    float margin=abs(border(p));
    c+=vec3(.071,.126,.115)*bell((t-.29+.018*fiber)*15.)*(.35+fiber);
    c+=vec3(1.3,1.2,.14)*exp(-margin*81.);
    c*=.59+.41*smoothstep(.003,.05,margin);
    for(int i=0;i<13;i++){
        vec3 center,R;
        bead(i,center,R);
        vec2 q=(p.xz-center.xz)/R.x;
        float contact=length(q);
        if(contact>2.2)continue;
        float shadeCast=length((q-vec2(.46,.37)*R.y/R.x)*vec2(.79,.93));
        c*=1.-.78*(1.-smoothstep(.56,1.17,shadeCast));
        c*=.29+.71*smoothstep(.41,.68,contact);
        c+=vec3(1.15,1.11,.27)*bell((shadeCast-.75)*9.)*smoothstep(.1,1.3,q.x+q.y)*shade;
    }
    return c;
}
vec3 traceOutside(vec3 p,vec3 d){
    if(d.y<-.0001){
        vec3 b=p+d*((leafY-p.y)/d.y);
        if(p.y>leafY&&border(b)<0.)return blade(b);
    }
    float dz=dot(eye,d);
    if(dz<-.05){
        vec3 distant=garden(film(p-d*((3.+dot(p,eye))/dz))*.53);
        return mix(vec3(.002,.009,.012),distant,smoothstep(.05,.38,-dz));
    }
    vec3 c=mix(vec3(.002,.009,.012),vec3(.54,.89,1.3),smoothstep(.05,.93,d.y));
    float spec=length(d-normalize(vec3(-1.44,1.,.2)));
    c+=vec3(1.,.81,.47)*(1800.*bell(spec*33.)+110.*bell(spec*13.)+17.*bell(spec*5.));
    c+=vec3(9.,13.,18.)*bell((d.y-.54)*12.)*smoothstep(.12,.6,d.x);
    return c;
}
vec3 scene(vec2 uv){
    vec3 ro=vec3(uv.x,0,0)+uv.y*up+3.*eye,rd=-eye;
    vec3 b=ro+rd*((leafY-ro.y)/rd.y);
    bool onLeaf=border(b)<0.;
    float nearest=onLeaf?dot(b-ro,rd):8.;
    vec3 col=onLeaf?blade(b):meadow(uv);
    for(int i=0;i<13;i++){
        vec3 center,R;
        bead(i,center,R);
        vec3 o=ro-center;
        vec2 hit=iEllipsoid(o,rd,R);
        if(hit.y<=0.||hit.x>=nearest)continue;
        vec3 p=o+rd*hit.x;
        if(p.y+center.y<leafY)continue;
        vec3 n=normalize(p/(R*R));
        vec3 w=refract(rd,n,eta);
        vec2 chord=iEllipsoid(p,w,R);
        // The second root measures travel from the entry point in water.
        float path=chord.y;
        vec3 exitPt=p+w*path;
        vec3 tr;
        if(exitPt.y+center.y<leafY){
            path=(leafY-center.y-p.y)/w.y;
            tr=blade(center+p+w*path)*.51;
        }else{
            vec3 m=-normalize(exitPt/(R*R));
            vec3 d=refract(w,m,1./eta);
            tr=dot(d,d)<.01?vec3(.009,.028,.026):traceOutside(center+exitPt,d);
        }
        float F=.0204+.9796*pow(clamp(1.+dot(rd,n),0.,1.),5.);
        vec3 sky=traceOutside(center+p,reflect(rd,n));
        col=mix(tr*exp(-path*vec3(.105,.052,.028)),sky,F);
        nearest=hit.x;
    }
    return col*exp(-.23*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=cycle*fract(iTime/3.);
    vec3 c=vec3(0);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        uv=rot2(.165+.011*sin(phase))*uv;
        uv.y+=.024*cos(phase);
        c+=tonemapAgXPunchy(scene(uv));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
