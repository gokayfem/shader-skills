// Last breath | spent match, single exposure
// @render time=0.0
const float TILT = .29;
const vec2 TIP = vec2(-.19,-.435);
const int SLICES = 112;
const float WIND = .56;
#define DEBUG_MODE 0 // 2 surface normals | 5 optical depth

float grit(vec3 p) {
    return .47*valueNoise(p*12.)+.29*valueNoise(p*28.)+
           .16*valueNoise(p*64.)+.08*valueNoise(p*137.);
}
float headField(vec3 p) {
    p.y-=.038*sin(7.*p.x+.6);
    p.x*=.70;
    return length(p)-.223+.057*(grit(p)-.5)+.10*p.x;
}
float form(vec3 p) {
    float burn=smoothstep(-1.1,-.3,p.x);
    p.y+=.048*burn;
    vec2 q=abs(mat2(.91,.415,-.415,.91)*p.yz)-.105+.019*burn;
    float wood=max(p.x,length(max(q,0.))+min(max(q.x,q.y),0.)-.012);
    wood+=burn*.024*(valueNoise(p*vec3(9.,53.,53.))-.5);
    p.y-=.048*burn;
    float h=headField(p);
    float k=max(.04-abs(wood-h),0.);
    return min(h,wood)-k*k/.16;
}
// Heat leaks between broken flakes. Local coordinates stretch along wood fibres.
vec3 surface(vec3 p,float phase){
    vec2 e=vec2(.002,0.);
    vec3 n=normalize(vec3(form(p+e.xyy)-form(p-e.xyy),form(p+e.yxy)-form(p-e.yxy),form(p+e.yyx)-form(p-e.yyx)));
    float head=1.-smoothstep(.002,.034,headField(p));
    float g=grit(p);
    float dust=valueNoise(p*217.);
    float pore=valueNoise(p*89.);
    float grain=valueNoise(vec3(5.,97.,97.)*p)+.47*valueNoise(vec3(12.,240.,240.)*p);
    float burn=smoothstep(-1.15,-.69,p.x+.16*grain+.24*(g-.5));
    vec2 st=p.xy*mix(vec2(4.,19.),vec2(10.,11.),head);
    vec2 cells=voronoi(st+.61*vec2(g+grit(p+3.),grit(p-2.))+.09*pore,.96).xy;
    float split=1.-smoothstep(.02,.14,cells.y-cells.x+.1*(dust-.5));
    float ash=smoothstep(.42,.69,1.-g+.25*(pore-.5)+.2*(dust-.5));
    float charred=.012+.26*ash*ash+.025*dust;
    vec3 base=mix(vec3(.55,.3,.117)*(.24+.85*grain),vec3(charred)*(1.-.94*split),burn);
    vec3 bump=vec3(valueNoise(p*135.),valueNoise(p*146.+8.),dust)-.5;
    n=normalize(n+bump*mix(.15,.86,burn));
#if DEBUG_MODE == 2
    return n*.5+.5;
#endif
    vec3 light=normalize(vec3(.43,1.,-.48));
    float visibility=1.;
    for(int i=1;i<=6;i++){
        float d=.009*float(i*i);
        visibility=min(visibility,clamp(3.*form(p+light*d)/d,0.,1.));
    }
    float ao=clamp(.38+.62*form(p+n*.045)/.045,.19,1.);
    float spec=pow(max(dot(n,normalize(light+vec3(0,0,1))),0.),19.);
    vec3 col=base*ao*(vec3(.1,.115,.16)+vec3(1.,.62,.31)*max(dot(n,vec3(-.7,.43,.42)),0.));
    col+=vec3(1.7,2.4,3.)*visibility*(base*max(dot(light,n),0.)+.13*spec);
    float pulse=sin(phase+4.*p.x+g*2.);
    float activeZone=smoothstep(-.76,-.26,p.x+.11*grain);
    float crust=valueNoise(p*6.+vec3(31.,2.,3.));
    float heat=activeZone*(.29+.57*(crust-.45)+1.25*(g-.44)+.16*(pore-.5)+.07*pulse+.42*split);
    heat=clamp(heat,0.,1.);
    col+=vec3(12.,2.7,.22)*pow(vec3(heat),vec3(4.,7.,10.))*(.5+dust);
    return col;
}
// A thin folded plume. Move the noise coordinates on a closed path,
// with a phase lag increasing with height so disturbances travel upward.
// Crossfade between translated copies at opposite ends of the loop.
float rising(vec3 p,float t,float travel){
    p.y-=travel*t;
    return mix(valueNoise(p),valueNoise(p+vec3(0,travel,0)),smoothstep(0.,1.,t));
}
float smoke(vec2 q,float a,float t){
    float h=q.y-.205;
    if(h<=0.)return 0.;
    float r=.042+.28*h;
    float phi=7.9*h-a;
    float x=q.x-WIND*h*smoothstep(0.,.75,h)-.17*h*sin(phi);
    if(abs(x)>3.5*r)return 0.;
    float tau=0., lastSheet=0.;
    vec2 orbit=vec2(cos(phi),sin(phi));
    for(int i=0;i<SLICES;i++){
        float z=((float(i)+.5)/float(SLICES)-.5)*4.8;
        vec3 p=vec3(x,h,r*z)*3.6+vec3(.33*orbit.x,.36*orbit.y,.26*orbit.x);
        float f=rising(p,t,2.75);
        float b=rising(p*1.83+1.95*f+7.,t,5.0325);
        float c=rising(p*3.44+.96*b,t,9.46);
        float u=x/r+(f-.5)*2.9+(b-.5)*1.26+(c-.5)*.28;
        float v=z+.8*(b-.5);
        float sheet=u+.58*sin(3.*v+phi+2.*f);
        // Approximate the integral across each step with a tanh CDF.
        if(i==0)lastSheet=sheet;
        float delta=sheet-lastSheet;
        float area=abs(delta)>.0005 ? .096*(tanh(10.*sheet)-tanh(10.*lastSheet))/delta : exp(-84.*sheet*sheet);
        lastSheet=sheet;
        float density=exp(-1.45*v*v)*(area+.12*exp(-4.*u*u));
        tau+=density*(.45+b);
    }
    return tau*4.8/float(SLICES)*smoothstep(0.,.08,h)*exp(-1.1*h);
}
vec3 studio(vec2 uv){
    float wall=valueNoise(vec3(uv*vec2(2.,1.4),8.));
    vec3 col=vec3(.017,.061,.094)*(.12+wall)*exp(-dot(uv-vec2(.8,.6),uv-vec2(.8,.6)));
    float pane=exp(-6.*abs(uv.x+1.15+.14*uv.y));
    col+=vec3(.016,.042,.054)*pane*(.5+wall);
    for(int i=0;i<19;i++){
        vec3 s=hash33(vec3(float(i),31,64));
        vec2 pos=vec2(1.29,.05)+vec2(.9,2.6)*(s.xy-.5);
        if(i<6)pos.x-=2.85;
        float d=length(uv-pos);
        float radius=.045+.195*s.z;
        col+=vec3(.76,.29,.08)*(.025+.54*pow(1.-s.z,3.))*(1.-smoothstep(radius*.76,radius*1.28,d));
    }
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float a=6.2831853*fract(iTime/3.);
    vec2 q=uv-TIP;
    vec3 bg=studio(uv),col=bg;
    vec2 b=mat2(cos(TILT),-sin(TILT),sin(TILT),cos(TILT))*q;
    if(abs(b.y)<.32&&b.x<.37){
        col=vec3(0.);
        for(int j=0;j<4;j++){
            vec2 offset=vec2(j%2,j/2)-.5;
            vec3 p=vec3(b+offset/iResolution.y,.31);
            vec3 sampleCol=bg;
            for(int i=0;i<80;i++){
                float d=form(p);
                if(d<.0006){sampleCol=surface(p,a);break;}
                p.z-=d*.57;
                if(p.z<-.28)break;
            }
            col+=sampleCol*.25;
        }
    }
    float tau=smoke(q,a,fract(iTime/3.));
    float glow=exp(-5.6*length(q))*(1.+.18*sin(a+1.));
    col+=glow*vec3(.24,.022,.001);
    col=mix(col,vec3(.64,1.07,1.59)+glow*vec3(6.,1.,0.),1.-exp(-tau*1.32));
#if DEBUG_MODE == 5
    col=vec3(tau);
#endif
    col*=1.24/(1.+.32*dot(uv,uv));
    fragColor=vec4(linearToSrgb(col/(1.+col))+ditherTPDF(fragCoord,0),1.);
}
