// Amber chord
// @render time=1.41
#define AA 3  // samples per axis
const vec3 A=vec3(0), B=vec3(.86,1.26,0), C=vec3(-.86,1.26,0);
const float rim=.135;
const vec3 V=vec3(0,-.72,.693974);
const mat3 basis=mat3(vec3(1,0,0),vec3(0,.48,.877268),vec3(0,-.877268,.48));
vec3 tip, bend;
vec3 local(vec3 p){return (p-tip)*basis;}
vec3 projectPick(vec3 p){return closestPointOnTriangle(p,A,B,C);}
float shell(vec3 p){
    vec3 q=projectPick(p);
    return length(vec2(max(0.,length(p.xy-q.xy)-rim),p.z))-.031;
}
// Project along the key to the plane of the pick.
float shade(vec3 p){
    vec3 l=vec3(-.91,-.37,1.)*basis;
    vec3 x=local(p);
    float t=-x.z/l.z;
    vec3 h=x+l*t;
    float w=.012+.17*abs(t);
    return mix(1.,.16+.84*smoothstep(rim-w,rim+w,length(h-projectPick(h))),smoothstep(-.08,.04,t));
}
float bell(float x){return exp(-x*x);}
vec3 soundboard(vec3 p){
    vec2 h=p.xy+vec2(1.12,-.41);
    float r=length(h);
    float y=p.y+.026*valueNoise(p.xy*1.2)+.005*p.x;
    float g=valueNoise(vec2(.83*p.x,y*53.));
    float fiber=valueNoise(vec2(7.*p.x,181.*y));
    float ring=y*92.+valueNoise(vec2(.36*p.x,22.*y))*3.;
    float late=pow(.5+.5*cos(ring),6.);
    vec3 wood=vec3(.54,.224,.087)*(.42+.56*g+.31*fiber-.29*late);
    if(r<1.67){
        // Intersect the exposed end grain below the soundboard.
        float wall=(sqrt(max(0.,1.67*1.67-h.x*h.x))-h.y)*V.z/(-V.y);
        if(wall>.086) return vec3(.007,.003,.002)*(1.+2.*bell((r-1.4)*7.));
        float cut=valueNoise(vec2(h.x*149.,wall*36.));
        return vec3(.32,.107,.035)*(.51+.72*cut)*exp(-25.*wall)*shade(p);
    }
    if(r<1.682) wood*=1.6;
    float k=abs(r-1.96);
    if(k<.167) wood=vec3(.029,.009,.004)*(.65+fiber);
    if(abs(k-.139)<.009||abs(k-.102)<.006||abs(k-.078)<.005) wood=vec3(.91,.62,.32)*(.57+.61*g);
    if(k<.069){
        float a=atan(h.y,h.x);
        float b=abs(fract(a*24.82817)-.5);
        float pearl=fbm(p.xy*39.,3);
        vec3 nacre=mix(vec3(.043,.24,.24),vec3(.92,.76,.48),smoothstep(-.27,.22,pearl+.16*sin(a*40.)));
        wood=mix(nacre,vec3(.028,.012,.009),smoothstep(.36,.435,b+k*6.));
    }
    float lit=shade(p);
    float restY=p.y-.46*.37;
    float dist=abs(mod(restY,.39)-.195);
    if(abs(restY+.195)<.195){
        float falloff=1.-.08*max(0.,abs(p.x-.46*.91-tip.x)-.16);
        dist=abs(restY+.195-(bend.y+.37*bend.z)*falloff);
    }
    if(abs(p.y-.46*.37)<1.16) lit*=1.-.63*bell(dist*17.);
    float window=bell((p.x+1.78+p.y*.43)*1.52);
    return (wood*(.048+lit*1.34)+vec3(.19,.25,.35)*window*(.6+.55*fiber))*exp(-.23*dot(p.xy,p.xy));
}
float stroke(float x,float w){return 1.-smoothstep(w,w+.003,abs(x));}
// Gilt rising sun over engraved peaks
float foil(vec2 p){
    vec2 v=p-vec2(0,.855);
    float d=length(v);
    float mask=stroke(d-.276,.003)+stroke(d-.296,.001);
    if(d<.273){
        float a=0.;
        if(d>.01) a=atan(v.y,v.x);
        float ridge=.036-.82*abs(v.x+.04)+.029*sin(38.*v.x);
        ridge=max(ridge,-.036-.6*abs(v.x-.133));
        float sky=smoothstep(ridge,ridge+.004,v.y);
        float sun=length(v-vec2(0,.056));
        float ray=stroke(sin(19.*a)*d/19.,.0013)*smoothstep(.138,.19,d);
        mask+=sky*(1.-smoothstep(.083,.087,sun)+ray+stroke(sun-.099,.002));
        mask+=stroke(v.y-ridge,.003)+(1.-sky)*stroke(sin((v.y-ridge*.42)*144.),.17)*smoothstep(.03,.09,ridge-v.y);
    }
    return clamp(mask,0.,1.);
}
vec3 resin(vec3 p,vec3 n){
    vec2 s=p.xy*vec2(3.8,4.9);
    vec2 flow=vec2(fbm(s*.84,5),fbm(s+8.,4));
    float m=fbm(s+.94*flow,5);
    float layer=fbm(s*.86+flow+1.2,4);
    float light=smoothstep(-.18,.25,m+.6*layer);
    vec3 w=mix(vec3(.012,.001,.0004),vec3(.34,.052,.009),light*light);
    w+=vec3(1.28,.46,.09)*smoothstep(.21,.55,m+.44*layer);
    float edge=length(p.xy-projectPick(p).xy);
    w*=.69+.5*p.y+.85*smoothstep(.06,.136,edge);
    vec3 R=reflect(-V,n);
    float stripe=p.x+.61+.42*(p.y-1.14)+.43*tip.y+.23*tip.x;
    float card=bell(stripe*6.)+.28*bell((stripe-.17)*26.);
    w*=.32+.68*smoothstep(.272,.31,length(p.xy-vec2(0,.855)));
    float grit=valueNoise(p.xy*174.);
    // Fine scuffs fan out from the playing edge.
    float wear=0.;
    for(int i=0;i<6;i++){
        float f=float(i);
        float x=p.x+(f*.145-.34)*p.y;
        float scratch=valueNoise(vec2(x*213.+f*42.,p.y*6.));
        wear+=smoothstep(.78,.99,scratch);
    }
    wear*=1.-smoothstep(-.05,.37,p.y);
    card+=wear*.41;
    float ink=clamp(foil(p.xy)+stroke(edge-.077,.002),0.,1.);
    vec3 gold=vec3(1.65,.81,.21)*(.33+2.3*bell((p.x+p.y*.64-.56)*9.)+grit*.52);
    w=mix(w,gold,ink);
    vec3 spec=vec3(.57,.76,1.)*(.006+card*.24*(.85+.3*grit))*(1.-ink);
    spec+=vec3(4.,3.3,2.6)*bell((R.z-.88)*21.);
    spec+=vec3(.55,.74,1.)*1.8*bell((R.x+.75)*13.);
    // Warm internal edge return, strongest opposite the key.
    float lip=smoothstep(.12,.164,edge);
    w+=vec3(.57,.135,.016)*lip*(.58+.46*n.x);
    return w+spec;
}
// At the centerline, project the resting wire onto the triangular core,
// expand in-plane by the corner radius, then clear bevel + wire radius.
vec3 contact(float t){
    vec3 rest=local(vec3(tip.x,-.195,0));
    vec3 delta=rest-projectPick(rest);
    delta.xy*=max(0.,1.-rim/max(.00001,length(delta.xy)));
    vec3 offset=basis*(delta*max(0.,(.031+.023)/max(.00001,length(delta))-1.));
    // Free vibration begins as the rounded edge clears the third string.
    float age=max(t-3.09946,0.);
    offset+=basis[2]*.0165*sin(17.*age)*exp(-2.1*age)*(1.-smoothstep(5.7,6.25,t));
    return offset;
}
vec3 shot(vec2 uv,float t){
    tip=vec3(-.08+.095*cos(t),-.195+.32*sin(t),.29+.153*cos(t));
    bend=contact(t);
    uv=1.29*mat2(.97437,-.22495,.22495,.97437)*uv;
    vec3 o=vec3(uv.x,uv.y*V.z,-uv.y*V.y)+vec3(0,0,.99);
    vec3 p=o+V*((-.46-o.z)/V.z);
    vec3 col=soundboard(p);
    float depth=-9.;
    for(int i=0;i<6;i++){
        float f=float(i), y=(f-2.5)*.39,r=.031-.004*f;
        vec3 offset=i==2?bend:vec3(0);
        vec3 center=vec3(o.x,y,0)+offset*(1.-.08*max(0.,abs(o.x-tip.x)-.16));
        float z=dot(center-o,V);
        vec3 b=o+V*z-center;
        if(length(b)<r){
            float h=sqrt(max(0.,r*r-dot(b,b)));
            vec3 n=(b+V*h)/r;
            float a=atan(n.z,n.y);
            if(a<0.) a+=6.2831853;
            float frequency=336.+f*25.;
            float phase=o.x*frequency+a;
            float visible=1.-smoothstep(2.3,4.6,frequency*2.58/iResolution.y);
            float wind=i<4?.71+.29*visible*cos(phase):1.;
            float coil=i<4?.117*visible*sin(phase):0.;
            float panel=bell((o.x+.98-.54*y)*2.2)+.6*bell((o.x-1.46-.28*y)*4.);

            float key=shade(center);
            float hot=bell((a-2.02+coil)*7.);
            float fill=bell((a-3.1)*6.);
            vec3 metal=i<4?vec3(1.,.52,.16):vec3(.73,.84,.95);
            col=metal*(.065+key*(.19+(.76+panel*7.)*hot)+.51*fill)*wind;
            col+=vec3(.78,.88,1.)*hot*key*wind*(.21+panel);
            depth=z+h;
        }
    }
    float u=2.;
    for(int i=0;i<26;i++){
        vec3 q=local(o+u*V);
        float d=shell(q);
        if(d<.0002){
            vec2 e=vec2(.0001,0);
            vec3 n=normalize(vec3(shell(q+e.xyy)-shell(q-e.xyy),shell(q+e.yxy)-shell(q-e.yxy),shell(q+e.yyx)-shell(q-e.yyx)));
            col=resin(q,basis*n);break;
        }
        u-=d;
        if(u<depth||u< -2.) break;
    }
    return tonemapAgXPunchy(col);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        sum+=shot(uv,6.2831853*fract(iTime/3.));
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
