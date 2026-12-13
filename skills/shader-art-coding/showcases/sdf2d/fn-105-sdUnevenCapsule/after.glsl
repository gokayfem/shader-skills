// FIRST LIGHT / Drosera — single pass, no textures
// @render time=1.2
const float breeze=.114;
const float exposure=1.03;
float phase,px;
float maskD(float d,float w){return 1.-smoothstep(-w,w,d);}
float sq(float x){return x*x;}
float bell(vec2 v){return exp(-dot(v,v));}

// Distant pools of light seen through reeds
vec3 wetland(vec2 p){
    float f=valueNoise(p*1.43+2.)+.38*valueNoise(p*3.6);
    float sun=bell((p-vec2(-1.12,.92))*vec2(.78,.93));
    vec3 c=mix(vec3(.002,.005,.009),vec3(.028,.126,.106),f*f);
    c+=sun*vec3(.46,.26,.064)*(.08+f)*f;
    for(int i=0;i<65;i++){
        vec2 s=hash22(vec2(i,8));
        vec2 q=p-(s-.5)*vec2(4.2,2.7);
        float r=.025+.205*hash11(float(i));
        float d=length(q)-r;
        float b=.015+.32*r;
        c+=mix(vec3(.055,.17,.18),vec3(1.5,.85,.34),sun)*sq(s.y+.14)*(.04+.68*hash11(float(i+80)))*(maskD(d,b)+.17*exp(-sq(d/b)));
    }
    for(int j=0;j<22;j++){
        vec2 pos=hash22(vec2(j,72));
        float rad=.02+.082*pos.y;
        float d=length(p-vec2(-1.8,-.8)-pos*vec2(2.48,1.9))-rad;
        c+=vec3(.81,.55,.16)*maskD(d,.016+.34*rad)*sq(pos.y)*sq(hash11(float(j+11)));
    }
    return c*(.18+.94*sun+.27*f);
}
// Blurred second plane of tentacles
void haze(inout vec3 c,vec2 p,float j){
    vec2 s=hash22(vec2(j,43));
    float w=.045+.125*s.x;
    vec2 q=p-vec2(.34*j+.16*s.x,1.64*s.y-.85);
    q.x-=.11*j*q.y+.08*sin(phase-.7*j+q.y);
    float r=.05+.11*s.y;
    float d=sdUnevenCapsule(q+vec2(0,2),.056,.012,2.);
    c=mix(c,vec3(.24,.032,.012),.033/w*maskD(d,w));
    float l=length(q);
    c=mix(c,vec3(.36,.035,.01),maskD(l-r*.6,w)*.69);
    c+=vec3(1.2,.67,.32)*bell((q+vec2(.45,-.56)*r)/w)*.066/w;
    c+=vec3(.23,.34,.3)*exp(-sq((l-r)/w))*.044/w;
}

// Transmission through the curved air/mucilage interfaces
vec3 bead(vec2 v,vec2 center,vec2 axis,float seed,float aa){
    float z=sqrt(max(.0001,1.-dot(v,v)));
    vec3 n=normalize(vec3(v,z));
    vec3 ray=refract(vec3(0,0,-1),n,1./1.34);
    vec3 exitP=n-2.*dot(n,ray)*ray;
    vec3 transmitted=refract(ray,-exitP,1.34);
    vec3 reflected=reflect(vec3(0,0,-1),n);
    vec2 view=transmitted.xy+.14*center;
    // Dark reed silhouettes seen through the far surface.
    float sky=smoothstep(-.13,.13,view.y+.09+.09*sin(17.*view.x+seed));
    vec3 c=mix(vec3(.002,.011,.012),vec3(.28,.55,.56),sky);
    c*=.12+valueNoise(8.*view+center)+.42*valueNoise(view*21.);
    c+=vec3(4.,2.1,.7)*bell((view-vec2(-.48,.48)) * vec2(3.,4.));
    float reed=view.x+.32*view.y+.047*sin(view.y*9.+seed);
    c*=.37+.63*smoothstep(.016,.14,abs(reed-.57*cos(seed)));
    c+=vec3(5.,3.,1.)*bell((view-vec2(-.53,.49))*18.);
    c*=.27+.73*smoothstep(-.98,-.44,transmitted.z);

    // Gland at the central plane. The stalk continues inside the lens.
    vec2 u=v-ray.xy*z/ray.z;
    vec2 g=vec2(dot(u,vec2(axis.y,-axis.x)),dot(u,axis));
    g.y+=.43+.042*cos(seed);
    g.x*=1.+.22*sin(seed*2.4);
    g.x+=.052*sin(seed*3.)*g.y;
    float cells=valueNoise(g*19.+seed);
    float gland=sdUnevenCapsule(g,.134,.267,.47)+.037*(cells-.5);
    float neck=sdUnevenCapsule(g+vec2(0,.58),.068,.083,.61);
    float d=min(neck,gland);
    float edge=exp(10.*min(0.,d));
    float scatter=.15+.85*smoothstep(-.25,.24,-g.x+.22*g.y);
    vec3 red=mix(vec3(.012,.0003,.002),vec3(1.96,.066,.004),edge*scatter);
    if(d<aa){
        // Domed secretory cells on the pigmented head
        vec3 papilla=voronoiBorder((g+.012*valueNoise(g*18.))*vec2(27.,23.)+seed,.89);
        float wall=smoothstep(.01,.16,papilla.x);
        float light=bell((papilla.yz-vec2(.16,-.22))*5.5);
        red*=.28+.68*(.48+.52*wall)*(.12+cells+.63*valueNoise(g*46.));
        red+=vec3(.35,.087,.035)*light*wall*(.21+scatter);
        red+=vec3(.187,.005,.001)*bell((g-vec2(-.09,.45))*5.)*wall;
    }
    red+=vec3(.58,.105,.015)*exp(-sq((d+.025)/.019))*scatter;
    c=mix(c,red,maskD(d,aa));
    float fres=.021+.979*pow(max(0.,1.-z),5.);
    vec3 env=vec3(.025,.076,.09)+vec3(.7,.99,1.1)*smoothstep(-.1,.5,reflected.y);
    env*=.13+valueNoise(reflected.xy*7.+center);
    vec2 a=reflected.xy-vec2(-.63,.58)+.076*center;
    a.y+=.066*sin(seed)*a.x;
    float front=smoothstep(-.2,.1,reflected.z);
    env+=vec3(280.,210.,133.)*front*(11.*bell(a/.053)+.58*bell(a/vec2(.13,.061))+.071*bell(a/.33));
    env+=vec3(31.,48.,57.)*bell((reflected.xy-vec2(.55,.47))*vec2(26,5))*front;
    env+=vec3(83.,88.,88.)*bell((a-vec2(.16,-.06))/.029)*front;
    env+=vec3(14.,23.,28.)*bell((a+vec2(-.28,-.17))*vec2(8.,42.))*front;
    env+=vec3(3.,3.4,3.7)*smoothstep(.7,.87,n.y)*exp(-sq((z-.21)/.085));
    c=mix(c,env,fres);
    c+=vec3(2.,1.2,.43)*exp(-sq((length(v)-.936)/.042))*bell((v-vec2(.62,-.71))*3.);
    return c;
}

void tentacle(inout vec3 c,vec2 p,vec2 tip,float r,float slope,float curve,float seed){
    float wave=phase-1.21*tip.x-.51*tip.y+.16*cos(seed);
    float sway=breeze*sin(wave);
    vec2 center=tip+vec2(sway,-slope*sway+.016*sin(2.*wave));
    float h=center.y+1.42;
    vec2 q=p-vec2(tip.x,-1.42);
    float t=clamp(q.y/h,0.,1.);
    // Use rest length for the root so it cannot slide as the tip rises.
    float dy=(t-1.)*(tip.y+1.42);
    q.x-=slope*dy+curve*sq(dy)+sway*t*t;
    float tilt=(slope+2.*curve*dy)*(tip.y+1.42)/h+2.*sway*t/h;
    q.x/=sqrt(1.+tilt*tilt);
    float a=.29*r,b=.078*r;
    float d=sdUnevenCapsule(q,a,b,h);
    if(d<px*2.){
        float u=clamp(q.x/mix(a,b,t),-1.,1.);
        float z=sqrt(max(.0,1.-u*u));
        vec2 st=vec2(asin(u)*3.,t*(tip.y+1.42)*25.)+seed;
        float cell=valueNoise(st*vec2(3.,1.6));
        vec3 tissue=voronoiBorder(st*vec2(2.1,.64),.95);
        float membrane=exp(-sq(tissue.x/.09));
        float fibre=valueNoise(st*vec2(6.,.24));
        float glint=exp(-sq((u+.55+.14*(cell-.5))/.135));
        vec3 base=mix(vec3(.31,.104,.008),vec3(.45,.004,.011),smoothstep(.0,.73,t));
        vec3 stem=base*(.12+.54*z+.84*max(0.,-u))*(.22+.87*cell+.6*fibre);
        stem*=.42+.81*sq(u)+.41*membrane;
        stem+=vec3(.52,.12,.03)*exp(-sq((u-.85)/.07))*(cell+.28);
        stem+=vec3(1.3,.56,.18)*(glint*(.24+.51*membrane)+pow(abs(u),5.)*.35);
        float separation=length(p-center)/r;
        stem*=.13+.87*smoothstep(.98,1.34,separation);
        stem+=vec3(1.7,.26,.025)*exp(-sq((separation-1.29)/.085))*sq(z);
        c=mix(c,stem,maskD(d,px*1.2));
    }
    vec2 axis=normalize(vec2((slope*(tip.y+1.42)+2.*sway)/h,1));
    vec2 v=(p-center)/r;
    v.x*=1.+.057*sin(seed)*v.y*clamp(1.-abs(v.y)*.5,0.,1.);
    v.y*=1.+.039*sin(2.*wave+seed)+.07*v.y*clamp(1.-abs(v.y)*.5,0.,1.);
    // A meniscus pulled down the stalk by adhesion
    float wet=bell(vec2(dot(v,vec2(axis.y,-axis.x))/.21,(dot(v,axis)+1.)/.34));
    v+=axis*(.114*wet);
    float l=length(v);
    if(l<1.+px/r)c=mix(c,bead(v,center,axis,seed,px/r),maskD((l-1.)*r,px));
}
vec3 photograph(vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    px=1.2/iResolution.y;
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=wetland(p);
    for(int i=-6;i<=6;i++) haze(c,p,float(i));
    tentacle(c,p,vec2(-1.39,-.23),.125,-.56,-.13,4.);
    tentacle(c,p,vec2(-.86,.43),.203,-.27,-.11,1.);
    tentacle(c,p,vec2(-.324,-.14),.147,-.14,.06,3.);
    tentacle(c,p,vec2(.327,.315),.392,.38,.125,2.);
    tentacle(c,p,vec2(1.196,-.137),.183,.6,.145,8.);
    // Off-axis sun scattered in the lens
    c+=vec3(.084,.035,.009)*bell((p-vec2(-1.56,1.12))*1.32);
    c*=exposure*(1.-.55*smoothstep(.55,2.2,length(p)));
    return tonemapAgXPunchy(c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(float(i%2),float(i/2))*.5-.25;
        sum+=photograph(fragCoord+offset);
    }
    fragColor=vec4(linearToSrgb(sum*.25)+ditherTPDF(fragCoord,0),1.);
}
