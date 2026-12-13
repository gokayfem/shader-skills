// Argus | rachis along +x, transverse coordinate y
// @render time=1.65
#define AA 4
#define CUBIC 1.0
// Reflection in an orthonormal barb frame. Set CUBIC to 0.0 for L2.
float lightField(vec3 d){
    return max(0.,shEvalL3(d,vec4(1.1,.11,.15,.28),vec4(.12,-.19,.15,.32),.13,
             CUBIC*vec4(.27,.13,-.13,.29),CUBIC*vec3(.24,.14,.27)));
}
// Defocused lower train, grouped into ribbons at varying depths.
vec3 train(vec2 p,float phase){
    vec3 c=vec3(.002,.005,.008);
    for(int k=0;k<3;k++){
        float j=float(k);
        float y=p.y+.31*sin(2.2*p.x+j*2.7)+.022*sin(phase+j);
        float u=(y+.15*p.x*(j-1.))* (4.+2.*j)+j*14.;
        float a=hash12(vec2(floor(u),j));
        float stripe=exp(-10.*(fract(u)-.5)*(fract(u)-.5));
        float glint=pow(.5+.5*cos(3.*p.x+4.*a+j+sin(phase)),5.);
        c+=mix(vec3(.006,.055,.047),vec3(.19,.108,.027),pow(a,5.))
            *(.06+.32*stripe)*(.17+glint)*(.23+.75*a);
    }
    return c;
}
vec3 plumage(vec2 p,float phase,vec3 bg){
    float x=p.x+.20;
    float side=p.y<0.?-1.:1.;
    float y=abs(p.y);
    // Confocal parabolas start on the shaft, wrapping the eyespot.
    float radius=length(vec2(x,y));
    float a=sqrt(max(0.,.5*(radius+x)));
    float q=sqrt(max(0.,.5*(radius-x)));
    vec2 t=normalize(vec2(a+.037,side*q));
    float free=smoothstep(.69,1.04,length(p*vec2(.87,1.)));
    float wind=sin(phase-3.*a+5.*q);
    float u=q*81.+.36*sin(q*54.+side+3.*a)+.14*sin(22.*a+57.*q)
            +free*(.75*sin(q*29.+a*6.+side)+.83*wind);
    float id=floor(u);
    vec2 h=hash22(vec2(id+1.,side));
    float f=fract(u)-.5+.13*(h.x-.5)*sin(3.14159265*fract(u));
    float e=length(vec2((p.x-.02)*.88,y*(1.-.16*p.x)))+.036*(h.x-.5)
          +.014*sin(18.*a+q*5.)+.022*sin(11.*q+side);
    float core=length(vec2(p.x-.157*exp(-y*y*74.)+.064,y*1.22))+.033*(h.y-.5);
    float fringe=smoothstep(.73,.94,e+.16*(h.x-.5));
    float width=mix(.48,.092+.12*h.y,fringe);
    float b=f/width;
    // Paired ranks of tilted barbules extending from the ramus.
    float s=a*sqrt(radius)+q*q*log((a+sqrt(radius)+.001)/(q+.001));
    float teeth=s*83.-abs(f)*2.3+h.x*4.+.13*sin(68.*a+id);
    float scales=.5+mix(.41,.16,fringe)*cos(6.2831853*teeth);
    float tilt=valueNoise(vec2(id,42.*a));
    float sheen=valueNoise(vec2(id+3.,113.*a-abs(f)));
    vec3 n=normalize(vec3(-.46*p.x,.86*p.y+.18*sin(phase-a*2.),1.)
        +vec3(-t.y,t.x,0.)*(.50*(h.y-.5)+.56*(tilt-.5)+.23*b+.18*(scales-.5)));
    vec3 l=normalize(vec3(.74*sin(phase)-.23,.48*cos(phase)+.34,1.));
    vec3 d=reflect(-l,n);
    float sh=lightField(vec3(dot(d.xy,t),dot(d.xy,vec2(-t.y,t.x)),d.z));
    float ir=clamp(.5+.6*d.y+.5*(h.y-.5),0.,1.);
    vec3 c=mix(vec3(.004,.002,.017),mix(vec3(.014,.043,.40),vec3(.005,.41,.61),ir),smoothstep(.245,.28,core));
    c=mix(c,vec3(.006,.36,.30),smoothstep(.38,.45,e));
    c=mix(c,vec3(.014,.028,.026),smoothstep(.445,.47,e));
    c=mix(c,mix(vec3(.35,.093,.022),vec3(.75,.48,.16),ir),smoothstep(.458,.49,e));
    c=mix(c,vec3(.13,.093,.018),smoothstep(.57,.61,e));
    c=mix(c,mix(vec3(.11,.24,.027),vec3(.012,.32,.16),ir),smoothstep(.60,.65,e));
    c=mix(c,vec3(.006,.075,.072),smoothstep(.74,.83,e));
    c=mix(c,mix(vec3(.021,.22,.15),vec3(.38,.22,.039),pow(h.x,4.)),fringe);
    float groove=exp(-120.*f*f);
    vec3 col=c*(.095+2.7*sh*sh)*(.48+.88*h.x)*(.34+.8*scales)*(.49+sheen);
    col+=vec3(.58,.89,.98)*pow(sh,5.)*groove*(.03+.62*sheen)*(.15+.85*smoothstep(.23,.38,core));
    col*=1.-.56*smoothstep(.45,1.,abs(b));
    float w= .13+ .22*fringe+.06/max(.3,radius);
    float mask=1.-smoothstep(width-w*.5,width+w*.5,abs(f));
    mask*=1.-smoothstep(1.22,1.25,a-.32*h.y+.22*q);
    mask*=1.-smoothstep(1.23,1.33,q+.13*h.x);
    bg=mix(bg,vec3(.002,.009,.012),.94*(1.-smoothstep(.7,.98,e)));
    col=mix(vec3(.002,.003,.012),col,.09+.91*smoothstep(.016,.116,radius));
    bg=mix(bg,col,mask);
    float stem=.023*max(.0,-x+.07);
    float z=p.y/max(.001,stem);
    float fade=smoothstep(-.04,.18,-x);
    bg*=1.-.82*fade*exp(-.55*(z+1.)*(z+1.));
    vec3 shaft=mix(vec3(.13,.056,.017),vec3(.82,.59,.26),smoothstep(-.94,.42,z));
    shaft*=.51+.47*valueNoise(vec2(7.*p.x,z*6.))+.48*exp(-48.*(z-.51)*(z-.51));
    return mix(bg,shaft,fade*(1.-smoothstep(stem,stem+.003,y)));
}
// Sessile droplets. A spherical segment magnifies the underlying vane.
// Coordinates normalized to footprint radius, with +y facing the key.
vec3 dew(vec3 base,vec2 p,vec2 center,float size,float phase,vec3 bg){
    vec2 z=(p-center)/size;
    float r=length(z);
    if(r>1.95) return base;
    vec2 lightXY=vec2(.74*sin(phase)-.23,.48*cos(phase)+.34);
    vec2 key=normalize(lightXY);
    vec2 k=vec2(dot(z,vec2(key.y,-key.x)),dot(z,key));
    float shadow=length((k+vec2(0.,.35))*vec2(1.,.87));
    base*=.25+.75*smoothstep(.89,1.31,shadow);
    float edge=.003/size;
    if(r>1.+edge) return base;
    float nz=sqrt(max(0.,1.-r*r));
    vec3 lens=plumage(center+z*size*(.62-.30*nz),phase,bg);
    float caustic=exp(-8.*k.x*k.x-52.*(k.y+.63)*(k.y+.63));
    lens=lens*(.38+4.*caustic)+vec3(.035,.124,.142)*caustic;
    lens+=vec3(.36,.62,.76)*pow(1.-nz,3.)*(.55+.44*k.y);
    vec2 h=(k-vec2(-.04,.52*length(lightXY)))*vec2(5.,9.);
    lens+=vec3(4.,3.8,3.4)*exp(-dot(h,h));
    lens+=vec3(.55,.74,.8)*exp(-200.*pow(abs(length(k)-.84),2.))*smoothstep(.3,.91,-k.y);
    return mix(lens,base,smoothstep(1.-edge,1.+edge,r));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float phase=6.2831853*fract(iTime/3.);
    vec3 col=vec3(0.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=train(uv,phase);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 v=uv+2.*((vec2(i,j)+.5)/float(AA)-.5)/iResolution.y;
        vec2 p=mat2(.89,-.456,.456,.89)*(v-vec2(.26,.08))*1.04;
        p.y+=.063*sin(phase-p.x)+.075*p.x*p.x+.018*sin(6.*p.x+3.*p.y);
        p.x+=.035*sin(phase+.7)*p.y;
        vec3 c=plumage(p,phase,bg);
        c=dew(c,p,vec2(-.405,.26),.078,phase,bg);
        c=dew(c,p,vec2(-.52,.285),.024,phase,bg);
        c=dew(c,p,vec2(-.45,.37),.014,phase,bg);
        c=dew(c,p,vec2(.315,-.29),.036,phase,bg);
        c=mix(c,vec3(dot(c,vec3(.23,.69,.08))),.061);
        col+=tonemapAgXPunchy(c*2.15/(1.+.36*dot(v,v)));
    }
    fragColor=vec4(linearToSrgb(col/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
