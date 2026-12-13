// After rain — peacock covert in a moving strip of light
// @render time=0.0
#define DEBUG_MODE 0 // 5 coverage | 6 illumination
#define SAMPLES 3
const float CHROMA=.110;
float bell(float x){return exp(-x*x);}
// Suspended lacy barbs behind the eye. Different root, bend and free length.
vec3 fringe(vec2 p,float t,vec3 bg,float px){
    float sg=sign(p.y);
    float y=abs(p.y);
    for(int i=0;i<34;i++){
        vec3 r=hash32(vec2(i,sg*17.));
        float root=-1.99+.031*float(i);
        float u=(p.x-root)/(.84+1.56*r.x);
        if(u<0. || u>1.)continue;
        float h=(.56+.51*r.y+.49*r.x)*u*(2.-u);
        h+=u*u*(.15*sin(u*9.+r.x*4.+sg)+.09*sin(t+3.*u+r.y*4.));
        // Let long free ends turn back into the train.
        float cap=1.16-.50*sg*p.x+.064*sg*p.x*p.x;
        float gap=max(.0,h-cap+.26);
        h-=gap*gap/(gap+.26);
        float d=y-h;
        float w=(.002+.006*r.z)*(1.-u*u);
        float mask=clamp(.5+(w-abs(d))/px,0.,1.)*smoothstep(0.,px*.6,w);
        vec3 pigment=max(vec3(0.),oklchToLinearSrgb(vec3(.57,.095,2.4+t+r.z)));
        float sheen=bell((u-.54-.28*sin(t+r.z*3.))/.13);
        bg=mix(bg,pigment*(.06+.79*sheen)*(.5+.5*r.y),mask);
    }
    return bg;
}
// Flattened spherical caps, with a shadow and a focused strip on the receiving vane.
vec2 dew(vec2 p,vec2 center,float radius,inout vec3 add,inout float transmission){
    vec2 q=(p-center)/radius;
    float d=length(q);
    vec2 key=vec2(-.33,.944);
    float k=dot(q,key);
    float shade=length(q+.44*key);
    transmission*=1.-.86*(1.-smoothstep(.62,1.38,shade));
    add+=vec3(.33,.22,.09)*bell((shade-.77)/.19)*smoothstep(.86,1.41,-k);
    if(d>=1.)return p;
    float z=sqrt(max(.0,1.-d*d));
    vec3 n=vec3(q,z);
    vec3 ray=refract(vec3(0.,0.,-1.),n,.75);
    float fres=.023+.977*pow(1.-z,5.);
    transmission=(1.-fres)*(.56+.6*z+.76*bell((k+.65)/.24));
    add=vec3(.27,.55,.65)*fres*(.35+1.3*max(k,0.));
    add+=vec3(1.,.89,.68)*(7.*bell(length((q-.58*key)*vec2(4.,9.)))+.45*bell(length(q-.58*key)/.32));
    add+=vec3(.45,.84,1.)*.69*bell((d-.82)/.083)*bell((k+.74)/.32);
    return p+radius*(z+.48)*ray.xy/(-ray.z);
}
vec3 grove(vec2 p){
    float m=valueNoise(p*1.8+.3)+.35*valueNoise(p*4.);
    vec3 c=vec3(.002,.008,.011)+vec3(.018,.058,.048)*m*m*bell((p.x+1.)/.86);
    for(int i=0;i<39;i++){
        vec3 h=hash32(vec2(i,27));
        float r=length(p-(h.xy-.5)*vec2(4.,2.5))/(.021+.17*h.z);
        c+=mix(vec3(.012,.047,.055),vec3(.18,.105,.042),hash11(float(i)))*(1.-smoothstep(.74,1.26,r))*(.1+.9*bell((p.y-.66)/.38));
    }
    return c;
}
vec3 plume(vec2 uv,float t,vec3 bg){
    vec2 p=uv-vec2(.29,.002);
    p=mat2(.894427,-.447214,.447214,.894427)*p;
    float x=p.x;
    p.y+=.064*x*x+.027*(1.+.45*x)*sin(t-1.3*x);
    vec3 add=vec3(0.);
    float trans=1.;
    p=dew(p,vec2(.03,-.54),.079,add,trans);
    p=dew(p,vec2(.192,-.545),.031,add,trans);
    p=dew(p,vec2(.265,-.571),.013,add,trans);
    p=dew(p,vec2(-.564,.263),.041,add,trans);
    p=dew(p,vec2(-.654,.239),.016,add,trans);
    x=p.x;
    float y=abs(p.y);
    float side=sign(p.y);
    // Inverse strand coordinates. Barbs climb out of the quill then curl inward.
    float outer=smoothstep(.44,.91,y-.32*x);
    float a=y*(1.+.23*x*x)+.36*(length(vec2(x-.13,.46))-.48)-.20*x+.08*x*x-.114*smoothstep(.0,1.25,x);
    a+=.008*sin(a*22.+x*3.)+.004*sin(a*38.-x*6.+side)+.0015*sin(12.*x+8.*a);
    a+=outer*(.017*sin(13.*a+5.*x+side)+.014*sin(8.*x-5.*a+t));
    a+=.013*smoothstep(.55,1.1,x)*sin(15.*a+7.*x+side+t);
    float f=52.*a;
    float id=floor(f)+side*210.;
    vec3 rnd=hash32(vec2(id,4.));
    float v=fract(f)-.5;
    float r=length(vec2(x*.81,y*(1.-.26*x)))+.028*(rnd.x-.5);
    float end=r-.14*rnd.z-.24*max(0.,-x);
    float taper=1.-smoothstep(.72,.885,end);
    float width=mix(.49,.18+.14*rnd.x,outer)*taper;
    float cover=(1.-smoothstep(width*.72,width+.045,abs(v)))*smoothstep(0.,.12,taper);
    float core=length(vec2((x+.061-.148*bell(y/.074))*.86,y))+.015*(rnd.y-.5);
    float hue=2.65+.37*sin(r*14.);
    hue=mix(hue,1.21,smoothstep(-.69,-.64,-r));
    hue=mix(hue,3.71,smoothstep(-.51,-.46,-r));
    hue=mix(hue,4.73,smoothstep(-.324,-.29,-core));
    // Phase only rotates the polar hue. Hold L and C fixed per pigment.
    float l=.66-.42*smoothstep(-.32,-.28,-core);
    hue+=t+.33*(rnd.y-.5)+.32*p.y+.34*sin(8.*x+3.*p.y);
    vec3 dye=max(vec3(.0),oklchToLinearSrgb(vec3(l,min(CHROMA,l*.165),hue)));
    // Narrow overlapping barbules on either side of a raised ramus
    float flute=x*(62.+32.*rnd.x)-.66*abs(v)+rnd.z+1.3*sin(5.*x+rnd.z*4.);
    float rib=sin(TAU*flute)*smoothstep(260.,550.,iResolution.y);
    float grain=valueNoise(vec2(64.*x,id*7.));
    float roll=p.y+.3*x+.08*sin(x*6.+3.*p.y)-.26*sin(t);
    float tilt=roll+.17*(rnd.x-.5)+.054*(grain-.5);
    float glint=bell((tilt+.14*v-.14)/.094)+.45*bell((tilt+.31)/.062);
    float light=.085+.39*bell(roll/.44)+1.7*glint+.42*bell((r-.58)/.057);
    light*=.42+.68*rnd.y+.45*grain;
    light*=.49+.33*bell(v/.33)+.62*bell((v+.07)/.078)+.21*rib;
    light*=1.-.75*bell((r-.49)/.024);
    vec3 fiber=dye*light+vec3(.88,1.,1.)*.57*glint*bell((v+.13)/.061)*grain;
    if(y-.34*x>.4)bg=mix(bg,fringe(p,t,bg,2.44/iResolution.y),smoothstep(.4,.61,y-.34*x));
    vec3 col=mix(bg*(1.-.89*smoothstep(-.93,-.54,-end)),fiber,cover);
    float shaft=.027*max(0.,-x-.26);
    float q=p.y/max(.001,shaft);
    col*=1.-.82*bell((q+.72)*.82)*smoothstep(.0,.012,shaft);
    vec3 ivory=vec3(.63,.36,.13)*(.08+.48*bell((q-.2)/.58)+.77*bell((q-.45)/.16))*(.68+.49*valueNoise(vec2(q*17.,x*4.)));
    col=mix(col,ivory,(1.-smoothstep(shaft,shaft+.002,y))*smoothstep(0.,.004,shaft));
    if(DEBUG_MODE==5)return vec3(cover);
    if(DEBUG_MODE==6)return vec3(light);
    return col*trans+add;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=grove(p);
    for(int i=0;i<SAMPLES*SAMPLES;i++){
        vec2 uv=p+((vec2(i%SAMPLES,i/SAMPLES)+.5)/float(SAMPLES)-.5)*2./iResolution.y;
        c+=plume(uv*1.22,TAU*fract(iTime/3.),bg);
    }
    c/=float(SAMPLES*SAMPLES);
    c*=max(.18,1.42-.24*dot(p,p));
    fragColor=vec4(linearToSrgb(c/(1.+.68*c)),1.);
}
