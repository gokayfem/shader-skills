// Pavonine | a breeze in the aviary
// @render time=1.5
#define DEBUG_MODE 0
const float TAU_F = 6.2831853;
const float RESPONSE = 1.0;
float sqF(float x){return x*x;}
float bellF(float x){return exp(-x*x);}
vec3 garden(vec2 p){
    vec3 col = mix(vec3(.002,.006,.009),vec3(.009,.024,.035),valueNoise(1.85*p+4.0));
    for(int i=0;i<24;i++){
        vec2 id=vec2(i,72);
        vec2 q=p-(hash22(id)-.5)*vec2(4.,2.3);
        float r=length(q)/(.055+.19*hash12(id+63.));
        col+=mix(vec3(.1,.34,.27),vec3(1.,.51,.15),hash12(id+12.))*
             (.005+.075*hash12(id+5.))*(1.-smoothstep(.53,1.34,r)+.8*exp(-r*r*.27));
    }
    return col;
}
// Evaluate a specular lobe in the feather's own coordinates.
float flashF(float angle,float t){
    return bellF((angle-.34*sin(t)-.11*cos(2.*t)) * 9.);
}
vec3 plume(vec2 uv,float t,float px){
    vec3 bg=garden(uv+.018*sin(t));
    float a=1.04+.04*sin(t);
    vec2 p=mat2(cos(a),sin(a),-sin(a),cos(a))*(uv-vec2(.24+.068*sin(t),.038+.042*cos(t)))*.96;
    float y=p.y;
    p.x+=.063*y*y+.018*sin(4.*y-t);
    float x=abs(p.x);
    float side=sign(p.x);
    float wave=.024*sin(6.*y+side+t);
    float w=.87+.18*sin(2.45*y+.66)+wave;
    // Drag increases towards the unsupported ends.
    float loose=smoothstep(.54,1.03,length(vec2(x,y*.79)));
    x+=loose*(.018*sin(y*9.+3.*x+side-2.*t)+.014*sin(13.*x+3.*y+t))*smoothstep(.0,.3,x);
    float root=sqrt(sqF(y+.59)+.025);
    float spread=.5*(y+.59-root);
    float s=(x-.54*spread)/w;
    float tuft=valueNoise(vec2(s*18.+side*20.,y*2.2));
    s+=loose*(tuft-.5)*.017;
    float u=64.*s+.32*sin(25.*s+6.*y)+.12*sin(64.*s-11.*y)+(.32+.27*loose)*(valueNoise(vec2(s*31.,y*4.+side))-.5);
    float id=floor(u);
    vec2 key=vec2(id,side);
    float rand=hash12(key);
    float f=fract(u)-.5;
    float tip=1.18-.39*min(5.,s*s)+.34*rand+.13*sin(id*.8);
    float open=loose*(.59+.74*tuft);
    float width=mix(.558,.06+.18*rand,min(1.,open));
    float aa=px*64./w;
    float focus=smoothstep(.48,1.38,abs(y-.2*x))*.94;
    aa+=focus*.83;
    float cover=1.-smoothstep(width-.48*aa,width+.48*aa,abs(f));
    cover=mix(cover,min(1.,width*2.),smoothstep(.52,1.45,aa));
    cover*=1.-smoothstep(tip-.21,tip,y);
    float grain=valueNoise(vec2(id*8.,y*13.));
    float flake=valueNoise(vec2(id*9.,y*91.));
    float fold=valueNoise(vec2(s*11.+side,y*3.));
    float r=length(vec2(p.x*(1.-.14*y),(y+.032)*.84))+.037*(rand-.5)+.026*(grain-.5)+.014*(flake-.5);
    float heart=length(vec2(p.x,(y-.045+.103*bellF(x*13.))*1.18));
    vec3 ink=vec3(.0007,.001,.007);
    vec3 blue=mix(vec3(.012,.026,.39),vec3(.003,.64,1.14),smoothstep(.23,.37,r));
    vec3 dye=mix(ink,blue,smoothstep(.203,.262,heart+.025*(rand-.5)+.01*grain));
    dye=mix(dye,vec3(.008,.045,.072),smoothstep(.37,.406,r));
    dye=mix(dye,vec3(.91,.42,.11),smoothstep(.398,.438,r));
    dye=mix(dye,vec3(.24,.057,.018),smoothstep(.44,.563,r));
    dye=mix(dye,vec3(.36,.54,.068),smoothstep(.55,.598,r));
    dye=mix(dye,vec3(.022,.36,.19),smoothstep(.588,.67,r));
    dye=mix(dye,vec3(.026,.175,.138),smoothstep(.67,.8,r));
    // Paired rows of tilted barbules, with a central cylindrical ridge.
    float phase=TAU_F*(y*(56.+rand*23.)+rand+abs(f)*.44+grain*.58);
    float detail=(1.-focus)*(1.-smoothstep(.11,.45,aa));
    float rib=bellF((f+.14)*8.);
    float theta=p.x*.94+y*.62+.24*(grain-.5)+.44*(rand-.5)+.58*(fold-.5);
    // Structural colour shifts from green to violet at grazing incidence.
    dye=mix(dye,dye.gbr*vec3(.18,.66,1.4),.48*smoothstep(.26,1.,abs(theta-.34*sin(t))));
    float facet=theta+.115*sin(phase)*detail+.15*(flake-.5);
    vec3 tint=dye*3.4+vec3(.004,.006,.012);
    // Hold material coordinates and tint fixed to isolate specular flicker at 60 Hz.
    vec3 now=tint*flashF(facet,t);
    vec3 prev=tint*flashF(facet,t-TAU_F/180.);
    float delta=abs(temporalLuminance(now)-temporalLuminance(prev));
    float risk=smoothstep(.018,.16,delta)*RESPONSE;
    // A wider normalized lobe integrates unresolved neighboring facets.
    float broad=.5*bellF((theta-.34*sin(t)-.11*cos(2.*t))*4.5);
    vec3 glint=mix(now,tint*broad,max(risk,1.-detail));
    float keyLight=.115+1.04*bellF((theta-.29*sin(t))*2.9)+.48*bellF((p.x+.61+.13*sin(t))*5.);
    vec3 body=dye*keyLight*(.49+.59*grain)*(.57+.83*rand);
    float back=bellF((theta+.77-.18*cos(t))*5.);
    vec3 rim=vec3(1.,.63,.24)*back*(.008+.62*loose);
    body+=glint+rim*(.32+grain)+(.06+back)*rib*sqrt(dye)*detail;
    body*=.71+detail*(.22*cos(phase)+.28*cos(TAU_F*f));
    body*=.57+.9*flake;
    body*=.6+.65*fold;
    vec3 col=mix(bg,body,cover);
    // Tapered rachis and contact occlusion.
    float shaft=.021*max(0.,-y-.29);
    float h=p.x/max(shaft,.001);
    float fibre=valueNoise(vec2(h*11.,y*23.));
    vec3 bone=mix(vec3(.11,.039,.009),vec3(.88,.55,.22),.32+.38*fibre+.25*valueNoise(vec2(y*16.,0.)));
    bone*=.084+.46*bellF((h+.42)*1.6)+1.65*bellF((h+.4+.12*sin(5.*y))*6.)+.3*bellF((h-.85)*9.);
    bone+=vec3(.86,.9,.68)*bellF((h+.68)*21.)*fibre;
    col*=1.-.74*exp(-x*36.)*smoothstep(.0,.014,shaft);
    col=mix(col,bone,(1.-smoothstep(shaft-px,shaft+px,x))*smoothstep(0.,.005,shaft));
    if(DEBUG_MODE==5)return vec3(risk*cover);
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0.);
    for(int i=0;i<9;i++){
        vec2 uv=(2.*(fragCoord+(vec2(i%3,i/3)-1.)/3.)-iResolution.xy)/iResolution.y;
        vec3 light=plume(uv,TAU_F*fract(iTime/3.),0.66667/iResolution.y);
        col+=(1./9.)*tonemapAgX(light*1.94/(1.+.37*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
