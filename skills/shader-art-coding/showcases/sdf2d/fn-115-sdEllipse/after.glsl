// Argus | A train feather turning in a draught
// @render time=0.35
#define AA 4
const float SWAY = 0.075;
float veil(float d,float w){return 1.0-smoothstep(-w,w,d);}
float bell(float d){return exp(-d*d);}

// Out-of-focus canopy and a second plane of distant filaments.
vec3 canopy(vec2 p){
    float n=fbm(p*2.2,4);
    vec3 c=mix(vec3(.001,.003,.006),vec3(.044,.114,.082),smoothstep(-.4,.65,n-.27*p.y-.08*p.x));
    for(int i=0;i<32;i++){
        vec3 h=hash32(vec2(float(i),32.0));
        vec2 q=p-(h.xy-.5)*vec2(4.0,2.4);
        c+=mix(vec3(.05,.18,.14),vec3(.46,.30,.095),h.z)*h.z*h.z*veil(length(q)-.06-.13*h.z,.045+.06*h.x);
    }
    return c*.31;
}

// Pigment boundaries in growth coordinates. The notch opens toward the quill.
vec3 pigment(vec2 p,float tilt,float drift){
    p.x*=1.0+.22*p.y;
    p.y+=drift;
    float a=sdEllipse(p-vec2(0,.018),vec2(.61,.78));
    float b=sdEllipse(p,vec2(.54,.68));
    float c=sdEllipse(p+vec2(0,.066),vec2(.418,.464));
    float d=sdEllipse(p+vec2(0,.078),vec2(.333,.341));
    p.y-=.155*bell((p.x+.01)*12.0)*veil(p.y+.076,.12);
    float e=sdEllipse(p+vec2(0,.065),vec2(.263,.237));
    vec3 green=mix(vec3(.016,.235,.123),vec3(.29,.31,.048),tilt);
    vec3 col=green*(.42+.58*bell(a*4.0));
    col=mix(col,mix(vec3(.009,.49,.39),vec3(.29,.59,.087),tilt),veil(a,.047));
    col*=1.0-.79*bell((b-.022)*51.0);
    col=mix(col,mix(vec3(.32,.082,.027),vec3(.96,.58,.135),tilt),veil(b,.022));
    col*=1.0-.85*bell((c-.019)*42.0);
    col=mix(col,mix(vec3(.005,.205,.38),vec3(.013,.89,.74),tilt),veil(c,.028));
    col=mix(col,mix(vec3(.029,.018,.27),vec3(.006,.21,.74),tilt),veil(d,.046));
    return mix(col,vec3(.001,.001,.006)+vec3(.005,.002,.021)*tilt,veil(e,.022));
}

vec3 train(vec2 uv,float t,vec3 bg){
    float angle=.94+SWAY*sin(t);
    float co=cos(angle),si=sin(angle);
    vec2 p=mat2(co,si,-si,co)*(uv-vec2(.055+.057*sin(t),.035+.054*cos(t)));
    p.x+=.063*p.y*p.y+.023*sin(4.0*p.y-t)*smoothstep(-.8,.97,p.y);
    float x=abs(p.x), y=p.y;
    float side=sign(p.x);
    float fringe=smoothstep(.54,1.08,length(p*vec2(1.23,1.0)));
    float wind=sin(t-3.1*y-1.3*x+side);
    // Level curves peel away from the rachis and curl up around the ocellus.
    x+=fringe*.019*wind;
    float u=x+.69*y;
    float root=.65*x+.66*length(vec2(x,y+.19))-.674*y+.084*x*x;
    root+=.011*sin(6.0*u+3.0*root)+fringe*.069*fbm(vec2(u*1.95,root*3.6),3);
    float row=root*49.0;
    row+=.68*valueNoise(vec2(row*.23,u*4.0))+.23*valueNoise(vec2(row*.76,u*13.0));
    float id=floor(row);
    vec3 rnd=hash32(vec2(id,side+5.0));
    float f=fract(row)-.5;
    // Neighboring loose barbs separate and gather along their length.
    f+=fringe*.23*sin(5.0*u+6.28*rnd.y+wind*.42);
    float s=u*109.0+id*3.4;
    float twist=valueNoise(vec2(id,s*.042));
    float barbule=valueNoise(vec2(id,s-abs(f)*1.81));
    float taper=veil(y-1.055+.12*x+.46*(rnd.z-.5)+1.07*max(0.0,root-.91),.11);
    float width=mix(.505,.026+.133*rnd.x*rnd.x,fringe)*taper;
    // Integrate narrow fringe edges over the subpixel footprint.
    float footprint=clamp(114.0/(float(AA)*iResolution.y),.028,.29);
    float ribbon=(veil(f-width,footprint)-veil(f+width,footprint))*smoothstep(.0,.12,taper);
    float ridge=bell((f+.034)*10.0);
    float glint=bell((f-.09+.12*twist)*23.0);
    float lens=.49+.29*cos(5.0*p.x+2.1*y+1.6*cos(t))+.19*sin(6.2*y-2.6*p.x+sin(t));
    float tilt=clamp(lens+.45*(rnd.x-.5)+.46*(twist-.5),0.0,1.0);
    float drift=.048*(rnd.y-.5)+.032*(twist-.5)+.018*(barbule-.5);
    vec3 color=pigment(p,tilt,drift);
    float flash=bell((tilt-.81)*5.0);
    color*=(.28+1.48*flash+.35*tilt)*(.43+.84*rnd.z)*(.33+1.20*barbule);
    color*=.35+.65*veil(abs(f)-.38,.135);
    color=mix(color,color*.28+vec3(.013,.009,.004),ridge);
    float velvet=smoothstep(.16,.36,length(p+vec2(0,.063)));
    color+=vec3(1,.9,.65)*glint*(.011+1.72*flash*rnd.y*rnd.y)*(.058+.942*velvet);
    color+=vec3(.41,.51,.33)*fringe*ridge*(.09+.64*twist)*(.22+flash);
    color*=1.0+veil(abs(f)-.43,.04)*.27*cos(4.3*s-abs(f)*9.0)*velvet;
    vec3 under=mix(color*.15,bg,fringe);
    vec3 result=mix(under,color,ribbon);
    float radius=max(.0001,-.026*(y+.21));
    float q=p.x/radius;
    float cover=veil(y+.32,.118);
    result*=1.0-.76*cover*bell((q-.94)*.86);
    vec3 quill=mix(vec3(.036,.013,.005),vec3(.77,.49,.21),bell((q+.27)*1.31));
    quill+=vec3(.64,.56,.34)*bell((q+.36)*6.0);
    quill*=.54+.52*valueNoise(vec2(q*8.0,y*11.0))+.12*valueNoise(vec2(q*12.0,y*89.0));
    return mix(result,quill,cover*veil(x-radius,.0016));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.0);
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=canopy(uv);
    vec3 sum=vec3(0);
    for(int i=0;i<AA;i++) for(int j=0;j<AA;j++){
        vec2 offset=(2.0*(vec2(i,j)+.5)/float(AA)-1.0)/iResolution.y;
        vec3 lit=train(uv+offset,t,bg);
        sum+=lit/(1.0+.46*lit);
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA)*exp(-.23*dot(uv,uv))),1);
}
