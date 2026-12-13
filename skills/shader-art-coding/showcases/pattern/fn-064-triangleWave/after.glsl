// First light | train feather, after rain
// @render time=0.35
const float tilt=1.12;
const float density=77.;
float bell(float x){return exp(-x*x);}
vec3 garden(vec2 p,float t){
    vec2 q=p+vec2(.035*sin(t),0.);
    float sun=bell(length((q-vec2(1.42,.91))*vec2(.82,.85)));
    float leaf=valueNoise(q*vec2(3.,1.))+ .4*valueNoise(q*vec2(8.,3.));
    vec3 c=vec3(.002,.009,.014)+vec3(.013,.068,.067)*leaf*leaf
           +sun*vec3(.39,.23,.105)*leaf;
    for(int i=0;i<68;i++){
        vec2 id=vec2(i,29);
        vec2 v=q-(hash22(id)-.5)*vec2(4.,2.5);
        v+=.018*sin(t+id);
        float r=.026+.17*hash12(id+4.);
        float d=length(v)/r;
        float iris=(1.-smoothstep(.65,1.29,d))*(.65+.4*bell((d-.84)/.2));
        c+=(vec3(.08,.17,.135)+vec3(1.7,.91,.34)*sun)*iris*pow(hash12(id+7.),4.);
    }
    return c;
}
// Invert a family of fanning rays. Parameter b is the distance
// below the crown at which a barb leaves the shaft.
vec3 plume(vec2 p,float t,vec3 bg,float px){
    float y=p.y;
    float x=abs(p.x);
    float s=sign(p.x);
    float z=y+.64-.87*x*x;
    // Loose ends deflect farther than the interlocked vane.
    float freeEnd=smoothstep(.52,1.2,length(p));
    x*=1.+freeEnd*(.051*sin(8.*y+t+s)+.029*sin(17.*y+2.*t));
    float disc=sqrt(z*z+3.1*x+.0001);
    float b=.5*(disc-z);
    float phase=b*density+.43*valueNoise(p*5.)+.17*sin(37.*b+s*2.+y*5.);
    float id=floor(phase);
    vec2 seed=hash22(vec2(id,s));
    float a=fract(phase)-.5;
    float w=clamp(px*density*length(vec2((.775+1.28*x*b),b))/disc,.001,2.);
    float R=length(vec2(x/.76,(y-.07)/.83));
    float edge=R+.08*valueNoise(p*6.)+.24*smoothstep(.78,.99,x+.4*abs(y));
    float end=1.02+.205*seed.x+.061*sin(id*.55);
    float lace=smoothstep(.72,1.12,edge);
    float fade=1.-smoothstep(end-.15,end,edge);
    float width=(.5-.37*lace)*fade;
    float cover=clamp((width-abs(a))/w+.5,0.,1.)*min(1.,2.*width/w);
    // Filter the spine and the oblique rows of hooked barbules independently.
    float along=(y+.65+x*.45)*206.+seed.x*5.+2.5*valueNoise(vec2(id,y*8.));
    vec2 uv=vec2(a*2.+.5,along-abs(a)*1.52);
    vec2 fw=vec2(w*2.,px*226.+w*1.75);
    vec2 coat=.5+.5*(triangleWave(uv+.5*fw)-triangleWave(uv-.5*fw))/fw;
    float fleck=valueNoise(vec2(id*9.+s,along*.33));
    float ripple=valueNoise(vec2(phase*.23,y*8.));
    float lean=sin(t+.8*y);
    float radius=length(vec2(p.x*1.14,y-.10))+.037*(seed.y-.5)+.045*(ripple-.5)+.014*(fleck-.5);
    float pupil=length(vec2(p.x*1.05,y-.065-.13*bell(x/.078)))+.03*(seed.x-.5);
    float glint=p.x+.28*y+.11*(ripple-.5)-.245*lean;
    float shine=bell(glint/.24);
    vec3 c=mix(vec3(.005,.004,.023),vec3(.017,.058,.32),smoothstep(.173,.204,pupil));
    c=mix(c,vec3(.008,.47,.69),smoothstep(.275,.335,radius));
    c=mix(c,vec3(.012,.18,.125),smoothstep(.385,.424,radius));
    c=mix(c,vec3(.58,.242,.048),smoothstep(.421,.45,radius));
    c=mix(c,vec3(.18,.045,.011),smoothstep(.49,.57,radius));
    c=mix(c,vec3(.105,.34,.052),smoothstep(.54,.602,radius));
    c=mix(c,vec3(.008,.14,.086),smoothstep(.6,.75,radius));
    c=mix(c,vec3(.31,.22,.042),smoothstep(.86,1.19,radius));
    c=mix(c,c.gbr, .14*(1.-shine)*smoothstep(.25,.38,radius));
    float light=.26+1.65*shine+.53*bell((glint+.64)/.19);
    c*=light*(.42+.89*seed.y+.5*fleck)*(.46+.4*coat.y+.56*coat.x);
    float ridge=bell((a+.08)/(.076+w*.34))*.076/(.076+w*.34);
    c*=.39+.61*bell(a/.36);
    c+=vec3(.95,.82,.51)*ridge*(.009+.26*shine*seed.y+.68*lace)*(.12+.88*smoothstep(.17,.31,pupil))*(.28+fleck);
    c=mix(vec3(.002,.005,.008),c,cover);
    c=mix(c,bg,lace*(1.-cover));
    float shaft=.023*(1.-smoothstep(-1.5,-.38,y));
    c*=1.-.69*bell((p.x-.009)/(.009+shaft))*smoothstep(.0,.008,shaft);
    return mix(c,vec3(.64,.32,.086)*(.19+bell((p.x+.003)/.006)),(1.-smoothstep(shaft-px,shaft+px,x))*(1.-smoothstep(-.72,-.44,y)));
}
// Stray barbs fan from the basal quill. Solve y=root+k*x+c*x*x
// in a sheared coordinate frame and apply a lag to the tips.
vec3 fringe(vec3 bg,vec2 p,float t,float px){
    float x=abs(p.x);
    float side=sign(p.x);
    float u=p.y-.52*x-1.43*x*x;
    u+=x*(.08*sin(t+side+4.*p.y)+.026*cos(10.*p.y+side+t));
    float k=23.*u+.54*valueNoise(vec2(12.*u,3.*x+side))
            +.34*sin(24.*u+side+5.*x)+.13*sin(12.*x+side+t);
    float index=floor(k);
    vec2 h=hash22(vec2(index,side+12.));
    float stop=.67+.31*h.x+.11*sin(2.*index);
    float taper=1.-smoothstep(stop-.36,stop,x);
    float gap=abs(fract(k)-.5);
    float w=23.*px*length(vec2(1.,.52+2.86*x));
    float r=(.025+.12*h.y)*taper;
    r*=1.-smoothstep(.79,.94,x+.45*abs(p.y));
    float cover=clamp((r-gap)/w+.5,0.,1.)*min(1.,2.*r/w);
    float spark=bell((p.y+.26*sin(t+side)+.48)/.35);
    vec3 c=mix(vec3(.017,.085,.061),vec3(.49,.34,.075),spark*h.y*h.y);
    c*=.43+valueNoise(vec2(index,x*50.))+.52*bell(gap/.036);
    return mix(bg,c,cover*smoothstep(.74,.93,-u)*(1.-smoothstep(1.46,1.7,-u)));
}
// Spherical water cap. Refract the local vane, reflect a broad
// skylight and a small sun, attenuate the footprint and focus a crescent.
vec3 dew(vec3 base,vec3 bg,vec2 p,vec2 center,float r,float t,float px){
    vec2 q=(p-center)/r;
    float d=length(q);
    float aa=px/r;
    if(d>1.85)return base;
    vec2 key=normalize(vec2(-.23+.08*sin(t),.92));
    base*=1.-.83*bell(length(q+.31*key)/.88);
    base+=vec3(1.,.75,.31)*bell((length(q+.29*key)-.87)/.092)*smoothstep(.45,1.,-dot(q,key));
    if(d>1.+aa)return base;
    float z=sqrt(max(.0,1.-dot(q,q)));
    vec3 n=vec3(q,z);
    vec3 light=normalize(vec3(key, .46));
    vec3 ref=reflect(vec3(0.,0.,-1.),n);
    vec3 ray=refract(vec3(0.,0.,-1.),n,.7519);
    vec2 hit=q+ray.xy*(.53+z)/max(.01,-ray.z);
    vec3 under=plume(center+hit*r,t,bg,px);
    float fres=.021+.979*pow(1.-z,5.);
    vec3 sky=mix(vec3(.014,.04,.054),vec3(.94,1.3,1.5),smoothstep(.12,.54,dot(ref.xy,key)));
    vec3 cap=under*(.17+.54*z)+vec3(.19,.51,.42)*bell(length(q+.59*key)/.32);
    cap=mix(cap,sky,fres)+vec3(.95,.91,.82)*(.25*bell(length(ref-light)/.46)+6.*bell(length(ref-light)/.17));
    return mix(base,cap,1.-smoothstep(1.-aa,1.+aa,d));
}
vec3 scene(vec2 uv,float t,float px){
    float angle=tilt+.042*sin(t);
    vec2 p=mat2(cos(angle),sin(angle),-sin(angle),cos(angle))*(uv-vec2(.03+.05*sin(t),-.018));
    p.x+=.055*p.y*p.y+.018*sin(t+3.*p.y);
    vec3 bg=fringe(garden(uv,t),p,t,px);
    vec3 c=plume(p,t,bg,px);
    c=dew(c,bg,p,vec2(.293,-.197),.096,t,px);
    c=dew(c,bg,p,vec2(.406,-.121),.025,t,px);
    c=dew(c,bg,p,vec2(-.411,.266),.042,t,px);
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=2./iResolution.y;
    float t=6.2831853*fract(iTime/3.);
    vec3 col=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 jitter=vec2(i%2,i/2)*.5-.25;
        vec2 uv=(2.*(fragCoord+jitter)-iResolution.xy)/iResolution.y;
        col+=tonemapACES(1.32*scene(uv,t,px*.5))*.25;
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
