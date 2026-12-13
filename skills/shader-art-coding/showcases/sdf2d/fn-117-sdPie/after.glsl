// Stillwater | a ginkgo in the first rain
// @render time=0.52
const float radius=1.24;
const float spread=1.235;
const vec2 impact=vec2(1.19,.34);
float bell(float x){return exp(-x*x);}
mat2 spin(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
vec2 localLeaf(vec2 uv,float t){
    vec2 p=spin(.31+.042*sin(t-.85))*(uv-vec2(-.19+.026*cos(t),-.325+.018*sin(t)));
    p.y/=.855+.012*sin(t-.9);
    p.y+=.037*p.x*sin(4.*p.x+t)+.046*sin(6.*p.x)*p.y;
    p.x+=.07*p.y*p.y;
    return p;
}
float blade(vec2 p){
    float a=atan(p.x,p.y+1e-7);
    float r=length(p);
    // Irregular lobes, splits and small bites at the margin.
    float rim=radius+.068*sin(6.*a)+.04*sin(14.*a)+.036*(valueNoise(vec2(43.*a,3.))-.5)
              +.014*valueNoise(vec2(138.*a,6.));
    rim-=.415*exp(-18.*abs(a-.025+.07*(r-1.)))+.143*exp(-40.*abs(a+.61))
        +.092*exp(-55.*abs(a-.79))+.054*exp(-72.*abs(a+.91));
    float h=spread-.3*(1.-r)+.042*sin(7.*r)+.019*sin(12.*r+2.*a);
    return sdPie(p,vec2(sin(h),cos(h)),rim);
}
float stalk(vec2 p){
    float u=clamp(-p.y,0.,.535);
    return length(vec2(p.x-.74*u*u,p.y+u))-.012-.017*bell(u/.12)-.007*bell((u-.53)/.025);
}
// A packet of capillary waves and a slower crossing swell distort the sky.
vec3 pool(vec2 uv,float t,float d,float shadow){
    vec2 v=(uv-impact)*vec2(1.,1.23);
    float r=length(v);
    float travel=.39*t;
    float wave=sin(63.*r-20.*t)*bell((r-travel)/.206)*smoothstep(0.,.19,t)
               *(1.-smoothstep(4.6,6.28,t))/(1.+2.*r);
    vec2 drift=vec2(cos(t),sin(t));
    vec2 slope=.048*valueNoiseD(spin(.73)*(uv*vec2(2.,5.))+.24*drift).yz
              +.017*valueNoiseD(spin(-.66)*(uv*vec2(6.,14.))-.24*drift).yz
              +.15*wave*v/max(.01,r);
    vec2 sky=uv+3.4*slope;
    float trees=fbm(spin(.72)*sky*vec2(2.5,1.6)+12.,4);
    float strip=sky.y+.33*sky.x+.52*(trees-.5);
    vec3 water=mix(vec3(.019,.037,.043),vec3(.11,.24,.29),smoothstep(-.1,1.08,strip));
    water+=vec3(.06,.11,.12)*bell((strip+.88)*5.)*trees;
    water+=vec3(1.,.68,.31)*bell(length(sky-vec2(-1.42,.58))*1.8)*smoothstep(.22,.72,trees);
    water+=vec3(3.,2.,.9)*bell(length(sky-vec2(-1.42,.58))*4.)*smoothstep(.42,.66,trees);
    water*=.22+.78*smoothstep(-.035,.108,shadow);
    water*=.56+.44*smoothstep(.0,.033,d);
    water+=vec3(.49,.72,.8)*bell((d-.009)*157.)*(.01+.69*smoothstep(.46,.79,trees));
    return water;
}
float pleat(float a,float r){
    return 16.*a+1.34*sin(5.*a+r)+.66*sin(9.*a-2.*r)+1.2*r;
}
vec3 tissue(vec2 p,float d,float t){
    float r=length(p),a=atan(p.x,p.y+1e-7);
    float f=pleat(a,r);
    float fluting=.52*sin(f)+.29*sin(2.32*f+.8*r)+.23*sin(39.*a-4.*r);
    vec2 across=vec2(cos(a),-sin(a));
    vec2 st=vec2(a*32.+.72*sin(7.*a+r)+.34*sin(15.*a-2.*r)+.21*r,r);
    float fib=valueNoise(st*vec2(4.8,10.));
    float spots=fbm(p*11.,4);
    float grit=valueNoise(p*186.);
    float aging=.48*spots+.23*fib+.29*valueNoise(p*57.);
    float edge=-d+.028*(aging-.5);
    float lesions=smoothstep(.78,.93,valueNoise(p*45.)+.16*(grit-.5))*smoothstep(.45,.69,spots);
    float dry=smoothstep(.64,.79,aging+.245*exp(-18.*max(0.,edge)));
    float gold=smoothstep(-.1,1.1,r*.91+.47*spots+.16*sin(4.*a)-.18);
    vec3 pigment=mix(vec3(.32,.28,.016),vec3(1.12,.54,.012),gold);
    pigment=mix(pigment,vec3(.72,.135,.006),smoothstep(.44,.89,spots+.22*gold+.21*exp(-8.*abs(d))));
    pigment=mix(pigment,vec3(.105,.023,.006),max(dry,lesions));
    // Successive ranks of veins grow visible as the fan expands.
    float veins=0.,ridge=0.;
    for(int i=0;i<3;i++){
        float k=exp2(float(i));
        float u=fract(st.x*k+.035*sin(st.y*8.+a*19.))-.5;
        float vis=smoothstep(.055*k,.24*k,r+.065*sin(11.*a));
        veins+=vis*bell(u/.115);
        ridge+=vis*bell((u-.12)/.14);
    }
    vec3 n=normalize(vec3(across*(fluting+.105*(ridge-veins)+.125*(fib-.5))+.12*p,1.));
    vec3 key=normalize(vec3(-.8,.65,.44+.09*sin(t)));
    float sun=.49+.51*smoothstep(-.66,.14,-p.x+.38*p.y+.32*(spots-.5)+.055*sin(t));
    float scatter=.36+.36*(1.-sin(f))*.5+.28*max(0.,dot(n,key));
    vec3 col=pigment*sun*scatter*(.59+.61*aging+.21*grit)*(.95+.41*veins-.23*ridge);
    col+=vec3(.75,.84,.97)*.22*pow(max(0.,dot(n,normalize(key+vec3(0,0,1)))),24.)*(.3+grit)*sun;
    col*=.54+.46*smoothstep(.001,.012,edge);
    col+=vec3(1.,.57,.09)*.66*bell(d*290.)*sun;
    return col;
}
// Spherical cap in leaf coordinates. Dark contact, focused light opposite key.
vec3 bead(vec3 c,vec2 p,vec2 center,float size,float t){
    vec2 q=(p-center)/size;
    q.y*=.93;
    float l=length(q);
    if(l>1.85)return c;
    vec2 light=vec2(-.85,.53);
    c*=1.-.68*bell(length(q+.46*light)*1.27);
    float z=sqrt(max(0.,1.-l*l));
    vec2 focus=center+size*q*(.58+.37*z);
    vec3 transmitted=tissue(focus,blade(focus),t);
    vec3 drop=transmitted*(.09+.72*z*z)+vec3(.024,.045,.058)*(1.-z);
    drop*=.48+.52*smoothstep(.01,.48,z);
    drop+=vec3(1.,.65,.11)*2.8*bell((l-.71)*6.)*smoothstep(.22,.73,-dot(q,light));
    drop+=vec3(.16,.24,.35)*smoothstep(.31,.59,dot(q,light))*z;
    drop+=vec3(8.,7.,5.)*bell(length(q-light*(.54+.045*sin(t)))*10.);
    float branch=q.y+.44*q.x-.26+.035*sin(16.*q.x);
    drop*=1.-.64*bell(branch*13.)*smoothstep(.18,.64,l);
    drop+=vec3(.96,.99,1.)*bell(length(q-vec2(-.02,.69))*12.);
    float w=1.0/(iResolution.y*size);
    return mix(c,drop,1.-smoothstep(1.-w,1.+w,l));
}
vec3 scene(vec2 uv,float t){
    vec2 p=localLeaf(uv,t);
    float d=blade(p),s=stalk(p);
    vec2 q=localLeaf(uv+vec2(-.031,.046),t);
    vec3 c=pool(uv,t,min(s,d),min(blade(q),stalk(q)));
    float w=1.12/iResolution.y;
    float u=clamp(-p.y,0.,.535);
    vec3 stem=mix(vec3(.77,.47,.055),vec3(.25,.066,.01),smoothstep(.05,.56,u));
    stem*=.29+1.15*bell((p.x-.74*u*u+.005)*96.)+.23*valueNoise(p*270.);
    c=mix(c,stem,1.-smoothstep(-w,w,s));
    if(d<w){
        vec3 leaf=tissue(p,d,t);
        leaf=bead(leaf,p,vec2(-.47,.72),.079,t);
        leaf=bead(leaf,p,vec2(-.595,.77),.025,t);
        leaf=bead(leaf,p,vec2(-.58,.64),.014,t);
        leaf=bead(leaf,p,vec2(.56,.61),.043,t);
        leaf=bead(leaf,p,vec2(.21,.93),.022,t);
        leaf=bead(leaf,p,vec2(.66,.49),.016,t);
        float joint=smoothstep(.0,.11,p.y);
        leaf=mix(stem,leaf,max(joint,smoothstep(-.012,.0,s)));
        c=mix(c,leaf,1.-smoothstep(-w,w,d));
    }
    return c*(1.-.15*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        c+=.25*tonemapAgXPunchy(scene(uv,6.2831853*fract(iTime/3.))*1.55);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
