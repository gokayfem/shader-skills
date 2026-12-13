// Train | peacock ocellus in moving window light
// @render time=0.16
#define L3_GAIN 1.0
#define DEBUG_MODE 0
// Project max(0,cos(theta))^3 onto bands 0..3 by zonal convolution.
float vaneLight(vec3 n,vec3 l){
    vec4 a,b,c,d,u,v;
    float e,f;
    vec3 s,t;
    shBasisL2(n,a,b,e);
    shBasisL2(l,c,d,f);
    shBasisL3(n,u,s);
    shBasisL3(l,v,t);
    float high=0.35903916*(dot(u,v)+dot(s,t));
    float low=1.57079633*a.x*c.x+1.25663706*dot(a.yzw,c.yzw)
             +0.78539816*(dot(b,d)+e*f);
    return max(0.0,low+L3_GAIN*high);
}
float ramp(float x,float w){return smoothstep(-w,w,x);}
vec3 garden(vec2 p){
    vec3 c=vec3(.003,.009,.013);
    for(int i=0;i<26;i++){
        vec2 h=hash22(vec2(float(i),33.));
        float r=length(p-(h-.5)*vec2(4.,2.4));
        float size=.07+.34*hash12(h*55.);
        vec3 sun=mix(vec3(.012,.064,.045),vec3(.33,.18,.045),pow(h.x,5.));
        c+=sun*(1.-ramp(r-size,.05+.34*size))*(.15+.52*h.y);
    }
    return c;
}
vec3 plume(vec2 uv,float a,vec3 bg){
    vec2 q=(uv-vec2(.18,-.069))*1.17;
    vec2 p=vec2(dot(q,vec2(.49,-.87172)),dot(q,vec2(.87172,.49)));
    p.x+=.078*p.y*p.y+.012*sin(a+p.y)+.004*sin(2.*a-4.*p.y);
    p.y+=.16*smoothstep(.33,1.08,p.y);
    float x=abs(p.x),y=p.y;
    float side=sign(p.x);
    float cap=smoothstep(-.28,.48,y);
    float span=mix(x,sqrt(x*x+.053)-.23,cap);
    float root=y-.69*span-.33*x*x+.026*sin(5.*y+6.*p.x)+.013*sin(13.*x-2.*y);
    // The loose lower fan separates into locks in the breeze.
    float loose=smoothstep(.52,1.04,length(p));
    root+=loose*(.034*sin(7.*p.x+3.*y+sin(a)*.28)+.009*sin(19.*p.x-5.*y)+.002*cos(35.*p.x+6.*y));
    float index=root*38.+.21*sin(17.*root+2.*x)+.13*sin(9.*root-6.*p.x);
    float id=floor(index);
    vec2 seed=vec2(id,side);
    vec2 rand=mix(hash22(vec2(id,1.)),hash22(seed),smoothstep(.0,.055,x));
    float along=x+.29*x*x+.012*sin(8.*x+id);
    float wave=valueNoise(vec2(id,along*9.));
    float outer=smoothstep(.65,.99,length(p));
    float j=fract(index)-.5+(.2+.22*loose)*(rand.x-.5)+.25*(wave-.5);
    j+=.29*loose*(valueNoise(vec2(id,along*4.))-.5);
    float line=abs(j);
    float barb=1.-smoothstep(.31,.56,line+outer*.27);
    float stem=1.-smoothstep(.025,.145,line);
    // Oblique rows of barbules interlock between adjacent ridges.
    float phase=along*(68.+12.*rand.y)-1.82*line+rand.x+.6*wave;
    float tooth=.5+.5*cos(6.283185*phase);
    float fleck=valueNoise(vec2(phase*.84,id));
    float r=length(vec2(p.x*(1.-.22*y),.9*y))+.033*(rand.x-.5)+.02*(wave-.5);
    float notch=.196*exp(-x*14.)*(1.-smoothstep(-.17,.02,y));
    float pupil=length(vec2(p.x,.81*(y+.067)))+notch+.018*(wave-.5);
    float gap=ramp(pupil-.245,.018);
    float border=ramp(r-.45,.018);
    float brass=ramp(r-.485,.024)*(1.-ramp(r-.622,.049));
    float edge=ramp(r-.787,.033);
    vec3 l=normalize(vec3(1.15*sin(a),.35+.43*cos(a),.77));
    vec3 tangent=normalize(vec3(side,.66+.65*x,.07*sin(7.*y)));
    vec3 crossbar=vec3(-tangent.y*side,abs(tangent.x),0.);
    float tilt=.34*(rand.x-.5)+.45*(wave-.5)+.14*(tooth-.5);
    vec3 n=normalize(vec3(.88*p.x+.23*sin(y*5.),.39*y+.12*sin(8.*p.x),1.)+
                     crossbar*(tilt+.79*j)+tangent*.17);
    float light=vaneLight(n,l);
#if DEBUG_MODE == 6
    return vec3(light);
#elif DEBUG_MODE == 2
    return .5+.5*n;
#endif
    float shift=dot(n,l)-.72;
    vec3 blue=mix(vec3(.003,.034,.62),vec3(.002,.74,.86),ramp(r-.342+.064*shift,.088));
    vec3 pigment=mix(vec3(.0009,.001,.014),blue,gap);
    pigment=mix(pigment,vec3(.011,.19,.105),border);
    pigment=mix(pigment,mix(vec3(.45,.079,.009),vec3(1.1,.52,.065),ramp(r-.535+.12*shift,.08)),brass);
    pigment=mix(pigment,mix(vec3(.007,.35,.14),vec3(.15,.47,.027),ramp(shift,.39)),ramp(r-.63,.036));
    pigment=mix(pigment,mix(vec3(.006,.068,.047),vec3(.35,.157,.031),ramp(rand.y-.49,.41)),edge);
    float glint=pow(max(dot(n,normalize(l+vec3(0,0,1))),0.),52.);
    float grain=(.26+1.21*fleck)*(.38+tooth)*(.41+.8*rand.y);
    vec3 c=pigment*(.055+3.2*light)*grain*(.51+.53*barb);
    c+=glint*grain*(pigment+.009)*2.6;
    c*=1.-.81*stem;
    c+=vec3(.65,.44,.18)*stem*light*(.017+.44*outer);
    float width=1.005+.26*(rand.y-.5)+.115*sin(7.*root);
    float mask=(1.-ramp(x-width,.054))*(1.-ramp(x+.26*max(0.,-y)-1.105,.10))*(1.-ramp(y+.48*x*x-.847-.052*rand.x,.067)*smoothstep(.0,.32,y));
    c=mix(bg,c,mask*max(stem,mix(.52,1.,barb)-outer*.5*(1.-barb)));
    float shaft=max(0.,-.30-y)*.021;
    float t=min(1.,x/max(.001,shaft));
    float cylinder=sqrt(max(0.,1.-t*t));
    float flute=valueNoise(vec2(t*side*13.,y*5.));
    float ridge=pow(max(0.,cylinder),9.);
    vec3 quill=mix(vec3(.084,.031,.009),vec3(.62,.34,.10),cylinder)
               *(.51+.63*flute-.32*ridge)*(.13+max(0.,l.x*t*side+l.z*cylinder));
    quill+=vec3(.6,.51,.34)*pow(max(0.,cylinder*l.z+t*side*l.x),24.)*flute;
    c*=1.-.79*exp(-max(0.,x-shaft)*59.)*smoothstep(.0,.013,shaft);
    return mix(c,quill,(1.-ramp(x-shaft,.003))*smoothstep(0.,.003,shaft));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    vec2 screen=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=garden(screen);
    float blur=smoothstep(.61,1.62,length(screen-vec2(.18,-.04)));
    for(int k=0;k<25;k++){
        vec2 offset=(vec2(k%5,k/5)-2.)/5.;
        offset+=blur*blur*4.6*(hash22(vec2(float(k),17.))-.5);
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        c+=1./25.*tonemapAgX(plume(uv,6.2831853*fract(iTime/3.0),bg)*1.41);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
