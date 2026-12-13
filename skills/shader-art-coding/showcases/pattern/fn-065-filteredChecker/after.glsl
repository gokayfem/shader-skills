// Last light • a copper checkerspot on a lavender spike
// @render time=0.25
#define DEBUG_MODE 0 // 0 beauty | 5 filtered markings
const float LIFT = .86;
const float EXPOSURE = 1.13;
const float TURN = 6.283185307;
float maskD(float d,float aa){return 1.-smoothstep(-aa,aa,d);}
float bell(float x){return exp(-x*x);}
float lineDist(vec2 p,vec2 a,vec2 b){
    vec2 v=b-a;
    return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
vec3 meadow(vec2 uv,float t){
    vec2 p=uv+vec2(.018*sin(t),0.);
    float light=exp(-.76*dot(p-vec2(-1.3,.9),p-vec2(-1.3,.9)));
    float leaf=valueNoise(2.1*p)+.35*valueNoise(p*vec2(6.,2.));
    vec3 col=mix(vec3(.002,.009,.016),vec3(.046,.122,.091),leaf*leaf);
    col+=light*vec3(.53,.32,.072)*(.2+leaf);
    for(int i=0;i<80;i++){
        vec3 h=hash33(vec3(i,4,9));
        vec2 c=(h.xy-.5)*vec2(4.,2.6);
        float r=.025+.19*h.z;
        float d=length(p-c);
        float glow=bell((c.x+1.3)*1.1)*bell((c.y-.72)*1.6);
        col+=mix(vec3(.15,.23,.19),vec3(1.9,1.34,.51),glow)
            *maskD(d-r,.007+.027*h.z)*(.012+.53*pow(h.y,4.))*(.55+.45*bell((d-r)*27.));
    }
    for(int i=0;i<12;i++){
        vec3 h=hash33(vec3(i,7,14));
        float d=p.x-4.*h.x+2.+(.9-h.y*1.6)*p.y+.07*sin(t+h.z*6.+p.y);
        col=mix(col,vec3(.021,.067,.031)+light*vec3(.19,.16,.03),.47*bell(d/(.055+h.z*.12))*maskD(p.y+.83-h.z,.14));
    }
    return col;
}
// Stem and overlapping florets, from the shaded side to the tipped lips
vec3 spike(vec3 col,vec2 q){
    float sx=q.x+.66*(q.y-.335)-.015-.082*q.y*q.y;
    float shadow=(.24+.76*smoothstep(.12,.43,q.y))*(1.-.64*bell(length((q-vec2(.023,.265))*vec2(6.,8.))));
    float width=.035-.014*q.y;
    vec3 stem=vec3(.074,.147,.029)*(.34+bell((sx+.01)/width*1.9));
    stem+=vec3(.8,.56,.18)*bell((sx+width-.003)*300.);
    stem*=.62+.54*valueNoise(vec2(520.*sx,q.y*9.));
    col=mix(col,stem*shadow,maskD(abs(sx)-width,.004)*maskD(q.y-.93,.002));
    for(int i=0;i<54;i++){
        float j=float(i);
        vec3 h=hash33(vec3(i,16,1));
        float y=.178+.0145*j+.046*h.y;
        float side=sin(j*2.4+h.z);
        float size=(.62+.84*h.x)*(1.-.58*smoothstep(.59,.99,y));
        vec2 b=(q-vec2(.015-.66*(y-.335)+.082*y*y,y))/size;
        vec2 axis=normalize(vec2(side*1.34-.37,.82+.4*h.z));
        vec2 v=vec2(dot(b,vec2(axis.y,-axis.x)),dot(b,axis));
        v.x+=.018*sin(27.*v.y)*side;
        float u=v.y/.154;
        float d=length(vec2(v.x*(1.+.22*cos(8.*u)),(v.y-.074)*.51))-.041;
        float lip=length(vec2(abs(v.x)-.019,1.3*(v.y-.137)))-.027;
        d=min(d,lip);
        float l=bell((v.x+.016)*32.)*(.26+.74*u*u);
        vec3 petal=mix(vec3(.029,.006,.044),vec3(.46,.126,.63),h.y*l+.15*u);
        petal+=vec3(.94,.56,.84)*bell((d+.004)*150.)*smoothstep(.28,1.,u)*(.2+.8*h.y);
        petal*=.58+.42*bell(30.*v.x)+.19*sin(218.*v.x+8.*u);
        petal+=vec3(.38,.19,.54)*bell((v.x+.017)*185.)*bell((u-.68)*3.);
        petal*=1.-.81*bell(length((v-vec2(.003,.13))*vec2(58.,96.)));
        vec2 pollen=v-vec2(.014*side,.15+.019*h.x);
        float tip=length(pollen)-.005;
        d=min(d,min(tip,lineDist(v,vec2(.0,.13),v-pollen)-.0015));
        petal=mix(petal,vec3(2.4,1.22,.16)*(.6+.4*bell(pollen.x*300.)),maskD(tip,.004));
        col=mix(col,petal*shadow*(.45+.73*h.z),maskD(d,.0045));
    }
    return col;
}
vec3 wing(vec3 bg,vec2 q,float fore,float tilt,float side){
    float a=atan(q.y,q.x+.00001);
    float u=(a+mix(1.53,.37,fore))/mix(1.76,1.03,fore);
    float r=length(q);
    float fan=clamp(u,0.,1.);
    float span=mix(.94+.045*sin(fan*7.),.89+.74*fan,fore)
        *pow(max(.0001,1.-pow(abs(2.*fan-1.),mix(2.5,5.,fore))),.31);
    float v=r/max(.015,span);
    float x=u*mix(10.,9.,fore)+.19*sin(6.*v+2.*a)+.084*sin(18.*u);
    float rib=abs(fract(x)-.5);
    float warp=valueNoise(q*17.)-.5;
    float margin=r-span+.013*cos(TURN*x)+.006*warp;
    // Pigment fields follow veins. Finer interleaving approaches mean coverage.
    vec2 p=vec2(x,v*7.4+.15*sin(3.*x)+.33*sin(7.*a)+.14*warp);
    vec2 w=fwidth(p);
    float c=filteredChecker(p,w);
    vec2 rows=vec2(a*r*174.,r*216.);
    vec2 fw=fwidth(rows);
    float scales=filteredChecker(rows,fw);
    float fuzz=valueNoise(q*vec2(196.,250.)+side*7.);
    float grain=valueNoise(vec2(a*151.,r*34.));
    float vein=smoothstep(.411,.495,rib+.04*warp);
    float ridge=bell((fract(x)-.083)*28.);
    float cut=length(vec2(rib*1.32,(p.y-5.32)*.94));
    float window=maskD(v-.806+.044*sin(3.*x)+.03*warp,.013)
        *smoothstep(.11,.48,r+.075*warp)*(1.-vein);
    window*=smoothstep(.165,.31,cut+.05*warp);
    float glint=bell((a+.4*fore-.1+side*.21+tilt)*3.2);
    vec3 dark=vec3(.009,.004,.003)+vec3(.013,.021,.029)*glint;
    vec3 pigment=mix(vec3(.35,.024,.002),vec3(1.58,.47,.026),c);
    pigment*=.54+.47*grain+.24*warp+.23*cos(x*TURN);
    pigment+=vec3(1.,.66,.23)*smoothstep(.64,.88,v)*c;
    vec3 col=mix(dark,pigment,window);
    float spots=length(vec2(rib,(v-.876-.01*sin(x*4.))*6.));
    float pearl=maskD(spots-.182-.083*sin(4.*x)-.054*warp,.035);
    pearl+=maskD(length(vec2(rib,(v-.944)*9.))-.091,.036);
    col=mix(col,vec3(1.65,1.31,.82),pearl);
    // Narrow raised chitin ridges catch light above the membrane.
    col+=vec3(.31,.165,.084)*ridge*window;
    col+=vec3(.105,.063,.037)*bell((fract(x)-.033)*64.)*maskD(v-.85,.016);
    col+=vec3(.094,.105,.118)*glint*grain*grain*(1.-window);
    col+=vec3(.154,.092,.047)*smoothstep(.961,.998,v)*smoothstep(.42,.84,fuzz);
    col+=vec3(.54,.32,.13)*bell((margin+.009)*186.)*(.4+grain);
    col*= (.43+.63*fuzz+.48*scales)*(.86-.34*side+.68*sin(tilt))
        *(.22+.78*smoothstep(.04,.46,r));
    col*=mix(.27+.73*smoothstep(.0,.22,-q.y-.19*q.x),1.,fore);
#if DEBUG_MODE == 5
    col=vec3(c);
#endif
    return mix(bg,col,maskD(margin+.008*(fuzz-.5),.0038)*smoothstep(0.,.008,min(u,1.-u)));
}
vec3 insect(vec3 col,vec2 q,float t){
    float side=sign(q.x);
    vec2 b=vec2(abs(q.x),q.y);
    vec3 brown=vec3(.008,.003,.002);
    float k=clamp((q.y-.248)/.58,0.,1.);
    float ax=.026+k*(.243+.12*k-.066*side+.031*sin(t+side));
    float ant=length(vec2(b.x-ax,q.y-.248-k*.58));
    col=mix(col,brown+vec3(.32,.17,.047)*bell((b.x-ax+.003)*490.),maskD(ant-.004-.008*bell((k-.97)*21.),.003));
    for(int i=0;i<3;i++){
        float y=.165-float(i)*.058;
        vec2 knee=vec2(.106+.023*float(i),y+.071);
        vec2 foot=vec2(.043+.012*float(i),y+.158-.023*side);
        float leg=min(lineDist(b,vec2(.02,y),knee),lineDist(b,knee,foot));
        col*=1.-.56*bell(length(b-foot)*55.);
        col=mix(col,brown+vec3(.32,.15,.036)*bell(length(b-knee)*158.),maskD(leg-.005,.003));
    }
    // Feeding tube curls down into a floret.
    float h=clamp((q.y-.29)/.093,0.,1.);
    float tube=length(vec2(q.x+.041*h*h,q.y-.29-.093*h));
    col=mix(col,brown,maskD(tube-.005,.003));
    float fur=valueNoise(vec2(q.x*361.,q.y*112.));
    float seg=cos(95.*q.y);
    float ab=length((q+vec2(0.,.202))*vec2(1.,.156))-.053+.002*seg;
    float thorax=length((q-vec2(0.,.087))*vec2(1.,.52))-.076;
    float head=length(q-vec2(0.,.258))-.057;
    float d=min(head,min(ab,thorax));
    float rim=bell((d+.009)*86.)*(.63-.37*side);
    vec3 shell=brown+vec3(.45,.218,.073)*rim+vec3(.079,.051,.029)*bell((q.x+.018)*42.);
    shell*= (.19+1.84*fur*fur)*(.82+.18*seg*smoothstep(.05,.18,-q.y));
    col=mix(col,shell,maskD(d+mix(.005,.019,smoothstep(-.37,-.05,q.y))*(fur-.5),.004));
    vec2 eye=b-vec2(.042,.262);
    float e=length(eye*vec2(1.,.76));
    vec3 glass=brown+vec3(.074,.043,.018)*bell((e-.023)*161.)+vec3(1.57,1.34,.97)*bell(length(eye-vec2(-side*.01,.014))*200.);
    return mix(col,glass,maskD(e-.026,.003));
}
vec3 sampleGarden(vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=TURN*fract(iTime/3.);
    vec3 col=meadow(uv,t);
    float roll=.31+.029*sin(t);
    vec2 q=mat2(cos(roll),sin(roll),-sin(roll),cos(roll))*(uv-vec2(.085+.028*sin(t),-.122+.012*cos(t)));
    q.y/=.82;
    col=spike(col,q);
    float side=sign(q.x);
    float tilt=.17+LIFT*pow(.5-.5*cos(t),2.)+.021*sin(2.*t+side);
    vec2 b=vec2(abs(q.x)/cos(tilt+side*.155),q.y);
    b.y-=.24*b.x*sin(tilt);
    col=wing(col,b,0.,tilt,side);
    col=wing(col,b-vec2(0.,.045),1.,tilt,side);
    col=insect(col,q,t);
    col*=EXPOSURE*(1.-.115*dot(uv,uv));
    return tonemapAgXPunchy(max(col,0.));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0.);
    for(int j=0;j<4;j++){
        vec2 offset=vec2(j%2,j/2)*.5-.25;
        sum+=sampleGarden(fragCoord+offset);
    }
    fragColor=vec4(linearToSrgb(.25*sum)+ditherTPDF(fragCoord,0),1.);
}
