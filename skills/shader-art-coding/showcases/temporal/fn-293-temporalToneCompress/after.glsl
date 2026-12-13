// Argus • the train in a draught
// @render time=0.18
#define DEBUG_MODE 0  // 5 rejected history, 6 unfiltered radiance
const float persistence=.39;
const float widthSigma=1.1;
const float sweep=.59;
float bell(float x){return exp(-x*x);}
float edge(float d,float r){return smoothstep(r-.009,r+.009,d);}

// Defocused vanes below the subject, with sun circles in gaps.
vec3 underwing(vec2 p,float a){
    vec2 q=vec2(p.y+.55*p.x,p.x-.55*p.y);
    float v=q.x+.17*q.y*q.y+.05*sin(a+q.y);
    float w=valueNoise(vec2(v*6.,q.y*2.));
    vec3 c=mix(vec3(.003,.009,.012),vec3(.014,.055,.054),w*w);
    c+=vec3(.069,.029,.009)*bell((v-.35)*5.)*(.1+w);
    for(int i=0;i<22;i++){
        vec2 h=hash22(vec2(float(i),8.));
        float r=.025+.092*h.y;
        float d=length(p-(h-.5)*vec2(3.8,2.3)-.046*sin(a+h*9.))/r;
        c+=mix(vec3(.013,.13,.093),vec3(.33,.16,.038),h.x*h.x)
            *(.5+.47*sin(a+h.x*36.))*(1.-smoothstep(.5,1.47,d));
    }
    return c;
}

// Structural colour bands. Their boundaries migrate along each barb.
vec3 pigment(float d,float inner,float shift){
    vec3 blue=mix(vec3(.056,.013,.25),vec3(.002,.21,.66),shift);
    vec3 c=mix(vec3(.001,.002,.011),blue,edge(inner,.255));
    c=mix(c,vec3(.002,.49,.54),edge(d,.30+.034*shift));
    c=mix(c,vec3(.001,.19,.14),edge(d,.396));
    c=mix(c,vec3(.07,.024,.007),edge(d,.425));
    c=mix(c,mix(vec3(.36,.09,.025),vec3(.94,.48,.085),shift),edge(d,.447));
    c=mix(c,vec3(.32,.37,.032),edge(d,.56));
    c=mix(c,vec3(.025,.118,.039),edge(d,.594));
    c=mix(c,vec3(.012,.38,.23),edge(d,.621));
    c=mix(c,mix(vec3(.12,.063,.01),vec3(.004,.151,.119),shift),edge(d,.708));
    return c;
}

vec3 plume(vec2 uv,float a){
    vec2 p=uv-vec2(.27,.065);
    p=vec2(dot(p,vec2(-.41,.912)),dot(p,vec2(.912,.41)));
    p.x+=.027*sin(a+1.8*p.y)+.046*p.y*p.y;
    float x=abs(p.x),y=p.y;
    float n=valueNoise(p*4.5)-.5;
    float wrinkle=valueNoise(p*vec2(10.,6.))-.5;
    float s=sqrt(x*x+.0008);
    float radius=length(vec2(p.x*(1.05+.19*y),.82*y));
    float loose=smoothstep(.586,.98,radius);
    float wind=sin(a-4.*x+2.*y);
    // Inverse growth coordinates, widening the vane towards frayed ends.
    float row=(y-.38*s-.98*x*x+.042*n+.007*wrinkle
        +loose*(.04*wind+.023*sin(6.*x+4.*y)))*47./(1.+.36*x*x);
    float lamp=p.x+.44*y-sweep*sin(a)+.11*sin(6.*y+2.*p.x)+.33*n;
    float focus=1.-.55*loose;
    vec3 c=underwing(uv,a)*(.21+.79*loose);
    float core=length(vec2(p.x,(y+.053)*1.24))+.23*bell(x*13.)*smoothstep(.02,.22,-y);
    for(int j=-1;j<=1;j++){
        float id=floor(row)+float(j);
        vec2 h=hash22(vec2(id,1.));
        float drift=(h.x-.5)*(.29+loose*.89)+(.05+loose*.24)*sin(s*9.+h.y*35.+wind*loose);
        float b=row-id-.5-drift;
        float u=s+.36*x*x+.07*y;
        float tip=.71+.91*h.y+.21*sin(id*.52);
        float endFade=1.-smoothstep(tip-.21,tip,radius);
        float w=(.704-.45*loose)*(.85+.29*h.x)*(.38+.62*endFade);
        float z=b/w;
        // Opposed hooks grow away from the raised spine.
        float longitudinal=u*112.+h.x*35.;
        float hooks=longitudinal-abs(z)*.82+.24*sin(longitudinal*1.1)+.5*wrinkle;
        float tuft=valueNoise(vec2(hooks*.68,id));
        float ridge=cos(6.2831853*hooks);
        float cover=endFade*(1.-smoothstep(.68,1.06,abs(z)+.11*ridge-.22*tuft));
        // Detached barbules catch a soft rim outside the spine.
        float silk=bell((abs(b)-.39)*13.)*loose*endFade*tuft;
        c+=vec3(.065,.105,.071)*silk;
        float d=radius+.053*n+.018*wrinkle+.036*(h.y-.5)+.016*(tuft-.5);
        float tilt=lamp+.35*(h.x-.5)+.27*wrinkle+.13*(tuft-.5);
        float shift=.53+.44*sin(3.2*tilt+5.*d+1.25*h.y);
        vec3 dye=pigment(d,core+.65*(d-radius),shift);
        float body=bell(tilt*2.85);
        float rib=bell(z*4.);
        float occlusion=.34+.66*bell((z+.23)*1.56);
        vec3 lit=dye*(.23+2.55*body)*occlusion*(.47+tuft+.22*ridge)*(.44+h.y);
        lit+=mix(dye,vec3(.99,.78,.39),.18)*rib*(.09+.88*body);
        float sheen=bell((tilt+.36*z)*12.)*(.1+.9*body);
        float flare=bell((tuft-.83)*11.)*bell((ridge-.91)*3.);
        lit+=mix(vec3(.41,.84,1.),vec3(1.,.69,.28),edge(d,.42))
            *sheen*(.22+.78*edge(core,.26))*(.016+.14*rib+8.*flare)*focus;
        c=mix(c*(1.-.42*endFade*bell((z-.8)*2.)),lit,cover);
    }
    // Rachis narrows under the eye. The lower lip shadows the roots.
    float base=smoothstep(.55,2.25,-y);
    float w=.003+.034*base;
    float q=p.x/w;
    float shaft=1.-smoothstep(-.86,-.54,y);
    c*=1.-.81*shaft*bell((q-1.)*.72);
    vec3 horn=mix(vec3(.032,.012,.004),vec3(.51,.27,.078),bell((q+.36)*1.58));
    horn*=.4+.55*valueNoise(vec2(q*10.,y*12.))+.26*sin(4.*y+a);
    horn+=vec3(.97,.86,.52)*bell((q+.32+.15*sin(a))*9.)*(.15+bell((y+1.36)*4.));
    return mix(c,horn,shaft*(1.-smoothstep(.85,1.1,abs(q))));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    vec3 mean=vec3(0.),sq=mean,now=mean;
    // Rotated four-point pixel footprint inside a wider cross of moment taps.
    for(int i=0;i<8;i++){
        vec2 d=i<4?vec2(.375,.125):vec2(1.,0.);
        if(i%2==1)d=vec2(-d.y,d.x);
        if((i/2)%2==1)d=-d;
        vec3 tap=temporalToneCompress(plume(p+d*2./iResolution.y,t));
        mean+=tap*.125;sq+=tap*tap*.125;
        if(i<4)now+=tap*.25;
    }
    vec3 prev=temporalToneCompress(plume(p,t-.034906585));
    vec3 h=temporalClipVariance(prev,mean,sqrt(max(sq-mean*mean,vec3(0.))),widthSigma);
    vec3 col=temporalToneExpand(mix(now,h,persistence));
#if DEBUG_MODE == 5
    col=abs(prev-h)*5.;
#elif DEBUG_MODE == 6
    col=temporalToneExpand(now);
#endif
    fragColor=vec4(linearToSrgb(tonemapAgXPunchy(col*1.4/(1.+.19*dot(p,p)))),1.);
}
