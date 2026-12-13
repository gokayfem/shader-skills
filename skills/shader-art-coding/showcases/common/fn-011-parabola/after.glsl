// Peacock train | a passing draught
// @render time=1.2
const float SHAPE = .79;
const float BEND = .056;
const int SAMPLES = 16;

float lobe(float x){return exp(-x*x);}
float grain(float i,float side){return hash12(vec2(i,side));}
float drift(float x,float seed){return valueNoise(vec2(x,seed))-.5;}

// Elliptical colour domains with an indentation toward the shaft.
vec3 eye(vec2 p,float fleck,float tilt){
    float a=length(p);
    float r=a+.055*fleck+.024*sin(11.*p.y+4.*p.x);
    float pupil=length(p-vec2(.085,0.))+.21*lobe(p.y*7.)*smoothstep(-.05,.31,-p.x);
    vec3 ink=vec3(.006,.003,.022)+vec3(.012,.013,.055)*lobe(4.*p.y+tilt);
    vec3 blue=mix(vec3(.027,.023,.35),vec3(.002,.34,.84),smoothstep(.35,.77,r+.12*tilt));
    vec3 c=mix(ink,blue,smoothstep(.42,.50,pupil+.04*fleck));
    c=mix(c,vec3(.004,.63,.49),smoothstep(.705,.85,r));
    c=mix(c,vec3(.022,.095,.041),smoothstep(.92,.995,r));
    vec3 bronze=mix(vec3(.84,.42,.066),vec3(.41,.103,.027),smoothstep(1.,1.31,r-.08*tilt));
    c=mix(c,bronze,smoothstep(.99,1.04,r));
    c=mix(c,vec3(.028,.057,.012),smoothstep(1.245,1.34,r));
    c=mix(c,vec3(.053,.43,.25),smoothstep(1.34,1.41,r));
    c=mix(c,vec3(.18,.27,.046),smoothstep(1.45,1.61,r));
    return mix(c,vec3(.029,.128,.076),smoothstep(1.73,2.6,r));
}

vec3 underwing(vec2 p){
    // Defocused overlapping vanes. Integrate the finest ribs into a soft sheen.
    vec2 q=mat2(.8,-.6,.6,.8)*p;
    float a=q.x-.66*q.y-.28*sin(2.4*q.y+q.x);
    float f=drift(a*19.,q.y*1.3)+.74*drift(a*7.,q.y);
    vec3 c=mix(vec3(.004,.009,.012),vec3(.025,.098,.104),lobe(2.9*q.x+1.1*q.y-2.8));
    c*=.8+.65*f;
    vec2 l=p-vec2(-1.28,.9);
    float r=length(l*vec2(.88,1.1));
    vec3 distant=mix(vec3(.003,.008,.048),vec3(.005,.082,.094),smoothstep(.21,.52,r));
    distant=mix(distant,vec3(.13,.058,.018),smoothstep(.53,.74,r));
    distant=mix(distant,vec3(.005,.025,.016),smoothstep(.72,.94,r));
    distant*=.62+.49*drift((l.x+.48*l.y+.4*l.y*l.y)*12.,l.y);
    c=mix(c,distant,1.-smoothstep(.85,1.28,r));
    for(int i=0;i<26;i++){
        vec2 u=hash22(vec2(float(i),42.));
        vec2 center=vec2(3.6*u.x-1.8,1.6*u.x-.8+(u.y-.5)*1.34);
        float radius=.025+.088*grain(float(i),11.);
        float d=length(p-center)/radius;
        c+=vec3(.054,.043,.018)*u.y*smoothstep(.1,.43,length(center-vec2(-1.5,-.61)))*(1.-smoothstep(.48,1.4,d));
    }
    return c;
}
vec3 feather(vec2 p,float t,vec3 bg){
    vec2 q=mat2(.93969,-.34202,.34202,.93969)*(p+vec2(0.,.061));
    float x=clamp(.5+q.x/2.97,0.,1.);
    float arch=parabola(x,1.);
    float gust=sin(t-3.8*x);
    float y=q.y-arch*(.008+BEND*gust+.09*(x-.53));
    float h;
    float join=smoothstep(.47,.64,x);
    float side=mix(sign(y),y/sqrt(y*y+.006),join);
    float bank=sign(y)*(1.-join);
    float w=.523*parabola(x,SHAPE)*(.58+.85*x);
    float tilt=.41*cos(t-3.8*x)+.25*sin(8.*x);
    y/=1.+.045*side-.09*tilt*tilt;
    h=abs(y);
    vec2 pos=vec2((x-.707)*7.05,y*3.02);
    float loose=smoothstep(1.35,2.1,length(pos));
    float reach=h/max(w,.03);
    // Trace a barb back to the rachis. Distort bundles before selecting a fibre.
    float z=sqrt(y*y+.0009)-.03;
    float wave=sin(t-4.2*x-2.4*h);
    float root=q.x-z*(.85+.59*z)+z*(.135*sin(5.*q.x+side)+.034*wave*loose);
    root+=.006*sin(q.x*16.+side*4.+h*6.)*smoothstep(.0,.33,h);
    float group=drift(root*9.,bank*5.);
    float b=78.*(root+z*(.071*group+.017*drift(28.*root,bank)))+bank*.25;
    float id=floor(b), f=fract(b);
    float rnd=grain(id,3.)-.5;
    float tuft=drift(id*.21,bank+8.);
    float strand=drift(id*.076,bank+2.);
    float curl=sin(14.*h+5.*strand+q.x*3.);
    float edge=w*(.99+(.092+.31*loose)*(rnd+1.07*tuft)+.23*strand);
    float open=loose*smoothstep(.08,.61,reach);
    float taper=smoothstep(.76,1.01,h/max(edge,.001));
    float gap=.012+open*(.4+.34*rnd+.79*strand)+.08*reach;
    gap=mix(clamp(gap,.0,.74),.91,taper);
    float v=(f-.5)*2./max(.01,1.-gap);
    float mask=(1.-smoothstep(.76,1.17,abs(v)))*(1.-smoothstep(-.004,.004,h-edge))*smoothstep(.023,.07,x)*(1.-smoothstep(.992,1.,x));
    // A warm grazing reflection follows the unzipped tips.
    float rim=lobe((reach-.91-.17*strand)*4.)*(.49+.38*wave);
    float ribs=drift(195.*h+v*.46,id+5.);
    float structure=rnd+.7*tuft+.24*ribs;
    float slope=tilt+.49*side+.35*strand+.11*curl+.17*structure;
    float light=2.68*y+.72*sin(q.x*3.+.24)+slope*.72;
    float sheen=lobe(light*1.44);
    vec3 c=eye(pos,structure,slope);
    c*=.22+2.25*sheen+1.72*lobe((light+1.35)*3.);
    c*=.57+.54*lobe((v-.1)*2.3)+.45*structure+.48*ribs;
    c+=vec3(.84,.97,.77)*lobe((v+.51)*5.)*(.023+.55*lobe(4.*(light+.22)))*(.8+rnd);
    // Hooklets catch the key in small, correlated flashes on the rolled surface.
    float flash=lobe(5.*(light-.36*ribs+.36*structure));
    c+=vec3(.58,.84,.74)*flash*lobe(5.*(v+.23-ribs))*(.57+ribs);
    c*=.84+.58*ribs;
    c+=vec3(.46,.28,.07)*rim*(.72+rnd+.38*ribs)*(.52+lobe(v*3.));
    c=max(c,vec3(.0001));
    c*=1.-.52*lobe(y/.043)*(1.-smoothstep(.5,.67,x));

    float shade=w-abs(y+.036+.08*arch);
    bg*=1.-.76*smoothstep(-.11,.21,shade)*smoothstep(.01,.16,x)*(1.-smoothstep(.9,1.,x));
    bg*=1.-.87*lobe((y+.019)/(.03+.026*x))*smoothstep(-1.61,-1.57,q.x)*(1.-smoothstep(.14,.55,x));
    c=mix(bg,c,mask);
    float shaft=.018*(1.-smoothstep(0.,.64,x))+.0005;
    float s=y/shaft;
    vec3 horn=vec3(.68,.385,.123)*(.15+.71*lobe((s-.26)*1.25)+.25*drift(34.*s,x*8.));
    horn+=vec3(1.,.81,.51)*lobe((s-.5)*7.)*(.42+.61*lobe(6.*x-2.));
    horn*=.5+.5*smoothstep(-1.6,-1.585,q.x);
    horn+=vec3(.44,.28,.13)*lobe((q.x+1.595-.007*s*s)*390.);
    float cover=(1.-smoothstep(-.001,.001,h-shaft))*smoothstep(-1.603,-1.6,q.x-.007*s*s)*(1.-smoothstep(.53,.638,x));
    return mix(c,horn,cover);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    vec3 bg=underwing((2.*fragCoord-iResolution.xy)/iResolution.y);
    for(int i=0;i<SAMPLES;i++){
        vec2 o=fract(vec2(.0625,.3125)*(float(i)+.5))-.5;
        vec2 p=(2.*(fragCoord+o)-iResolution.xy)/iResolution.y;
        c+=tonemapAgXPunchy(feather(p,6.2831853*fract(iTime/3.),bg)*1.42/(1.+.21*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(c/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
