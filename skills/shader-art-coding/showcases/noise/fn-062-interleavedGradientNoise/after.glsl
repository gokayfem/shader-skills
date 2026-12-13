// Votive • sandalwood, ash and scattered light
// @render time=0.45
#define SLICES 192
const float R = .147;
const float WIND = .78;
const float HEAT = .91;
float bell(float x){return exp(-x*x);}
mat2 turn(float a){float c=cos(a),s=sin(a);return mat2(c,s,-s,c);}
vec3 shrine(vec2 p,float a){
    vec3 c=vec3(.009,.028,.041)*(.08+bell(length(p-vec2(.57,.72))*.97));
    c*=.24+.86*valueNoise(p*vec2(4.,1.1))+.19*valueNoise(p*vec2(12.,2.));
    for(int i=0;i<17;i++){
        vec2 h=hash22(vec2(i,73));
        vec2 b=vec2((i<7?-1.49:1.47)+.82*(h.x-.5),.83-1.84*h.y+.3*(h.x-.5));
        vec2 q=p-b;
        q.x*=1.+.17*b.x*b.x;
        float r=length(q)/(.045+.125*hash12(h*16.));
        float light=.75+.12*sin(a*2.+h.x*26.)+.08*sin(a*3.+h.y*14.);
        c+=vec3(1.,.34,.062)*light*pow(h.x,3.)*
           (.13*exp(-r)+(.41+.17*bell((r-.88)*9.))*(1.-smoothstep(.69,1.14,r)));
    }
    return c;
}
// Positive z faces the lens. A tilted axis exposes the broken end.
vec3 localPoint(vec3 p){
    p.xz=turn(-.35)*p.xz;
    return p;
}
float burn(vec3 p){
    return p.x+.43+.074*valueNoise(p*9.)+.026*valueNoise(p*38.)+.19*p.y;
}
float crust(vec3 p){
    float f=smoothstep(-.10,.04,p.x+.47);
    float lump=valueNoise(p*19.)-.5;
    float chip=valueNoise(p*62.)-.5;
    float r=length(p.yz)-R-(.007+.039*f)*lump-(.004+.015*f)*chip;
    r+=.017*bell((p.x+.45+.056*lump)/.068);
    float cap=p.x-.066*lump-.019*chip+.013;
    // Shallow spalls around the sintered shell.
    r+=f*.007*bell(3.8*sin(77.*p.x+1.6*lump+.57*chip));
    return min(max(r,cap),0.)+length(max(vec2(r,cap),0.))-.005;
}
float rift(vec2 uv){
    vec2 id=floor(uv),v=fract(uv);
    float d=5.,e=5.;
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 o=vec2(i,j);
        vec2 delta=o+.08+.84*hash22(id+o)-v;
        float s=dot(delta,delta);
        e=min(e,max(d,s));d=min(d,s);
    }
    return sqrt(e)-sqrt(d);
}
vec3 incense(vec2 u,vec3 bg,float a){
    if(abs(u.y)>.187||u.x>.15)return bg;
    float z=.225+.365*u.x;
    vec3 p;
    for(int j=0;j<92;j++){
        p=localPoint(vec3(u,z));
        float d=crust(p);
        if(d<.00055)break;
        z-=.42*d;
        if(z<-.21+.365*u.x)return bg;
    }
    if(crust(p)>.001)return bg;
    vec2 e=vec2(.0024,0.);
    vec3 n=normalize(vec3(crust(p+e.xyy)-crust(p-e.xyy),
        crust(p+e.yxy)-crust(p-e.yxy),crust(p+e.yyx)-crust(p-e.yyx))+vec3(1e-7));
    vec3 l=normalize(vec3(.35,.91,-.23));
    float vis=1.,ao=0.;
    for(int i=1;i<=6;i++){
        float s=float(i)*.006;
        vis=min(vis,clamp(2.5*crust(p+s*l)/s,0.,1.));
        ao+=clamp(crust(p+s*n)/s,0.,1.)/6.;
    }
    float b=burn(p);
    float ash=smoothstep(.003,.084,b);
    float grit=valueNoise(198.*p);
    float flake=valueNoise(p*52.);
    vec2 uv=vec2(p.x-.56*p.z,p.y+.22*p.z);
    float seam=rift(uv*vec2(23.,15.)+.39*flake+.10*grit);
    float plate=smoothstep(.012,.119,seam);
    float grain=valueNoise(p*vec3(66.,230.,204.));
    vec3 bark=vec3(.16,.061,.024)*(.28+1.31*grain*grain)*(.58+.75*valueNoise(p*vec3(10.,125.,125.)));
    vec3 dust=vec3(.64,.62,.58)*(.1+1.36*flake*flake)*(.23+.77*plate);
    vec3 albedo=mix(bark,dust,ash)*(.34+grit)*smoothstep(.018,.111,abs(b));
    vec3 light=vec3(1.4,1.68,2.)*vis*max(dot(l,n),0.)
        +vec3(.19,.22,.27)*(.55+.45*n.y)+vec3(.64,.22,.048)*max(dot(n,vec3(-.8,-.58,0.)),0.);
    float pulse=.76+.18*sin(a+.9)+.06*sin(3.*a+8.*p.y);
    float temp=HEAT*pulse*(.46*bell(b/.097)+bell(b/.042)*(.5+grit)+
        1.27*(1.-plate)*bell((b-.05)/.145))*(.36+.98*flake);
    vec3 emission=vec3(3.8*temp*temp,.41*pow(temp,4.),.035*pow(temp,5.));
    return albedo*light*ao+emission;
}
// Inverse swirl across a rising sheet. The phase delay increases with altitude.
vec3 perfume(vec2 p,vec3 c,float a,float jitter){
    float h=p.y;
    if(h<0.)return c;
    float w=.054+.27*h;
    float phase=5.8*h-a;
    float x=p.x-WIND*h*(.99+.28*sin(phase)+.065*sin(phase*2.+.6));
    if(abs(x)>3.4*w)return c;
    float tau=0.;
    for(int j=0;j<SLICES;j++){
        float z=4.*((float(j)+jitter)/float(SLICES)-.5);
        vec2 q=vec2(x/w,z);
        float s=smoothstep(0.,.72,h);
        q.x+=.46*sin(z*2.1+phase)+.15*sin(z*3.7+phase*2.);
        vec2 v=q-vec2(.48*cos(phase),.34);
        q+=turn((3.9+1.3*sin(phase))*s*exp(-1.55*dot(v,v)))*v-v;
        q.x+=s*(.19*sin(5.*q.y+phase*2.)+.09*sin(8.*q.y+phase*3.));
        float veil=q.x+.53+.25*sin(2.5*q.y+phase);
        float d=.14*bell(12.*veil)*s+bell(9.*q.x)+.4*bell(16.*(q.x-.21))+.16*bell(q.x*2.7);
        tau+=d*bell(1.32*q.y);
    }
    tau*=3.9*smoothstep(0.,.113,h)/(float(SLICES)*(.66+h));
    vec3 scatter=mix(vec3(1.,.43,.16),vec3(.58,.81,1.),smoothstep(.0,.32,h));
    return mix(c,scatter,1.-exp(-tau));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=fract(iTime/3.);
    float a=6.2831853*t;
    // One stratified offset per ray, all 64 phases in one cycle.
    int frame=int(floor(64.*t));
    float jitter=interleavedGradientNoise(floor(fragCoord),frame);
    vec2 q=p-vec2(.17,-.29);
    vec2 u=turn(-.49)*q/1.24;
    vec3 bg=shrine(p,a);
    // The back lip emits smoke. Trace the opaque foreground over its root.
    vec2 fire=u+vec2(.437,0.);
    bg=perfume(1.24*turn(.49)*(fire-vec2(-.057,.075)),bg,a,jitter);
    vec3 c=bg;
    if(abs(u.y)<.205 && u.x<.16){
        // A finite pixel footprint plus defocus along the receding stem.
        float radius=1.14/iResolution.y+.011*smoothstep(.24,1.45,-u.x-.4);
        c=vec3(0.);
        for(int k=0;k<16;k++){
            float angle=2.399963*float(k);
            vec2 offset=vec2(cos(angle),sin(angle))*sqrt((float(k)+.5)/16.);
            c+=incense(u+radius*offset,bg,a)/16.;
        }
    }
    c+=vec3(.21,.028,.002)*(.85+.15*sin(a+.9))*exp(-6.7*length(fire*vec2(1.6,1.)));
    fragColor=vec4(linearToSrgb(tonemapAgX(c*1.65)),1.);
}
