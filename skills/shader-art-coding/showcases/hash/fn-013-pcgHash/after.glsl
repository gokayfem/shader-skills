// MONSOON • Indian blue, train detail
// @render time=1.2
const uint SEED = 153u;
const float WIND = .088;
const float DENSITY = 79.;
const float TAU_F = 6.2831853;
float pick(uint i){return uintToUnit(pcgHash(i+SEED));}
float bell(float x){return exp(-x*x);}

// A second train crosses the focus plane well behind the hero.
vec3 canopy(vec2 p,float t){
    vec3 c=vec3(.002,.006,.008);
    for(int i=0;i<48;i++){
        uint k=uint(i)*4u;
        vec2 a=vec2(4.0*pick(k)-2.,2.4*pick(k+1u)-1.2);
        float r=.03+.32*pick(k+2u);
        float d=length(p-a-.028*sin(t+a.y))-r;
        c+=mix(vec3(.004,.036,.032),vec3(.18,.124,.04),pow(pick(k+3u),4.))
           *(1.-smoothstep(-r*.7,.12,d))*(.45+.7*bell(d/.09));
    }
    for(int j=0;j<2;j++){
        vec2 q=p-vec2(j==0?-1.52:1.61,j==0?.63:-.76);
        q.x+=.08*sin(t+q.y);
        float a=length(q*vec2(.85,1.));
        float s=sqrt(.032+a-q.y)+.016*sin(q.x*8.+q.y*4.);
        float hairs=.6+.18*sin(67.*s)+.11*sin(106.*s+sin(39.*s));
        vec3 hue=mix(vec3(.001,.027,.057),vec3(.044,.086,.037),smoothstep(.42,.68,a));
        hue+=vec3(.158,.066,.009)*bell((a-.53)/.1);
        c=mix(c,hue*hairs,1.-smoothstep(.72,1.44,a));
    }
    return c*.42;
}

// Color boundaries follow the vane, with unequal deposition on adjacent barbs.
vec3 lacquer(vec2 p,float shift,float tilt,float light){
    float x=abs(p.x), y=p.y;
    float d=length(vec2(x*(1.19+.29*y),y-.03))+shift;
    float heart=length(vec2(x*1.08,y+.055+.131*bell(x/.107)))+shift;
    vec3 ink=vec3(.002,.002,.012)+vec3(.011,.007,.059)*light;
    vec3 blue=mix(vec3(.014,.027,.34),vec3(.003,.34,.82),tilt);
    vec3 teal=mix(vec3(.001,.25,.33),vec3(.006,.76,.56),tilt);
    vec3 col=mix(ink,blue,smoothstep(.23,.248,heart));
    col=mix(col,teal,smoothstep(.307,.443,d));
    col=mix(col,vec3(.006,.085,.064),smoothstep(.434,.471,d));
    col=mix(col,mix(vec3(.41,.095,.013),vec3(.99,.57,.115),tilt),smoothstep(.482,.522,d));
    col=mix(col,vec3(.18,.041,.012),smoothstep(.54,.665,d));
    col=mix(col,mix(vec3(.012,.106,.094),vec3(.19,.43,.078),tilt),smoothstep(.646,.694,d));
    col=mix(col,mix(vec3(.098,.042,.008),vec3(.46,.29,.065),tilt),smoothstep(.74,1.36,d));
    return col*(.19+1.19*light);
}

vec3 train(vec2 p,float t,vec3 bg){
    float y=p.y, x=abs(p.x);
    float r=length(vec2(x,y+.24));
    // Parabolic coordinates. Each root on the rachis defines a pair of barbs.
    float b=sqrt(max(0.,r-y-.24));
    float s=sqrt(max(0.,r+y+.24));
    float l=length(vec2(x*1.12,y+.05));
    float fringe=smoothstep(.54,1.07,l);
    float f=b*DENSITY;
    f+=.21*sin(18.*s+7.*b)+.45*sin(13.*b-4.*s);
    f+=fringe*(1.06*sin(6.*s+9.*b+.52*sin(t+s))+.6*sin(9.*s-13.*b));
    f=mix(b*DENSITY,f,smoothstep(0.,.14,b));
    float phase=4.6*p.x+2.3*y+1.3*sin(4.*y)+.86*sin(t-y);
    float tilt=.5+.48*sin(phase);
    float light=(.17+.83*bell(1.75*cos(phase*.72)))*(.56+.72*bell((p.x+.27)*3.));
    light+=.72*bell((p.x-.46+.46*y+.08*sin(t))/.16);
    vec3 c=mix(lacquer(p,0.,tilt,light)*.175,bg,smoothstep(.69,.92,l));
    float along=r+.23*s;
    for(int j=-3;j<=3;j++){
        float id=floor(f)+float(j);
        if(id<0.)continue;
        uint k=(uint(id)+(p.x<0.?0u:512u))*13u;
        float h=pick(k), z=pick(k+1u);
        float w=pick(k+2u)*6.28;
        float tip=1.17+.84*pick(k+3u);
        float fade=1.-smoothstep(tip-.26,tip,l);
        float v=f-id-.5+.26*(h-.5)+.07*sin(w+24.*along);
        v+=fringe*((z-.5)*2.35+.78*sin(w+along*6.+.43*sin(t*2.+w)));
        if(abs(v)>.72 || fade<=0.)continue;
        // Oblique hooked barbules on either side of a polished central rib.
        float tooth=along*(92.+14.*z)-abs(v)*1.53+w;
        float groove=.5+.5*cos(TAU_F*tooth)*smoothstep(190.,520.,iResolution.y);
        float edge=(.515-.265*fringe+.024*(groove-.5))*fade;
        float coverage=1.-smoothstep(edge-.065,edge+.065,abs(v));
        float roll=phase+2.2*(z-.5)+.41*sin(23.*along+w);
        float glint=bell(3.4*sin(roll));
        float shine=.48+.5*sin(roll);
        vec3 col=lacquer(p,.033*(h-.5)+.006*sin(w+along*43.),shine,light);
        float rib=bell((v+.036)/.084);
        float vane=(.69+.44*groove)*(.39+.65*bell(v*2.8));
        col*=mix(vane,1.23,rib)*(.51+.89*h);
        col+=sqrt(col)*glint*(.72*rib+.38*pow(groove,5.));
        c*=1.-.54*bell((v-.39)/.27)*fade*(1.-smoothstep(.58,.72,v));
        c=mix(c,col,coverage);
    }
    float w=max(.0002,.035*(-y-.20));
    float u=p.x/w;
    float stem=smoothstep(.29,.56,-y);
    c*=1.-.8*bell((u-.65)*.84)*stem;
    vec3 quill=vec3(.41,.206,.055)*(.16+.82*bell((u+.28)*1.57));
    quill+=vec3(.45,.34,.17)*bell((u+.51)*8.);
    quill*=.9+.1*sin(38.*u+sin(y*27.));
    return mix(c,quill*.65,stem*(1.-smoothstep(.93,1.,abs(u))));
}
// Spherical caps pinned to the vane. Refract to the barb plane,
// then add sky reflection, the softbox and the transmitted caustic.
vec3 rain(vec2 p,float t,vec3 bg){
    vec2 q=vec2(0.);
    float radius=0., shadow=1., caustic=0.;
    for(int j=0;j<10;j++){
        vec3 cap=vec3(-.32,-.186,.086);
        if(j==1)cap=vec3(-.418,-.226,.013);
        if(j==2)cap=vec3(-.385,-.292,.026);
        if(j==3)cap=vec3(.323,.28,.048);
        if(j==4)cap=vec3(.348,.356,.018);
        if(j==5)cap=vec3(.233,-.36,.024);
        if(j>=6)cap=vec3(-.35+.078*float(j-6)+.04*pick(uint(j+50)),.37+.14*pick(uint(j)),.006+.009*pick(uint(j+31)));
        vec2 a=(p-cap.xy)/cap.z;
        a.x+=.035*a.y*a.y;
        a.y*=1.06+.023*sin(2.*t+cap.y);
        if(dot(a,a)<1.){q=a;radius=cap.z;}
        shadow*=1.-.82*bell(length(a-vec2(.5,-.08))/.94);
        caustic+=.65*bell(length((a-vec2(1.14,-.09))*vec2(4.7,2.6)));
    }
    if(radius==0.)return train(p,t,bg)*(shadow+caustic);
    float z=sqrt(max(0.,1.-dot(q,q)));
    vec3 n=vec3(q,z);
    vec3 ray=refract(vec3(0.,0.,-1.),n,.75);
    vec3 refl=reflect(vec3(0.,0.,-1.),n);
    vec3 c=train(p+ray.xy*radius*(z+.15)/max(.1,-ray.z),t,bg);
    float fres=.021+.979*pow(1.-z,5.);
    vec3 sky=vec3(.46,.69,.85)*smoothstep(.06,.81,-refl.x);
    float box=bell((refl.x+.74+.05*sin(t))/.19)*bell((refl.y-.17)/.46)*smoothstep(.0,.6,refl.z);
    float rim=bell((length(q-vec2(.16,-.04))-.63)/.13)*smoothstep(.22,.87,q.x);
    return c*(1.-fres)*(.24+.69*z+2.8*rim)+sky*fres+vec3(1.,.97,.87)*box*5.
        +vec3(.4,.75,.85)*(.19*rim+.09*bell((z-.22)/.08));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=TAU_F*fract(iTime/3.);
    vec3 bg=canopy(uv,t);
    vec3 sum=vec3(0.);
    const int AA=5;
    for(int i=0;i<AA*AA;i++){
        vec2 o=(vec2(i%AA,i/AA)+.5)/float(AA)-.5;
        vec2 p=mat2(.69,.724,-.724,.69)*(uv+2.*o/iResolution.y-vec2(.19,.065))*.951;
        p.x+=WIND*(sin(t-p.y*1.64)+.21*sin(2.*t-3.*p.y));
        p.x*=1.+.045*cos(t-p.y);
        vec3 c=rain(p,t,bg)*1.72;
        sum+=c/(1.+c);
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA)*(max(.24,1.22-.23*dot(uv,uv)))),1.);
}
