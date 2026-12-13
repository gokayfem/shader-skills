// Refuge | juvenile saddleback in a bubble-tip colony
// @render time=1.1
const float speedLimit=1.2;
const float wakeTime=.31;
const float magnification=1.204;
float phase,px;
vec2 fishPos,swim;
float sqr1(float x){return x*x;}
float bell(float x){return exp(-x*x);}
float cover(float d,float a){return 1.-smoothstep(-a,a,d);}
vec2 turn(vec2 p,float a){return mat2(cos(a),-sin(a),sin(a),cos(a))*p;}

// Each filament gets one virtual contact texel at its resting tip.
vec4 touch(vec2 tip){
    vec2 q=(tip-fishPos)/vec2(1.05,.51);
    float w=1.-smoothstep(.76,1.46,length(q));
    return vec4(w*vec2(.09*q.x,-.095),w,foliagePackVelocity(w*swim,speedLimit));
}
// Glancing sun, small surface waves focused on the reef
float sun(vec2 p){
    vec2 uv=p*vec2(2.7,4.3);
    float u=valueNoise(uv+.36*vec2(sin(phase),cos(phase)));
    return .57+.56*u+.8*bell((u-.63)*12.);
}
vec3 colony(vec3 c,vec2 p,float layer,float stepX,float level,float spread,float blur){
    float col=floor(p.x/stepX);
    for(int j=-4;j<=4;j++){
        vec2 id=vec2(col+float(j),layer);
        vec2 h=hash22(id+32.71);
        float f=hash12(id+7.3);
        float r=stepX*(.22+.25*f);
        vec2 tip=vec2((id.x+.15+.7*h.x)*stepX,level+spread*(h.y-.5));
        tip.y+=.055*sin(phase+4.*f)+.39*smoothstep(.68,1.85,abs(tip.x));
        tip.x+=.118*sin(phase+tip.x*2.+h.y);
        vec4 contact=touch(tip);
        vec2 drag=foliageUnpackVelocity(contact.a,speedLimit);
        if(layer>=0.)tip+=contact.xy+wakeTime*drag;
        float y=p.y-tip.y;
        if(y>r+blur)continue;
        float rate=3.1+f*3.5;
        float arg=h.y*7.+phase;
        // Ease the centerline into a vertical tangent under the rounded cap.
        float u=min(0.,y);
        float ease=exp(14.*u);
        float stem=u+(1.-ease)/14.;
        float bend=.12*(sin(rate*stem+arg)-sin(arg))-.22*tip.x*stem;
        float x=p.x-tip.x-bend;
        float root=1.-smoothstep(.18,.93,-y);
        if(layer>=0.)x+=(1.-root)*(contact.x+wakeTime*drag.x);
        float width=r*(.52+.48*bell((y+.015)/(.11+.12*h.x))+.09*sin(y*11.+f));
        vec2 v=vec2(x,max(0.,y))/width;
        float d=(length(v)-1.)*width;
        if(d>blur)continue;
        v/=max(1.,length(v));
        float z=sqrt(max(0.,1.-dot(v,v)));
        float slope=(.12*rate*cos(stem*rate+arg)-.22*tip.x)*(1.-ease);
        float ny=v.y-slope*v.x*smoothstep(.0,.09,-y)+.34*bell((y+.167)*12.);
        float light=clamp(.21-.47*v.x+.77*ny+.24*z,0.,1.);
        float cap=smoothstep(-1.35,.55,y/r);
        vec2 st=vec2(x,y)+h;
        float spots=valueNoise(st*83.);
        float focus=1.-smoothstep(.005,.04,blur);
        float grain=(spots-.5)*focus;
        vec3 pigment=mix(vec3(.015,.14,.109),vec3(.35,.67,.33),smoothstep(-.42,.02,y));
        pigment=mix(pigment,vec3(1.14,.115,.19),cap);
        vec3 tissue=pigment*(.16+light*light*1.46+.14*grain);
        tissue+=mix(vec3(.15,.68,.41),vec3(1.55,.37,.18),cap)*pow(1.-z,2.)*(.19+light);
        tissue+=vec3(.65,.95,.76)*smoothstep(.64,.98,spots)*focus*(.041+.23*cap);
        tissue+=vec3(.7,.91,1.)*bell((v.x+.47+.13*grain)*8.)*(.055+.83*bell((ny-.56)*6.));
        float shade=exp(2.85*min(y,0.))*(.24+.89*h.y)*mix(.8,sun(p),focus);
        shade*=1.-.86*exp(-dot((tip-fishPos-vec2(.21,-.32))/vec2(1.,.5),(tip-fishPos-vec2(.21,-.32))/vec2(1.,.5)));
        float canopy=1.-.57*smoothstep(.01,.35,-y);
        if(layer>=0.)canopy*=1.-.24*contact.z;
        tissue=tissue*shade*canopy+vec3(.001,.008,.008);
        tissue=mix(tissue,pigment*.31*shade+.018,.72*(1.-focus));
        if(layer<0.)tissue=mix(tissue*.38,vec3(.002,.028,.035),.48);
        c=mix(c,tissue,cover(d,blur));
    }
    return c;
}
// Ribbed membranes radiate from the joint and thin at the scalloped margin.
vec3 fan(vec3 c,vec2 p,float size,float angle,float arc,float seed){
    vec2 q=turn(p,angle)/size;
    float a=atan(q.y,q.x+.00001)/arc;
    float rib=cos(32.*a+seed+1.68*sin(4.*a+seed)+1.6*q.x);
    float l=length(q);
    if(l>1.1)return c;
    float edge=1.-.29*a*a-.009*rib+.034*sin(6.*a+seed);
    float d=max(l-edge,(abs(a)-1.21+.59*sqr1(l)-.09*sin(8.*l))*l*arc);
    float u=l/max(.01,edge);
    float ray=.5+.5*rib;
    vec3 m=mix(vec3(1.,.191,.006),vec3(.007,.009,.017),smoothstep(.64,.72,u+.012*ray+.018*sin(a*6.)));
    m+=vec3(.26,.43,.51)*smoothstep(.954,1.,u);
    m*=.44+.29*ray+.36*valueNoise(p*107.);
    m+=vec3(.14,.19,.25)*pow(ray,7.)*min(1.,u)*.39;
    return mix(c,m,cover(d,px/size)*smoothstep(.02,.31,l)*(.79+.2*ray));
}
vec3 fish(vec3 c,vec2 p){
    p=turn(p,-.105+.086*sin(phase+.4));
    p.y-=.051*sin(phase*4.-4.*p.x)*smoothstep(.18,.96,p.x);
    p.x+=.076*sin(phase*4.-3.)*smoothstep(.5,1.,p.x);
    float x=p.x,y=p.y;
    c=fan(c,p-vec2(.53,0.),.47,.035,.57,1.);
    c=fan(c,p-vec2(.054,-.133),.396,-.46,.54,3.);
    c=fan(c,p-vec2(-.36,-.24),.33,-.49,.34,5.);
    // Spiny dorsal, with a notch before the soft rays
    float spine=.5+.5*cos(141.*(x-.46*y)+2.*sin(x*6.));
    float crest=.439-.47*sqr1(x+.13)-.069*bell((x-.11)*15.)+.038*bell((x-.26)*9.);
    crest-=.15*smoothstep(.32,.52,x)+.21*smoothstep(.29,.52,-x)+.007*spine;
    float dd=max(max(x-.48,-x-.49),max(y-crest,.106-y));
    vec3 dorsal=mix(vec3(.025,.015,.012),vec3(.96,.148,.004),smoothstep(.047,.074,crest-y));
    dorsal+=vec3(.26,.46,.51)*bell((crest-y)*89.);
    c=mix(c,dorsal*(.43+.28*spine+.23*valueNoise(p*108.)),cover(dd,px));
    // Cambered body and tapered caudal peduncle
    float anterior=clamp((-x-.248)/.607,0.,1.);
    float w=.364*(1.-.746*smoothstep(-.24,.624,x))*sqrt(max(.0,1.-pow(anterior,1.68)));
    float center=.016-.094*anterior*anterior-.016*smoothstep(.13,.66,x);
    w-=.034*bell((x+.814)*22.);
    w+=.012*bell((x+.846)*97.);
    w=max(0.,w);
    float d=max(abs(y-center)-w,max(x-.718,-x-.855));
    float ny=clamp((y-center)/max(.001,w),-1.,1.);
    float z=sqrt(max(0.,1.-ny*ny))*sqrt(max(.0,1.-anterior*anterior));
    float fleck=valueNoise(p*154.);
    float jitter=.014*(valueNoise(p*43.)-.5)+.009*(fleck-.5);
    float gill=x+.479-.26*y+.89*y*y;
    float stripe=min(abs(gill-.076)-.075,abs(x-.141+.25*y-.73*y*y)-.13+.175*smoothstep(.0,.34,-y));
    stripe+=jitter;
    vec3 dye=mix(vec3(1.57,.244,.004),vec3(.016,.009,.008),smoothstep(-.068,.003,gill+jitter));
    dye=mix(dye,vec3(.66,.91,1.12),smoothstep(-.007,.006,-stripe));
    dye=mix(dye,vec3(.85,.136,.005),smoothstep(.51,.63,x+jitter));
    dye*=.12+.44*z+.87*max(0.,ny);
    dye*=1.-.46*bell((gill+.042)*103.)*smoothstep(.31,.1+ .32,.55-abs(y));
    dye+=vec3(.31,.061,.004)*bell((gill+.062)*109.);
    // Stagger scale courses along the flank and compress them at grazing angles.
    vec2 st=vec2(x-.17*y*y+.015*sin(11.*y),asin(.96*ny)*.31)*vec2(44.,57.);
    st.x+=.5*mod(floor(st.y),2.);
    vec2 tile=fract(st)-.5;
    float glint=hash12(floor(st));
    float ridge=bell((tile.x+.91*tile.y*tile.y+.11*glint-.26)*7.);
    float scales=.78*smoothstep(-.64,-.42,x)*smoothstep(.16,.59,z);
    dye*=.83+.24*fleck+.22*scales*(glint-ridge);
    dye+=vec3(.14,.245,.317)*scales*(.06+.69*ridge*glint)*bell((ny-.56)*4.);
    dye+=vec3(.26,.62,.85)*pow(1.-z,3.)*smoothstep(-.25,.92,ny);
    dye+=vec3(.08,.19,.17)*pow(1.-z,4.)*max(-ny,0.);
    dye*=.64+.72*sun(p+fishPos);
    float mouth=y+.084+.093*(x+.85)-1.96*sqr1(x+.807);
    float lips=1.-smoothstep(-.762,-.725,x);
    dye+=vec3(.45,.18,.04)*bell((mouth+.017)*126.)*lips;
    dye*=1.-.94*cover(abs(mouth)-.0045,px)*lips;
    dye*=1.-.88*bell(length((p-vec2(-.77,-.021))*vec2(125.,185.)));
    vec2 e=(p-vec2(-.641,.046))/.083;
    float l=length(e);
    dye*=1.-.67*bell((l-1.04)*4.);
    dye+=vec3(.69,.36,.07)*bell((l-1.2)*11.)*max(0.,-e.y);
    float caudalBlend=1.-smoothstep(.591,.717,x);
    c=mix(c,dye,cover(d,px)*caudalBlend);
    float iris=atan(e.y,e.x+.00001);
    vec3 eye=vec3(.002,.003,.005)+vec3(1.28,.44,.031)*bell((l-.766)*8.)*(.47-.37*e.y+.11*sin(63.*iris+3.*sin(7.*iris))+.32*fleck);
    eye+=vec3(.19,.36,.49)*bell((l-.84)*9.)*max(0.,e.y);
    eye+=vec3(.083,.16,.21)*bell((e.y-.39+.18*e.x)*4.)*bell(e.x*1.8);
    eye+=vec3(3.,4.,5.)*bell(length(e+vec2(.32,-.41))*11.)+vec3(1.2)*bell(length(e+vec2(.12,-.48))*18.);
    c=mix(c,eye,cover(l-1.,px/.083));
    float tilt=-.20+.27*sin(phase*3.);
    vec2 arm=p-vec2(-.362,-.068);
    c*=1.-.73*bell(length((turn(arm,tilt)-vec2(.205,-.05))/vec2(.198,.13)));
    return fan(c,arm,.379+.043*cos(phase*3.),tilt,.546,2.);
}
vec3 reef(vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    phase=6.2831853*fract(iTime/3.);
    px=1.35/iResolution.y;
    fishPos=vec2(-.09+.245*cos(phase),.056+.132*sin(phase*2.));
    swim=2.094395*vec2(-.245*sin(phase),.264*cos(phase*2.));
    float beam=p.x+.62*p.y+.06*sin(phase);
    vec3 c=vec3(.001,.054,.074)*exp(1.61*p.y-.54*p.x)*(.31+.62*valueNoise(p*2.)+.31*valueNoise(vec2(beam*6.,1.)));
    c=colony(c,p,-2.,.41,.23,1.26,.154);
    c=colony(c,p,-1.,.278,-.12,1.09,.061);
    for(int i=0;i<3;i++){
        vec2 uv=p*(5.+4.*float(i))+.37*vec2(cos(phase),sin(phase))+float(i)*3.;
        vec2 h=hash22(floor(uv));
        c+=vec3(.41,.81,.96)*bell(length(fract(uv)-.17-.66*h)*mix(12.,39.,h.y))*pow(h.x,11.)*.42;
    }
    c=colony(c,p,0.,.218,-.11,.98,.009);
    c=fish(c,(p-fishPos)/magnification);
    c=colony(c,p,1.,.252,-.314,.76,px);
    c=colony(c,p,2.,.42,-.92,.56,.075);
    c*=1.46*exp(-.34*dot(p,p));
    return tonemapAgX(c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(float(i%2),float(i/2))*.5-.25;
        c+=.25*reef(fragCoord+offset);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
