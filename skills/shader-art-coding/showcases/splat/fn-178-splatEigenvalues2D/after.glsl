// Canopy reflex — Tokay gecko
// @render time=0.9
const float TAU_EYE=6.283185307;
const float DEFOCUS=0.024;
const float REACTION=0.58;
float sqE(float x){return x*x;}
float bell(float x){return exp(-x*x);}

// Project two aperture generators through a slightly oblique cornea.
vec2 aperture(vec2 p,float light){
    float width=mix(.43,.084,light);
    vec2 u=vec2(width,.09*width),v=vec2(-.087,.54-.044*light);
    vec3 C=u.xxy*u.xyy+v.xxy*v.xyy;
    vec2 axes=sqrt(splatEigenvalues2D(C));
    float a=.5*atan(2.*C.y,C.x-C.z);
    return (mat2(cos(a),-sin(a),sin(a),cos(a))*p)/axes;
}

// Scale dome with a lowered seam where two growth centers compete.
vec3 scales(vec2 x){
    vec2 id=floor(x);
    float d=8.,e=8.,pigment=0.;
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 k=id+vec2(i,j);
        vec2 r=k+.12+.76*hash22(k)-x;
        float f=dot(r,r);
        if(f<d){e=d;d=f;pigment=hash12(k);}
        else e=min(e,f);
    }
    float gap=e-d;
    float cap=exp(-2.55*d);
    return vec3(cap*(.52+.48*smoothstep(.0,.26,gap)),gap,pigment);
}
float socket(vec2 p){
    return length(p*vec2(.944,1.09))+.018*fbm(p*4.,3)+.046*p.x*p.y;
}
vec3 hide(vec2 p){
    float r=socket(p);
    vec2 u=p/max(.01,length(p));
    vec2 x=p*vec2(9.,12.)+.63*vec2(fbm(p*2.,3),fbm(p*2.+5.,3));
    x+=u*(2.4*smoothstep(.75,1.19,r)-2.);
    vec3 s=scales(x);
    float ridge=bell((r-.793)/.081);
    float lip=bell((r-.716)/.019);
    float fold=bell((r-.915-.018*fbm(p*6.,3))/.023);
    float flutes=valueNoise(u*48.);
    float pores=fbm(p*69.,3);
    float height=.029*s.x*(1.-.72*ridge)+.107*ridge+.025*lip-.016*fold
        +.011*flutes*ridge+.003*pores+.06*fbm(p*1.6,3);
    return vec3(height,s.y,s.z);
}
vec3 skin(vec2 p,float r,vec3 L,float day){
    vec3 s=hide(p);
    vec2 h=vec2(.003,0.);
    vec2 g=vec2(hide(p+h).x-hide(p-h).x,hide(p+h.yx).x-hide(p-h.yx).x);
    vec3 n=normalize(vec3(-g/.006+.64*p,1.));
    float cloud=fbm(p*2.5,5)+.28*s.z;
    vec3 base=mix(vec3(.006,.015,.023),vec3(.106,.281,.245),smoothstep(-.24,.52,cloud));
    base=mix(base,vec3(.8,.274,.065),smoothstep(.412,.59,cloud+.13*fbm(p*19.,3)));
    float ridge=bell((r-.774)/.095);
    float lip=bell((r-.716)/.019);
    base=mix(base,vec3(.23,.118,.052)*(1.+fbm(p*32.,4)),ridge);
    float ao=mix(.47+.53*smoothstep(.0,.25,s.y),.85,ridge)*(.48+.52*smoothstep(-.01,.047,s.x));
    float spec=pow(max(0.,dot(n,normalize(L+vec3(0,0,1)))),42.);
    float rim=pow(max(0.,dot(n,normalize(vec3(.83,.35,.57)))),18.);
    vec3 fill=vec3(.135,.23,.32)*(.6+.36*n.y);
    vec3 key=vec3(1.6,1.24,.84)*day;
    return (base*(fill+key*max(0.,.16+.84*dot(n,L)))+key*(.21+lip)*spec+vec3(.1,.18,.21)*rim)*ao;
}
vec3 globe(vec2 p,float r,float light,vec3 L,float day){
    vec2 q=aperture(p,light);
    float m=length(q);
    vec2 u=p/max(.0001,length(p));
    float warp=fbm(p*11.,4);
    // Stretch the stroma radially, preserving its azimuth during constriction.
    float edge=max(.08,length(p)/max(m,.0001));
    float f=(length(p)-edge)/max(.08,.72-edge);
    vec2 st=u*(19.+warp*1.2)+u.yx*vec2(-1,1)*(.9*warp)+u*4.*f;
    float strands=fbm(st,4);
    float fibers=valueNoise(st*2.4);
    float lace=fbm(p*14.+2.*u*strands,4);
    float border=length(p)-edge+.005*warp;
    vec3 iris=mix(vec3(.23,.045,.008),vec3(1.05,.54,.10),smoothstep(.0,.4,f+.22*lace));
    iris=mix(iris,vec3(.25,.36,.24),smoothstep(.49,.96,f+.24*warp));
    iris*=.12+1.7*smoothstep(-.41,.49,strands+.28*fibers+lace*.38);
    iris*=1.-.87*bell((f-.42-.22*valueNoise(st*.38)-.08*lace)/.046);
    iris+=vec3(.94,.55,.18)*max(0.,lace+.3*strands)*1.4;
    iris+=vec3(.77,.44,.095)*bell((border-.017)/.008);
    iris*=smoothstep(.0,.12,.693-r+.019*warp);
    iris=mix(vec3(.0007,.001,.0015),iris,smoothstep(.0,.009,border));
    vec3 N=normalize(vec3(p,sqrt(max(.01,.69-r*r))));
    vec3 R=reflect(vec3(0,0,-1),N);
    vec2 skyUV=R.xy+.1*L.xy;
    float sky=smoothstep(.09,.36,R.y+.66*fbm(skyUV*4.,5));
    float leaves=fbm(skyUV*6.,5)+.23*fbm(skyUV*28.,3);
    sky*=smoothstep(-.23,.03,leaves);
    float sun=pow(max(0.,dot(R,L)),850.)*18.+.57*pow(max(0.,dot(R,L)),48.);
    vec3 reflection=vec3(.38,.69,1.)*sky*.19+vec3(1.,.85,.58)*sun*day;
    reflection+=vec3(.2,.38,.48)*bell((R.y+.84+.13*leaves)/.044)*.078;
    float shadow=smoothstep(.015,.26,.7-r-.11*dot(u,L.xy));
    vec3 transmission=vec3(.092,.137,.175)+vec3(1.13,.89,.65)*day*shadow*(.6-.4*dot(N,L));
    // Thin liquid meniscus catches the opposite side of the overhead light.
    float glint=bell((r-.689)/.0045)*pow(max(0.,dot(u,normalize(-L.xy))),9.);
    reflection+=vec3(.71,.85,1.)*glint*(.5+valueNoise(u*35.))*5.;
    return iris*transmission+reflection*smoothstep(.0,.09,.709-r);
}
vec3 frameEye(vec2 uv,float t){
    float light=.5+.5*sin(t-REACTION);
    vec2 p=uv+vec2(.176,.014)-.012*vec2(sin(t),cos(t));
    float r=socket(p);
    vec3 L=normalize(vec3(-.82+.09*sin(t),.73,.48));
    float day=.17+1.28*smoothstep(-.9,.52,sin(t)+.39*p.x+.26*p.y+.63*fbm(p*1.5,3));
    vec3 col=vec3(0);
    if(r>.694)col=skin(p,r,L,day);
    if(r<.71)col=mix(globe(p,r,light,L,day),col,smoothstep(.695,.708,r));
    return col*exp(-.34*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0);
    float t=TAU_EYE*fract(iTime/3.);
    // Fixed aperture samples. Focus on iris and inner ring of scales.
    float blur=DEFOCUS*smoothstep(.82,1.86,length(uv+vec2(.176,.014)));
    int count=blur>0.0001?24:6;
    for(int i=0;i<24;i++){
        if(i>=count)break;
        float a=float(i)*2.39996323;
        vec2 disk=vec2(cos(a),sin(a))*sqrt((float(i)+.5)/float(count));
        vec2 offset=disk*sqrt(sqE(blur)+sqE(1.17/iResolution.y));
        c+=tonemapAgXPunchy(frameEye(uv+offset,t)*1.65);
    }
    c/=float(count);
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
