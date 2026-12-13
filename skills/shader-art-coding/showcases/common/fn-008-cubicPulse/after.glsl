// Milk of the sun • a swallowtail larva bracing on fennel
// @render time=1.48
const float rise = .152;
const float spread = .63;
const float pitch = .207;
const float turn = 6.2831853;
float wave, phase;

float stalk(float x){return -.405+.042*cos(2.6*x+.4);}
float flex(float x){return cubicPulse(wave,spread,x);}
float back(float x){
    return stalk(x)+.36+.067*cos(2.12*x-.2)+rise*flex(x)
        +smoothstep(.79,1.27,x)*(.048+.024*sin(phase+.4));
}
vec3 grove(vec2 p){
    vec2 q=p+vec2(.015*sin(phase),0.);
    float canopy=valueNoise(q*1.6)+.42*valueNoise(q*3.6);
    float sun=exp(-1.35*dot(q+vec2(.84,-.83),q+vec2(.84,-.83)));
    vec3 c=mix(vec3(.001,.009,.011),vec3(.032,.147,.103),pow(canopy,3.));
    c+=sun*vec3(.65,.53,.19)*canopy;
    for(int j=0;j<56;j++){
        vec3 h=hash32(vec2(j,68));
        vec2 b=(h.xy-.5)*vec2(4.,2.55);
        float d=length(q-b);
        float r=.025+.147*h.z;
        float blur=.015+.125*hash11(float(j));
        c+=(1.-smoothstep(r-blur,r+blur,d))*pow(h.y,3.)*
            (vec3(.12,.23,.12)+sun*vec3(2.,1.63,.85));
    }
    for(int j=0;j<8;j++){
        vec2 h=hash22(vec2(j,21));
        float dx=q.x-(h.x-.5)*4.4+(.6-h.y)*q.y+q.y*q.y*.21;
        c*=.42+.58*smoothstep(.0,.12+.19*h.y,abs(dx));
    }
    return c;
}

// Depth of the near side of a swept, pleated tube. Coordinate u travels
// with the cuticle. Return the squared depth to keep gradients at the rim.
float skin(vec2 p,out vec4 uv){
    float x=p.x;
    float y=p.y-back(x);
    float u=(x-.048*(flex(x-.23)-flex(x+.23)))/pitch;
    u+=.052*sin(u*1.28)+.036*sin(17.*y+u*.73)-.42*y;
    float end=max(abs(x+.064)-1.022,0.)/.226;
    float r=.283-.079*pow(abs(x+.025),2.)+.013*flex(x);
    float v=y/r;
    float f=fract(u+.5)-.5;
    float crease=cubicPulse(0.,.165,f);
    r-=.023*crease+.008*f*f*4.;
    r+=.0033*sin(turn*(u*4.+.06*sin(28.*y)))+.002*valueNoise(vec2(u*4.,y*29.));
    r+=.015*cubicPulse(-.41,.25,v)-.011*cubicPulse(-.62,.103,v);
    uv=vec4(u,v,f,crease);
    return r*r*(1.-end*end)-y*y;
}
float lacquer(vec3 n,vec3 h,float e){return pow(max(0.,dot(n,normalize(h))),e);}
vec3 cuticle(vec2 p,vec4 a,float z2){
    vec4 unused;
    vec2 dx=vec2(.001,0.);
    vec2 grad=vec2(skin(p+dx,unused)-skin(p-dx,unused),skin(p+dx.yx,unused)-skin(p-dx.yx,unused))/.002;
    float z=sqrt(z2);
    vec3 n=normalize(vec3(-grad,2.*z));
    float v=asin(clamp(a.y,-.999,.999));
    vec2 st=vec2(a.x,v);
    vec3 cells=valueNoiseD(st*vec2(32.,39.));
    float m=valueNoise(st*vec2(11.,17.));
    float fleck=cells.x*.45+m*.55;
    float stripe=abs(a.z+.054*sin(9.*v+a.x)+.073*sin(v*4.)+.102*(fleck-.5));
    float ink=1.-smoothstep(.161,.198,stripe);
    ink*=smoothstep(-.92,-.38,v);
    vec3 base=mix(vec3(.44,.68,.049),vec3(.065,.34,.048),smoothstep(-.52,.51,v));
    base=mix(base,vec3(.89,.95,.39),.73*cubicPulse(-.47,.1,v+.06*sin(a.x*turn)));
    base=mix(base,vec3(.005,.008,.009),ink);
    // Interrupted saffron bands and the spiracle below each one
    float row=mod(v+.231,.55)-.275;
    float dotR=length(vec2(stripe*8.5,row*8.))+.26*(fleck-.5);
    float gold=(1.-smoothstep(.82,1.,dotR))*smoothstep(-.33,-.12,v);
    base=mix(base,vec3(1.28,.26,.006),gold);
    float pore=length(vec2((a.z-.044)*21.,(v+.285)*14.));
    base=mix(base,vec3(.014,.009,.003),1.-smoothstep(.82,1.,pore));
    base+=vec3(.66,.33,.065)*cubicPulse(.64,.24,pore);
    base*=.64+.72*fleck;
    n=normalize(n+vec3(cells.yz*.117,0.));
    float ao=(1.-.6*a.w)*mix(.24,1.,smoothstep(-1.,-.24,a.y));
    float sky=smoothstep(-.38,1.,n.y-.56*n.x);
    vec3 light=vec3(.15,.22,.26)+vec3(1.18,1.09,.74)*sky+vec3(.125,.15,.035)*max(-n.y,0.);
    vec3 c=base*light*ao;
    c+=vec3(.48,.71,1.)*(.045*lacquer(n,vec3(.35,.48,1.),8.)+.005)*ao;
    c+=vec3(1.,.91,.55)*(.73*lacquer(n,vec3(-.41,.89,.48),36.)+.19*lacquer(n,vec3(-.45,.76,.45),7.))*ao;
    float rim=pow(1.-n.z,2.)*sky;
    c+=vec3(2.,1.43,.54)*rim*(.55+fleck);
    c+=vec3(.42,.54,.44)*smoothstep(.78,.98,cells.x)*sky*(.32+.68*ink);
    c+=vec3(1.52,1.15,.08)*exp(-12.*z)*sky*(1.-.93*ink);
    return c*smoothstep(-.14,.21,p.y-stalk(p.x));
}

float link(vec2 p,vec2 a,vec2 b,float r,float s){
    vec2 d=b-a;
    float t=clamp(dot(p-a,d)/dot(d,d),0.,1.);
    return length(p-a-t*d)/mix(r,s,t);
}
vec3 scene(vec2 p){
    vec3 c=grove(p);
    // Sparse setae rooted just inside the folded dorsal silhouette.
    if(abs(p.x)<1.09 && abs(p.y-back(p.x)-.245)<.14){
        float id=floor(p.x*24.);
        for(int j=-1;j<=1;j++){
            vec2 h=hash22(vec2(id+float(j),39.));
            float x=(id+float(j)+h.x)/24.;
            vec2 anchor=vec2(x,back(x));
            float lo=.0, hi=.35;
            vec4 local;
            for(int k=0;k<8;k++){
                float mid=.5*(lo+hi);
                if(skin(anchor+vec2(0.,mid),local)>0.) lo=mid;
                else hi=mid;
            }
            anchor.y+=lo-.005;
            vec2 tip=anchor+vec2(-.014+.021*(h.y-.5)+.004*sin(phase+x*4.),.013+.039*h.x*h.x);
            float d=link(p,anchor,tip,.0024,.001);
            c=mix(c,vec3(2.,1.62,.75),.55*(1.-smoothstep(.0,1.42,d)));
        }
    }
    float y=(p.y-stalk(p.x))/.105;
    if(abs(y)<1.){
        float a=asin(y);
        vec2 st=vec2(p.x,a);
        vec3 fibers=valueNoiseD(st*vec2(3.,17.));
        float rib=sin(16.*a+.71*fibers.x+.31*sin(4.*p.x));
        float sap=valueNoise(st*vec2(18.,66.));
        float l=max(0.,.4+.58*y+.12*rib+.13*fibers.z);
        c=mix(vec3(.012,.048,.012),vec3(.42,.54,.052),l*l)*(.47+sap*.7);
        c+=vec3(.65,.69,.19)*pow(max(y,0.),8.);
        c*=mix(.16,1.,smoothstep(.13,.44,back(p.x)-p.y-.09+.14*abs(p.x)));
    }
    vec4 a;
    float z2=skin(p,a);
    if(z2>0.) c=cuticle(p,a,z2);
    for(int j=0;j<11;j++){
        if(j==1||j==2||j==7) continue;
        float x=(float(j)-5.)*pitch;
        if(abs(p.x-x)>.25) continue;
        bool claw=j>=8;
        float up=flex(x);
        vec2 root=vec2(x,back(x)-.089);
        vec2 pad=vec2(x+(claw?.068:-.024)+.026*sin(phase)*up,stalk(x)+.067+rise*up);
        vec2 knee=mix(root,pad,.65)+vec2(claw?-.045:.021,0.);
        float w=claw?.034:.076;
        float t=(p.y-pad.y)/(root.y-pad.y);
        float d=min(link(p,root,knee,w*1.34,w*.8),link(p,knee,pad,w*.8,w*.59));
        if(abs(y)<1. && z2<0.) c*=1.-.96*exp(-13.*length((p-pad-vec2(.028,-.024))*vec2(.82,1.35)))*(1.-up);
        if(d<1.){
            float rings=sin(t*48.+d*2.+sin(72.*p.x));
            vec3 body=c;
            float h=(p.x-mix(pad.x,root.x,t))/w;
            c=mix(vec3(.028,.011,.004),vec3(.26,.42,.047),smoothstep(.03,claw?.48:.19,t+.027*rings));
            c*=.51+.39*max(0.,-h)+.17*valueNoise(vec2(p.x*86.,t*23.));
            c*= (.17+.64*(1.-d*d))*(.85+.15*rings)*(1.-.45*smoothstep(.19,.67,t));
            c+=vec3(.36,.25,.095)*cubicPulse(.78,.16,d)*(.55+.45*rings)*smoothstep(.24,.72,-h);
            if(z2>0.) c=mix(c,body,smoothstep(.18,.76,t+.26*d*d));
        }
    }
    // Dark chitin capsule
    vec2 h=p-vec2(1.142,back(1.142)-.025);
    vec2 q=vec2(h.x-.24*h.y,h.y)/vec2(.167,.187);
    float rr=dot(q,q)+.065*cubicPulse(-.19,.27,q.x)*smoothstep(.39,.9,q.y);
    if(z2>0.) c*=.32+.68*smoothstep(.97,1.52,rr);
    // Small mouthpart below the shield
    float jaw=link(h,vec2(.018,-.135),vec2(.071+.012*sin(phase*2.),-.193),.045,.018);
    if(jaw<1.) c=vec3(.087,.033,.006)*(1.1-jaw)+vec3(.15,.12,.069)*cubicPulse(.62,.18,jaw);
    if(rr<1.){
        vec3 n=vec3(q,sqrt(max(0.,1.-rr)));
        vec3 grain=valueNoiseD(q*22.);
        n=normalize(n+vec3(.057*grain.yz,0.));
        float ink=sin(12.*q.x+3.*q.y*q.y+1.4*q.y+grain.x*.45+1.24*sin(4.*q.y+q.x*3.));
        c=mix(vec3(.008,.007,.005),vec3(.66,.77,.092),smoothstep(.13,.35,ink));
        c*= (.16+1.04*max(n.y,0.))*(.74+.48*grain.x);
        c*=.5+.5*smoothstep(-1.,-.53,q.x);
        c+=vec3(.84,.97,1.)*(.012*max(n.z,0.)+.57*lacquer(n,vec3(-.39,.61,.7),29.));
        c+=vec3(2.,1.45,.38)*pow(1.-n.z,2.)*max(n.y,0.);
        for(int j=0;j<5;j++){
            float t=float(j)*.61;
            vec2 e=(q-vec2(.36,-.42)-.22*vec2(cos(t),sin(t)))/.065;
            if(length(e)<1.) c=vec3(.004,.003,.002)+vec3(1.2)*exp(-11.*dot(e+vec2(.26,-.31),e+vec2(.26,-.31)));
        }
    }
    // Capillary beads. The canopy is inverted in transmission, with
    // a dark meniscus and a focused strip on the shaded side.
    for(int j=0;j<3;j++){
        float x=j==0?1.428:(j==1?1.55:-1.49);
        float r=j==0?.078:(j==1?.029:.041);
        vec2 b=(p-vec2(x,stalk(x)+.1+.64*r))/r;
        b.x+=.13*b.y;
        if(abs(y)<1.){
            c*=1.-.85*exp(-2.*dot(b-vec2(.33,-.84),b-vec2(.33,-.84)));
            c+=vec3(.82,1.,.16)*exp(-12.*dot(b-vec2(.57,-.85),b-vec2(.57,-.85)));
        }
        float k=dot(b,b);
        if(k<1. && y>.937){
            vec3 n=vec3(b,sqrt(1.-k));
            c=mix(vec3(.126,.31,.039),vec3(.008,.024,.014),smoothstep(-.3,.15,b.y-.26*b.x+.15*k));
            c*=.19+.81*n.z;
            c+=vec3(.89,1.,.34)*exp(-18.*dot(b-vec2(.29,-.54),b-vec2(.29,-.54)));
            c+=vec3(.56,.8,.71)*(.14+.86*max(n.y,0.))*pow(1.-n.z,2.);
            c+=vec3(1.,.98,.86)*(8.*lacquer(n,vec3(-.55,.58,.65),101.)+.76*lacquer(n,vec3(-.49,.57,.65),12.));
        }
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=turn*fract(iTime/3.);
    wave=mix(-2.65,2.65,fract(iTime/3.));
    vec3 col=vec3(0.);
    for(int i=0;i<2;i++) for(int j=0;j<2;j++){
        vec2 p=(2.*fragCoord+(vec2(i,j)-.5)-iResolution.xy)/iResolution.y;
        vec2 q=mat2(.974,-.227,.227,.974)*p*.936;
        q.y-=.006*sin(phase)*(.3+q.x);
        col+=.25*tonemapAgXPunchy(scene(q)*1.31*exp(-.23*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
