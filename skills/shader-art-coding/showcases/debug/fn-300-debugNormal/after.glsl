// Argus | First light
// @render time=0.5
#define DEBUG_MODE 0
#define AA 6
#define FLEX 0.042
float band(float r,float b){return smoothstep(b-.019,b+.019,r);}
float sqrA(float a){return a*a;}
vec3 garden(vec2 p,float t){
    float mist=valueNoise(p*3.1+vec2(.04*sin(t),0.));
    vec3 sky=mix(vec3(.001,.006,.012),vec3(.034,.128,.108),mist*mist);
    for(int k=0;k<26;k++){
        vec2 a=hash22(vec2(k,134));
        float r=.025+.125*hash11(float(k)+34.);
        float d=length(p-4.*(a-.5)-.024*vec2(sin(t+a.x*9.),cos(t)))/r;
        sky+=mix(vec3(.22,.41,.32),vec3(.8,.46,.09),a.x)*
             (.16+.6*a.y)*(1.-smoothstep(.62,1.22,d))*(.74+d*.18);
    }
    return sky*(.4+.6*smoothstep(-.9,1.,p.y));
}
vec3 vane(vec2 p,float t){
    float x=p.x,y=abs(p.y),side=sign(p.y);
    // Each constant-u curve grows from the central shaft.
    float root=sqrt(x*x+.30);
    float loose=smoothstep(.61,1.18,length(vec2(.8*x,y)));
    float u=y+.38*root-.53*x;
    // Free strands separate into small locks beyond the interlocked vane.
    u+=loose*(.036*sin(8.*u+5.*x+side+.34*sin(t-3.*x))
             +.012*sin(19.*u-7.*x+side)+.044*x*x);
    float slope=.53-.38*x/root;
    float stream=u*61.+.57*sin(14.*u+side)+.19*sin(33.*u+5.*x+side)
                +.095*sin(49.*u-12.*x+t)+.047*sin(41.*x+u*23.);
    float id=floor(stream)+side*310.;
    float h=hash11(id), j=hash11(id+812.);
    float f=fract(stream)-.5;
    float end=1.06-.74*u+.12*sin(14.*u+side)+.28*(h-.45);
    float freeEnd=smoothstep(.67,1.,length(vec2(.8*x,y)));
    float width=mix(.51,.14+.21*j,freeEnd)*smoothstep(0.,.22,end-x);
    float cover=(1.-smoothstep(width-.055,width+.055,abs(f)))*smoothstep(0.,.04,end-x);
    vec2 across=normalize(vec2(-slope,side));
    vec2 along=vec2(across.y*side,-across.x*side);
    // Oblique paired rows of overlapping barbules and their contact grooves.
    float s=x*(88.+19.*j)+h*35.-abs(f)*1.28+.32*sin(x*27.+id);
    float ridge=sin(TAU*s);
    float flake=valueNoise(vec2(x*86.,id));
    float kink=valueNoise(vec2(x*11.,id))-.5;
    float curl=.46*sin(3.7*x-3.*u-t+side*.45)+.44*p.y+.39*(h-.5);
    float q=clamp(f/max(.05,width),-1.,1.);
    vec3 n=normalize(vec3(across*(q*.59+curl+.55*kink)+along*(.17*ridge+.22*x+.36*(j-.5)),1.-.34*q*q));
    vec3 rgb=debugNormal(n);
    // Normal channels select the short and long wavelength returns.
    float shift=.058*(rgb.g-rgb.r)+.05*kink+.032*(h-.5)+.012*(flake-.5);
    float r=length(vec2((x+.05)*.79,y*(1.+.18*x)))+shift;
    float eye=length(vec2((x+.11)*.78,y))+.17*exp(-y*y*56.)*smoothstep(.0,.28,-x)+shift;
    vec3 m=mix(vec3(.001,.002,.014),vec3(.008,.055,.38),band(eye,.29));
    m=mix(m,vec3(.002,.47,.68),band(r,.375));
    m=mix(m,vec3(.001,.055,.066),band(r,.489));
    m=mix(m,vec3(.58,.224,.038),band(r,.536));
    m=mix(m,vec3(.41,.43,.045),band(r,.65));
    m=mix(m,vec3(.014,.245,.088),band(r,.725));
    m=mix(m,vec3(.034,.11,.031),band(r,.79));
    vec3 lightDir=normalize(vec3(-.42,.52,1.));
    float lobe=pow(max(0.,dot(n,lightDir)),17.);
    float rim=pow(max(0.,dot(n,normalize(vec3(.55,-.32,1.)))),31.);
    float ao=(1.-.79*q*q)*(.67+.33*smoothstep(-1.,.1,ridge));
    vec3 col=m*mix(vec3(.49,.95,1.5),vec3(1.7,1.,.46),rgb.g)
       *(.17+5.4*lobe+1.65*rim)*(.29+1.38*h)*(.42+1.1*flake)*ao;
    col+=vec3(.46,.57,.52)*pow(lobe,8.)*flake*flake*ao;
    float shaft=.036*smoothstep(-.16,1.8,-x);
    float z=y/max(.0001,shaft);
    col*=.48+.52*smoothstep(shaft,shaft+.035,y);
    float quill=(1.-smoothstep(.83,1.07,z))*smoothstep(.0001,.002,shaft);
    vec3 bone=vec3(.49,.29,.072)*(.1+.84*exp(-sqrA((p.y/max(shaft,.001)-.4)*3.))+.25*valueNoise(p*vec2(9.,420.)));
    bone+=vec3(.73,.65,.41)*exp(-sqrA((p.y/max(shaft,.001)-.56)*11.))*(.51+.43*sin(6.*x-t));
#if DEBUG_MODE == 2
    return mix(rgb*cover,debugNormal(normalize(vec3(0.,side*z,1.))),quill);
#endif
    return mix(mix(garden(p,t),col,cover),bone,quill);
}
vec3 feather(vec2 uv,float t){
    vec2 p=mat2(.943,-.333,.333,.943)*uv-vec2(.19,-.065);
    float wave=t-2.4*p.x;
    p.y-=FLEX*(sin(wave)+.43*sin(2.*wave+2.*p.y));
    vec3 c=vane(p,t);
    for(int i=0;i<3;i++){
        vec2 center=i==0?vec2(-.69,.27):(i==1?vec2(-.89,.36):vec2(-.57,.41));
        float radius=i==0?.113:(i==1?.047:.024);
        vec2 a=(p-center)/radius;
        float d=length(a);
        vec2 light=vec2(-.36,.56);
        vec3 n=vec3(a,sqrt(max(0.,1.-d*d)));
#if DEBUG_MODE == 2
        if(d<1.) c=debugNormal(n);
#else
        c*=1.-.88*(1.-smoothstep(.72,1.46,length(a+.68*light)));
        if(d<1.){
            vec3 lens=vane(center-radius*a*(.42+.84*d*d),t);
            float fres=.025+.975*pow(1.-n.z,5.);
            float caustic=exp(-11.*dot(a+light,a+light));
            c=mix(lens*(.52+3.6*caustic),vec3(.24,.55,.71)*(.6+a.y*.5),fres);
            c+=vec3(1.,.93,.76)*(18.*exp(-95.*dot(a-light,a-light))+.55*caustic);
            c+=vec3(.35,.55,.79)*smoothstep(.35,.65,reflect(vec3(0.,0.,-1.),n).y)*.46;
        }
#endif
    }
    #if DEBUG_MODE == 2
    return c;
#else
    return c*(1.-.62*smoothstep(.65,2.,length(uv)));
#endif
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0.);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        // Widen the sampling footprint outside the focal region.
        float blur=smoothstep(.66,1.63,length(uv-vec2(.12,.06)));
        uv+=blur*.016*(hash22(vec2(i,j))-.5);
        vec3 c=feather(uv,TAU*fract(iTime/3.));
#if DEBUG_MODE == 0
        c=c/(1.+c);
#endif
        col+=c/float(AA*AA);
    }
#if DEBUG_MODE == 0
    col=linearToSrgb(col);
#endif
    fragColor=vec4(col,1.);
}
