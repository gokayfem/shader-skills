// Evening signal • an orthographic macro study
// X follows the blade, Y is up. FLASH scales the near insect only.
// IDs 1 wing case, 2 shield, 3 head, 4 lantern, 5 cuticle,
// 6 eye, 7 leaf, 8 dew.
// @render time=1.2
const float FLASH = 1.0;
vec3 eye,ray,normalHit,localHit,lightPos;
float contact;
float nearest,kind,phase,pulse;
float leaf(vec2 xz){return -.37-.076*xz.x*xz.x+.105*xz.y*xz.y;}
float sq(float a){return a*a;}
float gauss(float a){return exp(-a*a);}
void shell(vec3 center,vec3 radii,vec3 axis,float id){
    vec3 x=normalize(axis),z=normalize(cross(x,vec3(0,1,.001))),y=cross(z,x);
    mat3 basis=mat3(x,y,z);
    vec3 o=((eye-center)*basis)/radii, d=(ray*basis)/radii;
    // In unit ellipsoid space a ray misses when its closest point lies outside r²=1.
    float a=dot2(d), b=-dot(o,d);
    vec3 foot=o+d*(b/a);
    float h=1.-dot2(foot);
    if(h<=0.)return;
    float t=b/a-sqrt(h/a);
    if(t>=nearest)return;
    nearest=t;
    localHit=foot-d*sqrt(h/a);
    normalHit=normalize(basis*(localHit/radii));
    kind=id;
}
void stick(vec3 a,vec3 b,float r){
    vec3 ab=b-a;
    vec3 pa=eye+ray*nearest-a;
    float u=clamp(dot(pa,ab)/dot2(ab),0.,1.);
    float dist=length(pa-u*ab);
    if(kind==7.){
        contact*=1.-.91*gauss(dist/(2.7*r));
        vec3 sun=normalize(vec3(-.44,.79,-.49));
        vec3 flatAB=ab-dot(ab,sun)*sun;
        vec3 flatPA=pa-dot(pa,sun)*sun;
        float k=clamp(dot(flatPA,flatAB)/max(.000001,dot2(flatAB)),0.,1.);
        float penumbra=r+.21*max(0.,dot(k*ab-pa,sun));
        contact*=1.-.72*(r/penumbra)*gauss(length(flatPA-k*flatAB)/penumbra);
    }
    shell(.5*(a+b),vec3(.55*length(ab)+.005,r,r),ab,5.);
    shell(b,vec3(.64*r),ab,5.);
}
void beetle(){
    vec3 X=vec3(1,-.075,0);
    shell(vec3(-.43,.133,0),vec3(.30,.18,.216),X,5.);
    shell(vec3(-.726,.197,0),vec3(.177,.142,.163),X,3.);
    shell(vec3(-.506,.257,0),vec3(.264,.136,.264),X,2.);
    for(int i=0;i<7;i++){
        float f=float(i);
        shell(vec3(-.14+.162*f,.106-.023*f,0),vec3(.173,.151-.0012*f*f,.213-.0016*f*f),X,i>=5?4.:5.);
    }
    for(int s=-1;s<=1;s+=2){
        float side=float(s);
        shell(vec3(-.795,.22,.146*side),vec3(.099,.113,.083),X,6.);
        shell(vec3(.239,.22,.102*side),vec3(.69,.156,.152),vec3(1,-.126,-side*.043),1.);
        vec3 a=vec3(-.858,.288,.045*side);
        for(int i=1;i<=11;i++){
            float f=float(i)/11.;
            vec3 b=vec3(-.858-.52*f,.288+.36*f+.14*sin(3.6*f)+.08*f*sin(phase+side+2.*f),side*(.064+.35*f));
            stick(a,b,.015-.006*f);a=b;
        }
        for(int i=-1;i<=1;i++){
            float j=float(i);
            vec3 a0=vec3(-.31+.22*j,.034,.125*side);
            float stride=(s<0 && i<0)?.224:0.;
            vec3 knee=vec3(-.27+.506*j+stride,.104-.045*j,.34*side);
            vec2 foot=vec2(-.277+.719*j-.055*side+stride,.33*side);
            vec3 ankle=vec3(foot.x,leaf(foot)+.024,foot.y);
            stick(a0,knee,.038);
            stick(knee,ankle,.024);
            for(int k=1;k<=4;k++){
                float t=float(k)/5.;
                vec3 spur=mix(knee,ankle,t);
                stick(spur,spur+vec3(.038*j,-.045,.025*side),.006);
            }
            foot.x+=i==1?.14:-.14;
            vec3 toe=vec3(foot.x,leaf(foot)+.009,foot.y);
            stick(ankle,toe,.015);
            stick(toe,toe+vec3(sign(toe.x-ankle.x)*.028,-.009,.021),.007);
        }
    }
}
vec3 sky(vec2 uv){
    vec3 c=mix(vec3(.0006,.002,.005),vec3(.009,.061,.117),smoothstep(-.8,1.7,uv.y+.42*uv.x+.67*valueNoise(uv*1.8)));
    for(int i=0;i<12;i++){
        vec3 h=hash33(vec3(float(i),7,39));
        float d=uv.x+4.*h.x-2.+(h.y-.5)*uv.y*1.8+.14*sq(uv.y);
        c=mix(c,c*vec3(.29,.43,.37),.75*gauss(d/(.05+.29*h.z)));
    }
    for(int i=0;i<26;i++){
        vec3 h=hash33(vec3(float(i),43,12));
        float d=length(uv-(h.xy-.5)*vec2(4.,2.4)-.048*vec2(cos(phase+h.z*21.),sin(phase+h.x*19.)));
        float r=.035+.16*h.z;
        c+=vec3(.51,.69,.082)*sq(.5+.5*cos(phase+38.*h.y))*(.12*(1.-smoothstep(.84*r,1.09*r,d))+.064*gauss(d/(2.*r)));
    }
    c+=vec3(.022,.059,.067)*gauss(length(uv-vec2(-.97,.44))/.67);
    return c;
}
vec3 render(vec2 uv){
    const float roll=-.21;
    uv=mat2(cos(roll),sin(roll),-sin(roll),cos(roll))*uv;
    ray=normalize(vec3(-.052,-.492,-1));
    vec3 right=normalize(cross(ray,vec3(0,1,0)));
    eye=1.058*(right*uv.x+cross(right,ray)*uv.y)+vec3(-.122,.035,0)-3.*ray;
    kind=0.;nearest=10.;
    contact=1.;
    vec3 base=eye+3.*ray;
    float A=.076*sq(ray.x)-.105*sq(ray.z);
    float B=ray.y+.152*base.x*ray.x-.21*base.z*ray.z;
    float C=base.y-leaf(base.xz);
    float t=3.+(-B-sqrt(max(0.,B*B-4.*A*C)))/(2.*A);
    vec3 p=eye+t*ray;
    if(abs(p.z)<.495+.007*sin(18.*p.x)+.005*valueNoise(p.xz*120.) && abs(p.y-leaf(p.xz))<.003){
        nearest=t; kind=7.;
        normalHit=normalize(vec3(.152*p.x,1,-.21*p.z));
        localHit=p;
    }
    // Condensation beads on the waxy surface, each seated below its equator.
    vec3 dropCenter=vec3(0);

    for(int i=0;i<23;i++){
        vec3 h=hash33(vec3(5,17,i));
        vec2 st=vec2(mix(-1.96,1.94,(float(i)+h.x)/23.),.77*(h.y-.5));
        float radius=.009+.023*h.z;
        if(i==18){st=vec2(1.12,.237);radius=.102;}
        if(i==3){st=vec2(-1.38,-.08);radius=.063;}
        if(abs(st.x)<1.04 && abs(st.y)>.22)continue;
        vec3 center=vec3(st.x,leaf(st)+.29*radius,st.y);
        if(kind==7.)contact*=1.-.94*exp(-dot2((p-center)/radius)*.71);
        float old=nearest;
        shell(center,vec3(radius),vec3(1,0,0),8.);
        if(nearest<old){
            dropCenter=center;

        }
    }
    beetle();
    vec3 col=sky(uv);
    if(kind>0.){
        p=eye+nearest*ray;
        vec3 n=normalHit,q=localHit;
        vec3 dropN=n;
        if(kind==8.){
            vec3 transmitted=refract(ray,n,.751);
            float travel=(leaf(dropCenter.xz)-p.y)/transmitted.y;
            p+=transmitted*travel;
            n=normalize(vec3(.152*p.x,1.,-.21*p.z));
        }
        vec3 albedo=vec3(.016,.012,.009);
        float spec=.3, rough=.19,ao=1.;
        vec3 v=lightPos-p;
        vec3 tint=vec3(.56,.81,1.);
        vec3 grain=vec3(valueNoise(142.*p),valueNoise(p*165.+8.),valueNoise(122.*p+3.))-.5;
        n=normalize(n+.15*grain);
        if(kind==1.){
            // Raised veins and rows of punctures run with the wing case.
            float angle=atan(q.z,abs(q.y)+.00001);
            vec2 st=vec2(q.x*30.,angle*2.75+q.x*.52+.22*q.x*q.x);
            vec2 cell=fract(st)-.5+.23*(hash22(floor(st))-.5);
            float pit=(.58+.42*hash12(floor(st)))*exp(-17.*dot(cell,cell));
            float vein=sin(6.283*st.y+.23*sin(st.x*.52));
            vec3 tangent=normalize(vec3(.001,-q.z,q.y));
            n=normalize(n+tangent*(.085*vein+.64*cell.y*pit)+vec3(.61*cell.x*pit,0,0)+grain*.12);
            float rim=smoothstep(.74,.96,abs(q.z));
            albedo=mix(vec3(.027,.019,.014),vec3(.129,.056,.012),rim)*(.85+.19*vein-.47*pit);
            albedo+=vec3(.32,.144,.024)*gauss((angle-1.31)/.064);
            rough=.21;spec=.45-.26*pit;
            ao=.36+.64*smoothstep(-.93,-.54,q.x);
        }
        if(kind==2.){
            float mantle=abs(q.z)+.18*q.x+.051*grain.x;
            albedo=mix(vec3(.015,.009,.008),vec3(.79,.064,.009),smoothstep(.37,.51,mantle));
            albedo+=vec3(.34,.135,.026)*smoothstep(.78,.99,abs(q.z));
            n=normalize(n+.12*grain);
            rough=.214;spec=.173;
        }
        if(kind==6.){
            vec2 lattice=vec2(q.x,q.y)*9.;
            lattice.x+=.5*mod(floor(lattice.y),2.);
            vec2 h=fract(lattice)-.5;
            n=normalize(n+vec3(h*.139,0));
            rough=.109;spec=.92;
            albedo=vec3(.011,.018,.023)*(1.3-2.*dot(h,h));
        }
        if(kind>=7.){
            vec2 st=p.xz;
            float z=p.z+.004*sin(8.*p.x+6.*p.z);
            vec3 fibers=valueNoiseD(vec2(p.x*2.,z*134.));
            float veins=valueNoise(vec2(p.x*1.7,z*35.));
            float mottling=valueNoise(st*18.)*.41+valueNoise(st*52.)*.21;
            float rib=gauss(z/.036);
            albedo=mix(vec3(.006,.027,.005),vec3(.077,.132,.009),veins*veins);
            albedo*=.18+.76*fibers.x+mottling;
            albedo+=vec3(.074,.16,.021)*(rib+.75*smoothstep(.472,.498,abs(z)));
            n=normalize(n+vec3(0.,0.,-.075*fibers.z+.26*rib*z/.033));
            ao=contact*(1.-.83*gauss((p.x+.18)/.84)*gauss(p.z/.32));
            spec=.022;rough=.34;
        }
        vec3 L=normalize(vec3(-.44,.79,-.49));
        float nd=max(0.,dot(n,L));
        vec3 R=reflect(ray,n);
        float fres=pow(1.-clamp(dot(n,-ray),0.,1.),4.);
        float strip=gauss((R.y-.58)/rough)*smoothstep(-.3,.6,-R.z)*(.2+.8*gauss((R.x+.33)/.62));
        float warm=exp(-dot2(R-normalize(vec3(-.78,.45,.42)))/sq(rough*1.4));
        vec3 env=tint*(.14*max(0.,R.y)+strip*1.85)+vec3(1.,.65,.31)*warm*1.6;
        col=ao*(albedo*(vec3(.123,.159,.209)+vec3(.96,1.39,1.75)*nd+.52*max(0.,-n.x))+
                env*spec*(.38+1.6*fres)+.24*tint*fres*max(n.y,0.));
        // Sky glints in the individual eye facets and lacquered cuticle.
        if(kind==6. || kind==2. || kind==1.){
            vec3 catchlight=normalize(vec3(-.38,.84,.37));
            col+=tint*spec*3.7*exp(-dot2(R-catchlight)/.024);
        }
        // Finite source core keeps inverse-square illumination bounded.
        float falloff=pulse/(.024+dot2(v));
        col+=falloff*vec3(.61,1.,.033)*((kind>=7.?2.65:.52)*albedo*max(0.,dot(n,normalize(v)))+
            .23*spec*exp(-dot2(R-normalize(v))/.19))*ao;
        if(kind==8.){
            float F=.021+.979*pow(clamp(1.+dot(ray,dropN),0.,1.),5.);
            vec3 reflected=reflect(ray,dropN);
            vec3 window=vec3(.54,.77,1.)*(.14+1.6*smoothstep(.06,.64,reflected.y)+
                122.*exp(-dot2(reflected-L)/.047));
            window+=pulse*vec3(.76,1.,.087)*42.*exp(-dot2(reflected-normalize(lightPos-dropCenter))/.107);
            col=mix(col*(.36+2.3*gauss((dropN.y+.34)/.39)),window,F);
        }
        if(kind==4.){
            float tissue=.71+.21*valueNoise(p*54.)+.08*grain.x;
            col+=vec3(.65,1.,.054)*(.032+5.1*pulse)*tissue*(1.-.86*sq(q.x))*
                (.61-.38*q.y)*smoothstep(.56,.695,p.x+.009*grain.y)*
                (1.-.67*gauss((p.x-.754+.018*q.y)/.011));
        }
    }
    vec3 miss=cross(lightPos-eye,ray);
    col+=vec3(.57,1.,.05)*pulse*(.134*exp(-27.*dot2(miss))+.012*exp(-4.4*dot2(miss)));
    return tonemapAgX(col*1.24);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    pulse=FLASH*exp(3.7*(cos(phase-2.51)-1.));
    lightPos=vec3(.756,-.018,.048);
    vec3 c=vec3(0);
    for(int j=0;j<4;j++){
        vec2 offset=(vec2(j%2,j/2)-.5)*.5;
        c+=.25*render((2.*(fragCoord+offset)-iResolution.xy)/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(c),1);
}
