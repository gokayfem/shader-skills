// Courtship | a breeze turns a train covert into the light.
// @render time=0.35
#define DEBUG_MODE 0
const float CYCLE=6.283185307;
const float ROLL=.47;
const float DENSITY=40.;
float bell(float x){return exp(-x*x);}
float fade(float a,float b,float x){return 1.-smoothstep(a,b,x);}

// Defocused glints through the understory
vec3 garden(vec2 uv){
    vec3 c=vec3(.001,.003,.004);
    for(int i=0;i<48;i++){
        vec3 r=hash32(vec2(i,91));
        vec2 q=(r.xy-.5)*vec2(4.4,2.6);
        float d=length((uv-q)*vec2(1.1,1.))-.065-.25*r.z;
        float blur=.025+.17*r.y;
        vec3 sky=mix(vec3(.027,.078,.081),vec3(.17,.20,.105),r.z*r.z);
        c+=sky*(.11+.88*bell((q.x+1.2)*1.6+q.y))*
           (fade(-blur,blur,d)+.19*bell(d/blur));
    }
    return c*.47+vec3(.002,.007,.009);
}

// Structural color shifts with local platelet tilt.
vec3 enamel(vec2 p,float angle,float variation){
    float d=length(vec2(p.x*1.13,p.y-.016));
    float notch=.135*bell(p.x*9.);
    float k=length(vec2(p.x*.94,p.y+.083+notch));
    float f=.5+.5*sin(4.*angle+variation);
    vec3 green=mix(vec3(.007,.055,.042),vec3(.07,.29,.065),f);
    vec3 copper=mix(vec3(.25,.047,.011),vec3(.68,.37,.058),f);
    vec3 lagoon=mix(vec3(.002,.17,.25),vec3(.003,.58,.37),f);
    vec3 cobalt=mix(vec3(.027,.009,.24),vec3(.002,.13,.79),f);
    vec3 c=green*(.33+.67*fade(.72,1.14,d));
    c=mix(c,lagoon*.74,fade(.68,.715,d));
    c=mix(c,copper,fade(.62,.673,d));
    c*=1.-.75*bell((d-.51)*37.);
    c=mix(c,lagoon,fade(.468,.508,d));
    c=mix(c,cobalt,fade(.37,.413,d));
    c=mix(c,vec3(.0025,.001,.012),fade(.225,.252,k));
    return c;
}
vec3 plume(vec2 uv,float t,vec3 bg){
    float a=1.09+.028*sin(t);
    vec2 p=mat2(cos(a),sin(a),-sin(a),cos(a))*(uv-vec2(.29,.085));
    p.x+=.063*p.y*p.y+.038*sin(t-1.7*p.y)+.009*sin(2.*t-5.*p.y);
    float side=p.x<0.?-1.:1.;
    float x=abs(p.x);
    float y=p.y+.29;
    float roll=ROLL*sin(t-1.6*p.y);
    // Nested arcs leave the quill and fan out around the ocellus.
    float crown=smoothstep(.05,.62,y);
    float radius=mix(x,sqrt(x*x+.0064)-.08,crown);
    float b=length(vec2(radius*1.23+.076,y))-.51*y-.076+.44*radius;
    b+=.024*sin(y*6.+2.*x)*x + .013*p.x;
    float edge=smoothstep(.58,.94,length(p));
    float row=DENSITY*(b+.005*sin(17.*b+3.*y)+.003*sin(24.*x+8.*y)
               +edge*(.011*sin(13.*b+4.*y+.6*sin(t))+.008*sin(12.*b-6.*x)));
    vec3 c=bg;
    for(int j=1;j>=-1;j--){
        float id=floor(row)+float(j);
        vec3 root=hash32(vec2(id,501.));
        float join=crown*fade(.025,.28,x);
        if(side<0.)root=mix(hash32(vec2(id,-501.)),root,join);
        float u=row-id-.5+.35*(root.x-.5)+(.035+.16*edge)*sin(15.*y+21.*root.z+edge*sin(t+root.x));
        float end=.91-.12*b+.32*(root.y-.5)+.09*edge*sin(8.*b);
        float reach=end-p.y- .55*x*x;
        float fill=fade(.82,1.5,b);
        float width=(.69-.31*edge)*(.82+.33*root.z)*smoothstep(0.,.38,reach);
        width*=mix(.64,1.,fill);
        if(abs(u)>width+.18 || reach<=0.)continue;
        // Each slanted pair of vanules has its own scale, twist and phase.
        float s=(y+.59*x+.24*exp(-8.*x)*crown)*77.+root.z*10.-abs(u)*.68;
        vec2 key=vec2(id,side*(120.+floor(s)));
        vec3 h=hash32(key);
        float v=fract(s)-.5;
        float rib=bell((v+.22)*6.);
        float split=fade(.0,.15,root.x)*smoothstep(.49,.92,length(p));
        width*=1.-.76*split;
        width*=.94+.12*h.x;
        float n=u/max(width,.001);
        float gleam=bell((v+.17)*5.);
        float angle=roll+side*(.77*x+.32*(1.-join)*sin(6.*b+2.*y))+.57*(root.y-.5)+.48*(h.y-.5);
        float light=.26+1.35*bell(2.7*angle)+2.5*bell(8.*(angle-.12));
        float relief=(.68+.56*h.z)*(.58+.22*gleam+.32*bell(9.*u)+.23*rib);
        vec2 pigment=p+vec2(.016*(h.x-.5),.045*(root.z-.5));
        vec3 color=enamel(pigment,angle,h.x)*light*relief;
        color*=.24+.76*fade(.24,1.1,abs(n+.19));
        color+=vec3(.53,.63,.61)*bell((u+.056)*19.)*(.009+.12*bell(6.*(angle+.22)))*(.3+h.z);
        color*=.68+.32*fade(.31,.52,abs(v));
        color*=1.-.70*bell((u-.16)*16.);
        float cover=fade(width-.065,width+.065,abs(u));
        c*=1.-.38*fill*fade(width,width+.14,abs(u));
        c=mix(c,color,cover);
#if DEBUG_MODE == 3
        c=mix(c,h,cover);
#endif
    }
    float w=.026*smoothstep(.22,1.65,-p.y);
    float q=p.x/max(w,.0001);
    float shade=smoothstep(.29,.48,-p.y);
    c*=1.-.84*shade*bell((q-.6)*.66);
    vec3 shaft=vec3(.27,.135,.041)*(.18+.85*bell((q+.28)*1.7))+
               vec3(.64,.55,.35)*bell((q+.48)*6.);
    shaft*=.92+.08*sin(q*30.+p.y*5.);
    return mix(c,shaft,shade*fade(w-.002,w+.002,x));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    float t=CYCLE*fract(iTime/3.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=garden(uv);
    for(int i=0;i<16;i++){
        vec2 o=(vec2(i%4,i/4)-1.5)*.25;
        float blur=smoothstep(.48,1.66,length(uv-vec2(.24,.06)));
        vec2 p=uv+2.*o/iResolution.y+blur*.012*vec2(cos(2.4*float(i)),sin(2.4*float(i)))*sqrt(float(i)/16.);
        c+=tonemapAgX(plume(p,t,bg)*1.26/(1.+.35*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(c/16.)+ditherTPDF(fragCoord,0),1.);
}
