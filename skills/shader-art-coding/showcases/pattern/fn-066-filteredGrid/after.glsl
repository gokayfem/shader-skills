// Squall • macro study of water pinned to a ripstop fly
// @render time=0.18
const float pitch=79.;
const float duty=10.;
const float tau=6.2831853;
const mat2 bias=mat2(.906308,.422618,-.422618,.906308);
float bell(float x){return exp(-x*x);}
float spot(vec2 p){return exp(-dot(p,p));}
float sat1(float x){return clamp(x,0.,1.);}

// Cloth coordinates follow the tension at the tape edge.
vec2 loom(vec2 q){
    vec2 p=bias*q;
    p.y*=1.12;
    p.x+=6.*sin(.015*p.y+.003*p.x)+3.*sin(.023*p.x+.015*p.y);
    p.y+=4.*sin(p.x*.026+.011*p.y);
    return p;
}
float fold(vec2 p){
    float s=p.x+267.;
    return 14.*sin(.021*p.x+1.4*sin(.012*p.y))+
           6.*sin(.037*p.y+.012*p.x)+3.*sin(.048*p.x-.029*p.y)
           +10.*bell((s+25.)/23.)-6.*bell((s-7.)/13.)+
           2.6*valueNoise(p*.035);
}
vec3 textile(vec2 q,float px){
    vec2 p=loom(q);
    float s=p.x+267.;
    float z=fold(p);
    vec2 slope=vec2(fold(p+vec2(1,0)),fold(p+vec2(0,1)))-z;
    vec3 n=normalize(vec3(-slope,1));
    vec3 key=normalize(vec3(-.89,.38,.34));
    float light=sat1(dot(n,key));
    float pool=.16+1.05*bell((q.y-.34*q.x+8.)/187.);
    vec2 u=p/pitch;
    float rib=filteredGrid(u+.5/duty,vec2(1.329,1.488)*(px/pitch),duty);
    vec2 d=fract(u+.5)-.5;
    float edge=min(abs(d.x),abs(d.y))*duty;
    float lift=bell((edge-.58)*6.);
    // Alternate over and under at the crossings. Reinforcement is a pair of bundled yarns.
    vec2 a=p*(tau/5.)+.26*sin(p.yx*.43)+.17*sin(p*.81);
    vec2 arc=cos(a);
    float top=.5+.5*cos(a.x*.5)*cos(a.y*.5);
    float twill=mix(arc.y,arc.x,top);
    float strand=mix(sin(a.y*2.+p.x*.8),sin(a.x*2.+p.y*.8),top);
    float gloss=mix(sin(a.y),sin(a.x),top);
    float grit=valueNoise(p*.97);
    float yarn=.81+.43*twill+.12*strand+.27*(grit-.5);
    vec3 dye=mix(vec3(.011,.112,.131),vec3(.043,.27,.263),rib);
    yarn*=1.-.51*lift;
    yarn*=1.+rib*(.3*cos(edge*12.)-.14);
    float sheen=pow(sat1(dot(n,normalize(vec3(-.52,.23,1.)))),21.);
    float silk=pow(sat1(.58+.38*gloss+.21*(grit-.5)),6.);
    vec3 spec=vec3(.63,.87,1.)*(.028+.68*sheen)*(.24+silk*2.3);
    vec3 col=dye*yarn*(.28+3.8*light)+spec;
    // Double stitched folded binding
    col*=1.-.9*exp(-max(s,0.)*.103);
    if(s<1.){
        float seam=abs(s+46.)-29.;
        float along=mod(p.y+step(0.,s+46.)*9.,31.)-15.5;
        float dist=length(vec2(seam,max(abs(along)-10.,0.)));
        float hole=length(vec2(seam,abs(along)-11.));
        vec3 tape=mix(vec3(.049,.069,.081),vec3(.89,.187,.018),smoothstep(-94.,-91.,s));
        tape*=.47+.34*light*5.+.39*bell((s+5.)/3.);
        tape*=.79+.24*cos(1.62*p.y+.46*sin(.8*p.x))+.36*grit;
        float pucker=(seam+.45*(abs(along)-11.))*bell(hole/8.);
        tape*=1.-.12*pucker;
        tape*=1.-.91*bell(hole/5.);
        tape*=1.-.74*bell((dist-2.)/2.);
        vec3 thread=vec3(1.,.71,.38)*(.49+light*1.7)*(.82+.46*cos(2.5*seam-p.y*1.4));
        thread*=bell((seam+.9)*.42)*smoothstep(0.,5.,hole);
        tape=mix(tape+spec*.4,thread,1.-smoothstep(1.9,2.8,dist));
        col=mix(tape,col,smoothstep(-1.,1.,s));
    }
    return col*pool;
}

// A slit of sun through broken cloud and a dark bank of trees.
vec3 sky(vec3 r,float t){
    float a=atan(r.x,r.z+.00001);
    float h=r.y+.11*r.x;
    float ridge=.09+.17*sin(a*3.)+.14*valueNoise(vec2(12.*a,7.))+
        .085*valueNoise(vec2(59.*a,3.))+.038*valueNoise(vec2(133.*a,1.));
    float clouds=valueNoise(4.*r+vec3(.12*sin(t),0,0))+.34*valueNoise(13.*r);
    vec3 env=mix(vec3(.44,.91,1.65),vec3(6.,7.,8.),smoothstep(.29,1.,clouds));
    env*=.53+.78*bell((h-.33)*4.);
    env*=smoothstep(ridge-.025,ridge+.025,h);
    vec2 sun=r.xy-vec2(-.712,.546);
    float shine=spot(sun*vec2(5.,9.))*18.+spot(sun*21.)*216.+spot(sun*50.)*2000.+spot((sun-vec2(.087,.052))*62.)*530.;
    env+=vec3(1.,.88,.62)*shine*smoothstep(.05,.32,r.z);
    env+=vec3(.017,.034,.036)+vec3(.87,.29,.058)*spot((r.xy-vec2(-.79,-.43))*vec2(5.,10.));
    return env;
}
// Non-circular contact line, perturbed by a travelling gust.
vec2 shape(vec2 p,float phase,float amp){
    float stretch=amp*(.105*sin(phase)+.048*sin(2.*phase+.5));
    vec2 v=p*vec2(1.+stretch,.93-stretch);
    v.x+=.092*v.y+.089*v.y*v.y+.04*sin(v.y*5.+phase)*amp;
    v.y+=.072*v.x*v.x+.034*sin(4.*v.x+.7);
    return v;
}
void rain(inout vec3 col,vec2 q,vec2 center,float rad,float phase,float amp,float px){
    vec2 p=(q-center)/rad;
    if(dot(p,p)>5.)return;
    vec2 v=shape(p,phase,amp);
    float l=length(v);
    vec2 sun=vec2(-.794,.608);
    float shadow=length(v+.49*sun);
    col*=1.-.84*(1.-smoothstep(.57,1.42,shadow));
    col*=1.-.78*bell((l-1.)*12.);
    col+=col*2.7*bell((shadow-.72)*6.)*smoothstep(1.,1.25,l);
    if(l>1.+px/rad)return;
    float z=sqrt(max(.0064,1.0064-dot(v,v)));
    vec2 g=vec2(dot(v,shape(p+vec2(.001,0),phase,amp)-v),
                dot(v,shape(p+vec2(0,.001),phase,amp)-v))*1000.;
    vec3 n=normalize(vec3(g,z));
    vec3 r=reflect(vec3(0,0,-1),n);
    // The local normal of the fly tips the reflected horizon.
    vec2 uv=loom(center);
    float tilt=.55*(fold(uv+vec2(1,0))-fold(uv));
    r.xy=mat2(cos(tilt),sin(tilt),-sin(tilt),cos(tilt))*r.xy;
    vec3 ray=refract(vec3(0,0,-1),n,.75188);
    vec2 hit=q-ray.xy/ray.z*(z-.08)*rad;
    vec3 floorColor=textile(hit,px*(.44+.8*l*l));
    float caustic=bell((length(v+.21*sun)-.571)*9.)*smoothstep(.15,.75,-dot(v,sun));
    float flood=spot((v+.51*sun)*2.6);
    vec3 transmitted=floorColor*(.105+flood*3.35+caustic*4.7);
    float F=.021+.979*pow(1.-n.z,5.);
    vec3 water=mix(transmitted,sky(r,phase),F);
    water+=vec3(.77,.93,1.)*bell((length(v+.27*sun)-.56)*26.)*
           spot((v+.81*sun)*4.)*(.2+.8*floorColor.g);
    water+=vec3(.17,.41,.45)*bell((l-.95)*35.)*(.43+.4*sin(13.*v.x+6.*v.y));
    col=mix(col,water,1.-smoothstep(-.65,.65,(l-1.)*rad/px));
}
vec3 scene(vec2 q,float t,float px){
    vec3 col=textile(q,px);
    vec2 id=floor(q/57.);
    vec3 h=hash32(id);
    float margin=.1+.16*pow(h.z,3.);
    vec2 c=(id+margin+(1.-2.*margin)*h.xy)*57.;
    vec2 big=vec2(47.,9.);
    vec2 left=vec2(-148.,-104.);
    vec2 right=vec2(249.,132.);
    if(abs(c.x)<462. && abs(c.y)<255. && length(c-big)>167. && length(c-left)>85. && length(c-right)>79. && abs(loom(c).x+267.)>21.)
        rain(col,q,c,1.1+10.*pow(h.z,3.),h.y*tau,.16,px);
    rain(col,q,big+vec2(-6.,9.)*sin(t),112.,t,1.,px);
    rain(col,q,left,53.,t*2.+.7,.37,px);
    rain(col,q,right,46.,t*2.-1.4,.42,px);
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 q=(fragCoord-.5*iResolution.xy)*540./iResolution.y;
    float px=540./iResolution.y;
    float t=tau*fract(iTime/3.);
    vec3 col=vec3(0);
    float blur=px*.48+3.4*smoothstep(91.,382.,abs(q.y-.34*q.x));
    for(int i=0;i<32;i++){
        float a=float(i)*2.4;
        vec2 offset=vec2(cos(a),sin(a))*sqrt((float(i)+.5)/32.);
        col+=tonemapAgXPunchy(scene(q+blur*offset,t,px*.65)*1.36);
    }
    fragColor=vec4(linearToSrgb(col/32.),1.);
}
