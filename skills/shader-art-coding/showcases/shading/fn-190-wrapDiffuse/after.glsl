// Wild garnet | a sunbreak in the brambles
// @render time=0.16
#define DEBUG_MODE 0
const float WRAP = .58;
const float PI_B = 3.14159265;
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
float sqB(float x){return x*x;}
float soft(float x,float w){return exp(-sqB(x/w));}

// Defocused canes and apertures between leaves.
vec3 orchard(vec2 u,float t){
    vec2 v=u+.038*vec2(sin(t),cos(t)*.4);
    float a=fbm(v*1.65,4)+.23*fbm(v*5.,3);
    float gl=exp(-dot(v+vec2(1.14,-.68),v+vec2(1.14,-.68))*1.24);
    vec3 c=mix(vec3(.001,.005,.007),vec3(.036,.135,.085),smoothstep(-.21,.38,a));
    c+=vec3(.36,.31,.1)*gl*(.6+a);
    for(int i=0;i<65;i++){
        vec3 h=hash33(vec3(i,19,5));
        vec2 d=v-(h.xy-.5)*vec2(4.,2.4)-.02*sin(t+h.zx*6.);
        float r=.035+.18*h.z;
        float disc=1.-smoothstep(.82,1.23,length(d)/r);
        c+=mix(vec3(.13,.37,.31),vec3(1.,.89,.47),gl)*(.025+1.5*gl*gl)*sqB(h.y)*disc;
    }
    for(int i=0;i<7;i++){
        float j=float(i);
        vec2 b=turn(.9*hash11(j)-.54)*(v-vec2(3.7*hash11(j+21.)-1.85,-.8));
        b.x+=.13*sin(b.y*2.+j);
        float shade=.76*soft(b.x,.07);
        for(int k=0;k<4;k++){
            float side=k%2==0?1.:-1.;
            vec2 p=turn(side*.52)*(b-vec2(side*.26,float(k)*.54+hash11(j)*.6));
            shade=max(shade,.89*(1.-smoothstep(.37,1.27,length(p/vec2(.48,.18)))));
        }
        c=mix(c,vec3(.006,.022,.012)*(1.+3.*gl),shade);
    }
    // A nearby bramble leaflet, well outside the focal plane.
    vec2 leaf=turn(-.45)*(u+vec2(1.47,.64)+.035*sin(t+.8));
    float mid=leaf.y-.09*sin(leaf.x*3.);
    float f=abs(mid);
    float silhouette=length(vec2(leaf.x*.96,f*2.45))+.23*leaf.x+.034*sin(leaf.x*43.+mid*5.);
    float veins=soft(mid,.038)+.48*soft(sin(leaf.x*12.-f*7.),.52);
    vec3 green=mix(vec3(.002,.013,.008),vec3(.09,.19,.026),smoothstep(-.3,.59,mid+.1*veins+.17*a));
    c=mix(c,green,1.-smoothstep(.82,1.12,silhouette));
    return c+gl*vec3(.06,.041,.013);
}

// Golden-angle growth around a tapered receptacle.
vec4 fruit(int i){
    float f=float(i), y=(f+.5)/92.*2.-1.;
    vec3 h=hash33(vec3(i,3,7))-.5;
    float a=f*2.399963+.096*h.x;
    float r=sqrt(1.-y*y)*(.495+.128*y);
    return vec4(vec3(r*cos(a),y*.614,r*sin(a))+.055*h,.135+.036*h.z);
}
// Pinched, folded calyx. Return signed margin, lateral coordinate and growth.
vec3 blade(vec2 p,float k,float t){
    float angle=k*.746+.13*sin(5.*k)+.043*sin(t+.7*k);
    vec2 v=turn(angle)*(p-vec2(0,.713));
    float s=-v.y/(abs(k)>2.5?.186:(.33+.17*hash11(k+24.)));
    float a=clamp(s,0.,1.);
    float spine=.053*sin(a*5.+k)*a+.016*a*a*sin(t+k);
    float tooth=abs(fract(17.*a+2.*k)-.5);
    float width=.111*pow(max(0.,sin(PI_B*a)),.78)*(1.23-.77*a)*(.93+.14*tooth);
    return vec3(max(abs(v.x-spine)-width,max(-s,s-1.)*.3),(v.x-spine)/max(.001,width),s);
}
vec3 picture(vec2 u,float t,vec3 c){
    vec2 p=turn(-.39+.063*sin(t)+.013*sin(2.*t))*(u-vec2(.12,.67))+vec2(0,.656);
    vec3 L=normalize(vec3(-1.,.53,-.24+.59*sin(t+.55)));
    vec3 sun=vec3(1.,.81,.56);
    float x=(p.x-.85*sqB(p.y-.65))/.041;
    if(p.y>.60 && abs(x)<1.){
        float ridge=valueNoise(vec2(x*12.,p.y*11.));
        vec3 n=normalize(vec3(x+.23*ridge,-.26*x,sqrt(max(0.,1.-x*x))));
        c=vec3(.21,.31,.045)*(.11+2.5*wrapDiffuse(n,L,.4))*(.37+ridge)*smoothstep(.62,.8,p.y);
    }
    float z=-2.,hairZ=-2.,strand=0.,velvet=0.,tip=0.;
    vec4 b=vec4(0.);
    int id=0;
    if(abs(p.x)<.98 && abs(p.y)<1.01){
        for(int i=0;i<92;i++){
            vec4 q=fruit(i);
            vec2 v=p-q.xy;
            if(dot(v,v)>.1225)continue;
            // Stretch each drupelet along its growth axis. Ray in unit shape space.
            vec3 axis=normalize(q.xyz-vec3(0,.11,0));
            float e=.34+.16*hash11(float(i)+53.);
            float a=1.-e*axis.z*axis.z, h=dot(v,axis.xy);
            float m=e*h*axis.z/a;
            float d=m*m+(q.w*q.w+e*h*h-dot(v,v))/a;
            if(d>0. && q.z+m+sqrt(d)>z){z=q.z+m+sqrt(d);b=q;id=i;}
            // Curled remnants of the pistils, rooted in the outer pole.
            vec3 seed=hash33(vec3(i,17,28));
            vec3 outDir=normalize(axis+.46*(seed-.5));
            vec2 dir=normalize(outDir.xy+vec2(.00001,0));
            float pole=q.w*inversesqrt(1.-e*sqB(dot(axis,outDir)));
            vec2 root=v-outDir.xy*pole;
            float len=.025+seed.y*.076;
            float f=clamp(dot(root,dir)/len,0.,1.);
            vec2 bend=dir*f*len+vec2(-dir.y,dir.x)*f*(.033*sin(f*3.8+seed.x*5.)+.03*(seed.z-.5));
            float dist=length(root-bend);
            float ht=q.z+outDir.z*(pole+f*len)+.005;
            if(dist<.008 && ht>hairZ){
                strand=1.-smoothstep(.0005,.0054,dist+.0021*f-.002*soft(f,.12));
                tip=f;
                hairZ=ht;
            }
            if(abs(d)<.005 && q.z+m>-.13){
                float az=atan(v.y,v.x==0. ? 1.e-7 : v.x);
                float cell=floor(az*34.);
                float jitter=hash12(vec2(cell,i));
                float bladePos=fract(az*34.)-.5+.28*sin(d*790.+jitter*5.);
                velvet=max(velvet,(1.-smoothstep(.04,.32,abs(bladePos)))*soft(d,.004*jitter+.0002)*jitter*(1.-smoothstep(.0035,.005,abs(d))));
            }
        }
    }
    if(z> -1.){
        vec3 P=vec3(p,z),v=P-b.xyz;
        vec3 axis=normalize(b.xyz-vec3(0,.11,0));
        vec3 N=normalize(v-axis*dot(v,axis)*(.34+.16*hash11(float(id)+53.)));
        float ao=1.,sha=1.;
        for(int i=0;i<92;i++){
            if(i==id)continue;
            vec4 q=fruit(i);
            vec3 dv=q.xyz-P;
            float d=max(length(dv),.001),h=dot(dv,L);
            float r=q.w*1.09;
            ao*=1.-.84*max(dot(N,dv)/d,0.)*min(1.,r*r/(d*d));
            ao*=.56+.44*smoothstep(-.012,.034,d-r);
            if(h>0.)sha=min(sha,smoothstep(-.27*h,.27*h,length(dv-L*h)-r));
        }
        // Wax cells and shallow wrinkles modulate the reflection together.
        vec2 st=P.xy+.31*P.z;
        vec3 cell=valueNoiseD(st*140.);
        vec3 fold=valueNoiseD(st*28.);
        vec3 n=normalize(N+vec3(.085*cell.yz+.092*fold.yz,0.));
        float ripe=hash11(float(id))*.56+.21*fold.x+.23*cell.x;
        vec3 skin=mix(vec3(.25,.0014,.011),vec3(1.,.035,.024),ripe);
        float light=wrapDiffuse(n,L,WRAP);
        float edge=pow(1.-max(0.,N.z),3.);
        float thin=smoothstep(-.2,.85,dot(axis,L));
        vec3 H=normalize(L+vec3(0,0,1));
        float spec=max(dot(n,H),0.);
        c=skin*ao*(vec3(.058,.08,.18)+light*(.19+sha*2.82)*sun);
        c+=vec3(.52,.012,.002)*ao*thin*(.21+edge+.67*light);
        c+=sun*sha*ao*(.17*pow(spec,25.)+1.53*pow(spec,157.))*(.36+cell.x);
        c+=vec3(.066,.12,.17)*ao*(.13+edge)*smoothstep(-.3,.92,n.x);
        c+=vec3(1.,.56,.29)*velvet*edge*ao*(.09+thin);
        #if DEBUG_MODE == 6
        c=vec3(light);
        #endif
    }else c+=velvet*vec3(.52,.34,.13);
    if(hairZ>max(-.18,z))c=mix(c,mix(vec3(.077,.012,.002),vec3(.82,.43,.12),smoothstep(.0,.48,tip))*(.74-.65*p.x),strand);
    // Flared stem socket and two recurved rear sepals.
    vec2 collar=(p-vec2(0,.716))/vec2(.103,.087);
    if(length(collar)<1.){
        vec3 n=vec3(collar,sqrt(max(0.,1.-dot(collar,collar))));
        c=vec3(.12,.19,.024)*(.12+wrapDiffuse(n,L,.37))*(.6+valueNoise(p*91.));
    }
    for(int i=0;i<7;i++){
        float k=i<2 ? (i==0?-2.99:2.94) : float(i)-4.;
        vec3 leaf=blade(p,k,t);
        if(z>-.5 || (p.y>.59 && abs(x)<1.)){
            float shadow=blade(p+vec2(-.039,.027),k,t).x;
            c*=.37+.63*smoothstep(-.017,.058,shadow);
        }
        if(leaf.x<0.){
            float f=leaf.y,s=leaf.z;
            float grain=valueNoise(p*157.);
            float veins=abs(fract(s*11.-.67*abs(f)+.09*grain)-.5);
            float rib=soft(f,.078)+.52*soft(veins,.069);
            float across=.43*f-.44*sign(f)+.29*sin(17.*s+k)+.23*grain+.35*rib;
            vec3 n=normalize(vec3(vec2(across,.7*cos(s*6.+k))*turn(k*.746),.66));
            vec3 pigment=mix(vec3(.027,.076,.014),vec3(.37,.44,.053),.13+grain*.35+rib*.34+s*.19);
            c=pigment*(.12+sun*2.9*wrapDiffuse(n,L,.45))*(.44+.56*s);
            c+=vec3(.66,.61,.19)*soft(leaf.x,.003)*(.35+.63*grain);
        }
    }
    return tonemapAgX(c*1.52/(1.+.19*dot(u,u)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    vec3 bg=orchard((2.*fragCoord-iResolution.xy)/iResolution.y,t);
    vec3 col=vec3(0.);
    for(int i=0;i<9;i++){
        vec2 o=(vec2(i%3,i/3)-1.)/3.;
        col+=picture((2.*(fragCoord+o)-iResolution.xy)/iResolution.y,t,bg)/9.;
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
