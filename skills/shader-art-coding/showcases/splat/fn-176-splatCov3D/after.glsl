// Last drink before the sun — orthographic macro
// @render time=1.5
#define DEBUG_MODE 0
const int BRISTLES = 1460; // per segment
const float WIDTH = .00111; // world standard deviation
const float REACH = .095;
const vec3 SUN = vec3(1.,.55,.19);
float bell(float x){return exp(-x*x);}
float sq2(vec2 v){return dot(v,v);}
float phase,px,drink;
vec3 grove(vec2 p){
    vec2 uv=p+vec2(.02*sin(phase),.01*cos(phase));
    float f=valueNoise(uv*1.45+7.)+.4*valueNoise(uv*3.3);
    vec3 c=mix(vec3(.001,.004,.007),vec3(.023,.105,.094),smoothstep(.25,1.13,f));
    float sun=exp(-1.45*sq2(p-vec2(-.88,1.08)));
    c+=sun*vec3(.39,.219,.04)*f*f;
    for(int i=0;i<73;i++){
        vec3 h=hash33(vec3(i,21,6));
        vec2 d=uv-(h.xy-.5)*vec2(4,2.5)+.014*vec2(sin(phase+h.z*6.),0.);
        float r=.036+.21*h.z;
        float b=length(d)/r;
        float disk=1.-smoothstep(.74-.42*h.z,1.18+.45*h.z,b);
        c+=mix(vec3(.08,.23,.18),SUN,sqrt(sun))*disk*(.026+sun*1.36)*(.14+h.x);
    }
    return c*(.74+.27*p.y);
}
float blade(float x){return -.42+.145*x-.066*x*x;}
float wave(float i){return sin(phase+.55*i);}
vec2 joint(float i){
    float neck=smoothstep(7.,11.,i);
    float x=-1.19+.188*i+.032*wave(i)+neck*REACH*drink;
    float lift=.112*pow(.5+.5*wave(i-2.),3.)*(1.-neck);
    return vec2(x,blade(x)+.298+lift+neck*(.103-.17*drink));
}
// Rounded projected joints, including the hooked ends of the prolegs.
vec3 link(vec3 c,vec2 p,vec2 a,vec2 b,float r,float s,vec3 base){
    vec2 v=b-a;
    float u=clamp(dot(p-a,v)/max(sq2(v),1e-7),0.,1.);
    vec2 d=p-a-u*v;
    float w=mix(r,s,u);
    float x=dot(d,vec2(-v.y,v.x))/(w*max(length(v),.0001));
    vec3 light=base*(.17+.84*bell((x+.51)*2.))+.104*SUN*bell((x+.65)*7.);
    return mix(c,light,1.-smoothstep(w-px,w+px,length(d)));
}
vec3 legs(vec3 c,vec2 p){
    for(int i=0;i<11;i++){
        if(i==1||i==6||i==7)continue;
        float id=float(i);
        vec2 hip=joint(id)-vec2(0.,.12);
        float x=-1.19+.188*id+(i>7?.082:-.04);
        vec2 toe=vec2(x,blade(x)+.009);
        vec2 knee=mix(hip,toe,.53)+vec2(i>7?-.049:.032,.0);
        float w=i>7?.034:.052;
        c*=1.-.87*exp(-sq2((p-toe)*vec2(13.,70.)));
        c=link(c,p,hip,knee,w*1.2,w,vec3(.12,.039,.009));
        c=link(c,p,knee,toe,w,.018,vec3(.071,.026,.01));
        c=link(c,p,toe,toe+vec2(.031,-.005),.021,.005,vec3(.031,.014,.01));
    }
    return c;
}
vec3 leaf(vec2 p,vec3 c){
    float y=p.y-blade(p.x);
    float edge=.116+.017*sin(5.*p.x)+.007*valueNoise(p*64.);
    if(y>edge+.022)return c;
    float focus=smoothstep(.015,.30,abs(y));
    float u=p.x+.14*sin(6.*y)+.046*valueNoise(p*4.);
    float v=y+.021*sin(3.*u)+.004*valueNoise(p*19.);
    vec2 st=vec2(u-.82*v,v);
    float cell=valueNoise(st*vec2(107.,193.));
    float vein=abs(fract(4.9*(u-.69*v+.23*valueNoise(st*3.)))-.5);
    float fiber=valueNoise(st*vec2(13.,168.));
    float grain=mix(.46*cell+.54*fiber,.5,focus);
    float ribs=(bell(vein*19.)+.34*bell(vein*6.))*(1.-.76*focus);
    vec3 base=mix(vec3(.008,.036,.008),vec3(.22,.38,.041),.34*grain+.52*valueNoise(st*6.)+.14*ribs);
    base*=.43+grain*grain*1.28+.23*ribs;
    base+=vec3(.19,.25,.055)*bell((v+.11)*53.);
    base+=vec3(.13,.21,.23)*bell((v+.15)*25.)*grain*grain;
    base+=SUN*(.25+grain)*bell((y-edge)*145.);
    base*=.13+.96*smoothstep(-.42,.08,y);
    float shade=0.;
    for(int i=0;i<11;i++){
        vec2 j=joint(float(i));
        shade+=exp(-sq2(vec2((p.x-j.x-.087)*4.9,(y+.024)*9.)))*bell((j.y-blade(j.x)-.26)*6.);
    }
    base*=exp(-1.53*shade);
    return mix(c,base,1.-smoothstep(edge-.006,edge+.006,y));
}
// Backlit meniscus with an inverted strip of foliage and focused sunlight.
vec3 dew(vec3 c,vec2 p,float x,float r){
    vec2 d=(p-vec2(x,blade(x)))/r;
    d.y-=(.145-.132*x)*d.x;
    if(dot(d,d)>10.)return c;
    c*=1.-.88*exp(-sq2((d-vec2(.39,0))*vec2(.81,3.7)));
    c+=SUN*.92*exp(-sq2((d-vec2(.81,-.09))*vec2(2.7,9.)));
    vec2 q=(d-vec2(0.,.64))*vec2(1.,1.17);
    float a=length(q);
    float z=sqrt(max(0.,1.-a*a));
    float horizon=q.y+.22*q.x-.55*q.x*q.x+.14;
    vec3 b=mix(vec3(.003,.021,.021),vec3(.133,.255,.014),smoothstep(-.082,.078,horizon));
    b+=vec3(.24,.35,.058)*bell(horizon*26.);
    b+=vec3(.17,.29,.33)*bell((a-.89)*18.)*smoothstep(.15,.65,q.y);
    b+=SUN*.42*bell((horizon-.23)*42.)*z;
    b+=vec3(.41,.6,.77)*bell((d.y-.035)*29.)*z;
    b+=SUN*2.4*exp(-sq2((q-vec2(.33,-.46))*vec2(3.8,6.)));
    b*=.12+.88*z;
    b+=vec3(.32,.53,.62)*bell((a-.94)*17.)*max(0.,-q.x);
    b+=vec3(7.,5.,2.)*exp(-sq2((q-vec2(-.43,.58))*vec2(8.,15.)));
    b+=vec3(.55,.91,1.)*bell((a-.83)*24.)*max(q.x,0.);
    b+=vec3(2.)*bell(length(q-vec2(-.23,.62))*24.);
    return mix(c,b,smoothstep(-.1,.04,d.y)*(1.-smoothstep(1.-px/r,1.+px/r,a)));
}
vec3 face(vec3 c,vec2 p){
    vec2 h=joint(10.)+vec2(.158,-.062);
    vec2 d=p-h;
    if(length(d)>.35)return c;
    vec2 chin=h+vec2(.091,-.084);
    vec2 jaw=chin+vec2(.067,-.05+.016*sin(phase*2.));
    c=link(c,p,chin,jaw,.048,.023,vec3(.23,.052,.006));
    c=link(c,p,jaw,jaw+vec2(.031,-.003),.021,.004,vec3(.064,.015,.007));
    vec2 q=d/vec2(.169,.166);
    q.x+=.13*q.y*q.y;
    float a=length(q);
    float pit=valueNoise(q*26.);
    vec3 b=vec3(.062,.018,.006)*(.15+.56*max(0.,q.y)+.29*pit);
    float ridge=q.y+.19*q.x-.14*q.x*q.x+.025*pit;
    b*=1.-.72*bell((ridge+.35)*36.);
    b+=SUN*.76*bell((a-.96)*17.)*max(q.y,0.);
    b+=vec3(.25,.35,.42)*bell((ridge-.54)*8.)*bell((q.x-.13)*1.8)*(.26+.89*pit);
    b+=vec3(.41,.56,.69)*bell((a-.87)*20.)*max(0.,q.x)*(.28+pit);
    b+=SUN*1.1*exp(-sq2((q-vec2(-.26,.71))*vec2(6.,13.)));
    c=mix(c,b,1.-smoothstep(.98,1.02,a));
    for(int i=0;i<5;i++){
        float t=float(i)*.76;
        vec2 e=q-vec2(.29+.31*cos(t),-.24+.32*sin(t));
        float r=.063+.036*sin(t);
        c=mix(c,vec3(.003)+vec3(1.2,1.3,1.4)*bell(length(e/r-vec2(-.29,.42))*3.),1.-smoothstep(r-.018,r+.018,length(e)));
    }
    vec2 feel=h+vec2(.142,-.034);
    return link(c,p,feel,feel+vec2(.089,.033+.034*cos(phase*2.)),.013,.005,vec3(.3,.089,.016));
}
float girth(float i){return .223-.069*pow(abs(i-5.)/5.,3.);}
vec3 pigment(float i){return i>1.5&&i<8.5?vec3(.53,.079,.006):vec3(.009,.006,.005);}
void coat(inout vec3 col,vec2 p,float id,int layer){
    float size=girth(id);
    vec2 q=p-joint(id);
    if(abs(q.x)>.64||abs(q.y)>.69)return;
    if(layer<0){
        vec2 xy=q/vec2(.158,size);
        float z=sqrt(max(0.,1.-sq2(xy)));
        vec3 body=pigment(id)*(.014+.16*max(0.,xy.y+.25))*(.24+.76*z);
        col=mix(col,body,1.-smoothstep(.91,1.,length(xy)));
        return;
    }
    for(int j=0;j<BRISTLES/2;j++){
        vec3 h=hash33(vec3(id,j,layer));
        vec3 k=hash33(vec3(id,j,layer+5));
        float a=mix(-.26,1.16,h.x)+float(layer)*1.28;
        if(j%2==0)a=3.141593-a;
        float side=cos(a);
        vec3 n=vec3(1.42*(h.y-.5),side,sin(a));
        vec3 root=n*vec3(.163,size*.87,.18);
        float len=(.081+.174*h.z+.123*pow(k.x,9.))*(.8+.2*side);
        len*=.96+.078*sin(id*4.+a*4.);
        float sweep=-.29+.11*sin(id*5.+a*7.)+.089*sin(phase+id*.51+a)+.49*smoothstep(8.,11.,id);
        vec3 axis=normalize(n+vec3(sweep+.68*(k.x-.5),.77*(k.y-.5),.16));
        vec2 d=q-root.xy-.48*len*axis.xy;
        if(abs(d.x)>.29||abs(d.y)>.29)continue;
        // Bend across the projected tangent. Keep the root fixed as the tip flexes.
        float bend=clamp(dot(d,axis.xy)/(len*sq2(axis.xy)+.004),-.7,.7);
        d.x-=len*(bend*bend-.23)*(.26*(k.z-.5)+.082*cos(phase+id*.57+a));
        mat3 cov=splatCov3D(axis,len*.225,WIDTH*(.48+.82*k.z));
        mat2 C=mat2(cov);
        mat2 F=C+mat2(.18*px*px);
        float m=dot(d,inverse(F)*d);
        if(m>10.)continue;
        float w=exp(-.5*m)*sqrt(max(0.,determinant(C)/determinant(F)));
        float u=dot(d,axis.xy)/(len*sq2(axis.xy)+.0001);
        float key=clamp(.43+.66*side-.32*n.x,0.,1.);
        float rim=bell((a-.15)*2.53);
        float glint=bell((dot(axis,vec3(-.45,.73,.52))-.19)*5.);
        vec3 color=pigment(id)*(.018+1.93*key*key)+SUN*rim*(.68+2.1*h.y)+vec3(.22,.32,.44)*(.066+glint)*(.18+key)*(.36+.5*h.z);
        color*=(.09+2.57*k.y*k.y)*(.16+smoothstep(-.35,.29,u));
        color+=SUN*rim*.64*bell((u-.32)*6.);
        color*=.86+.21*cos(a*14.+id*3.);
#if DEBUG_MODE == 5
        color=vec3(w);
#endif
        col=mix(col,color,w*.974);
    }
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    px=2./iResolution.y;
    phase=6.283185307*fract(iTime/3.);
    drink=.5-.5*cos(phase);
    vec3 c=leaf(p,grove(p));
    c=legs(c,p);
    c=dew(c,p,1.245,.128);
    c=dew(c,p,1.49,.042);
    c=face(c,p);
    for(int layer=-1;layer<=1;layer++)
        for(int i=0;i<11;i++)coat(c,p,float(i),layer);
    c*=1.22*exp(-.19*dot(p,p));
    fragColor=vec4(linearToSrgb(tonemapAgX(c))+ditherTPDF(fragCoord,0),1.);
}
