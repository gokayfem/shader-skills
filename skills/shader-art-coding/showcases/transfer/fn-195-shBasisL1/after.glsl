// Strandline — Pecten, last wash
// @render time=0.12
#define DEBUG_MODE 0
const float tilt=.76;
const mat2 localFrame=mat2(.8,-.6,.6,.8);
float t,px;
vec3 lamp,eye;
float squareS(float a){return a*a;}
float gaussS(float a){return exp(-a*a);}
float softPos(float x){return .5*(x+sqrt(x*x+.004));}
float cosineTransfer(vec3 n,vec3 l){
    vec4 w=shBasisL1(n)*vec4(3.14159265,vec3(2.0943951));
    return dot(w,shBasisL1(l));
}
vec3 lighting(vec3 n,float vis){
    float sun=softPos(cosineTransfer(n,lamp));
    float sky=softPos(cosineTransfer(n,normalize(vec3(-.2,.25,1.))));
    return vec3(3.2,2.22,1.44)*sun*vis+vec3(.30,.47,.69)*sky+.047;
}
vec2 shellSpace(vec2 p){return localFrame*p+vec2(1.08,.0);}
float az(vec2 q){return atan(q.y,max(.0001,q.x+.055));}
// Height, signed clearance inside outline, fractional age, primary rib.
vec4 shell(vec2 p){
    vec2 q=shellSpace(p);
    float a=az(q), r=length(q+vec2(.055,0));
    float b=abs(a);
    float span=2.12*cos(.966*a)+.029*sin(5.*a);
    float u=r/span;
    float phi=49.*a+.86*sin(6.*a)+.24*sin(17.*a)+.88*u*sin(4.*a)+.27*sin(3.*u+19.*a);
    float rib=.5+.5*cos(phi);
    float flute=rib*(.75+.25*rib);
    float tip=span-r+.047*(flute-.47)+.006*sin(163.*a);
    float side=(1.12+.048*sin(5.*r)+.026*sin(3.*a)-b)*r;
    float fan=min(min(tip,side),q.x+.01);
    // Unequal auricles, eroded notches and a rounded beak
    float v=abs(q.y), reach=.53+.064*tanh(11.*q.y);
    float back=q.x+.027-.22*v*v+.015*cos(13.*q.y);
    float ear=min(back,.337-q.x-.21*v+.043*sin(11.*q.y));
    ear=min(ear,reach-v-.61*abs(q.x-.11));
    float margin=max(max(fan,ear),.114-length(q-vec2(.037,.0)));
    float crown=.413*pow(max(0.,1.-squareS(min(1.,u))),.83)
              *smoothstep(-.33,.72,r)*smoothstep(-.06,.58,side);
    float ribs=(.072+.015*sin(27.*a))*flute*smoothstep(.08,1.04,r)*smoothstep(-.01,.21,side);
    float wing=(.052+.005*sin(78.*q.x+4.*sin(4.*q.y)))*smoothstep(-.02,.075,ear);
    float hump=.123*exp(-14.*q.x*q.x-58.*q.y*q.y);
    float h=max(hump+wing,crown+ribs);
    h=.024+.014*cos(q.y*7.+q.x*5.)+h*smoothstep(-.028,.068,margin);
    return vec4(h,margin,u,rib);
}
// Intersect an orthographic ray with relief and the thin outer wall.
vec2 rayXY(vec2 base,float z){return base+vec2(0,tilt*z);}
float castShell(vec2 base){
    if(abs(base.x)>1.36||base.y>1.21||base.y< -1.81)return 0.;
    float high=.55;
    for(int i=1;i<=48;i++){
        float low=.55*(1.-float(i)/48.);
        vec4 s=shell(rayXY(base,low));
        if(min(s.x-low,s.y)>=0.){
            for(int j=0;j<8;j++){
                float z=.5*(low+high);
                vec4 m=shell(rayXY(base,z));
                if(min(m.x-z,m.y)>0.)low=z;else high=z;
            }
            return low;
        }
        high=low;
    }
    return 0.;
}
float visibility(vec2 p,float z){
    float occ=0.;
    for(int i=1;i<=24;i++){
        float d=.009*float(i)+.0021*float(i*i);
        vec4 h=shell(p+d*lamp.xy);
        float w=.002+d*.115;
        occ=max(occ,smoothstep(-w,w,min(h.y,h.x-z-d*lamp.z-.006)));
    }
    return 1.-occ;
}
float age(vec2 q,vec4 s){
    float a=az(q);
    float band=s.z-.017*s.w*smoothstep(.13,.92,s.z)+.004*sin(27.*a+9.*s.z);
    return mix(.5*length(q),band,smoothstep(.02,.21,q.x-.42*abs(q.y)));
}
float surface(vec2 p){
    vec4 s=shell(p);
    vec2 q=shellSpace(p);
    float u=age(q,s),a=az(q);
    float fine=smoothstep(30.*px,104.*px,length(q))*smoothstep(.1,.39,q.x);
    float ring=296.*u+2.*sin(42.*u)+.43*sin(31.*a)+1.2*valueNoise(31.*p);
    return s.x+min(s.y,0.)*3.+.00145*sin(ring)+.00135*valueNoise(126.*p)+.0018*valueNoise(vec2(91.*u,1.))
        +fine*(.0017*sin(209.*a+sin(43.*a)+4.*u)+.0009*sin(353.*a+10.*u));
}
vec3 calcium(vec2 p,float z,vec4 s,float vis){
    vec2 e=vec2(max(.0017,.47*px),0);
    vec3 n=normalize(vec3(surface(p-e)-surface(p+e),surface(p-e.yx)-surface(p+e.yx),2.*e.x));
    vec2 q=shellSpace(p);
    float a=az(q),u=age(q,s);
    float patina=fbm(p*19.,3);
    float g=u+.009*patina;
    float fleck=valueNoise(vec2(37.*a,48.*g));
    float stain=.29*sin(23.*g+.7*sin(8.*a))+.2*sin(48.*g)+.58*valueNoise(vec2(7.*a,13.*g))+.26*fleck;
    float pigment=smoothstep(.26,.64,stain+.24*patina-.41*smoothstep(.83,.99,u));
    vec3 base=mix(vec3(.82,.53,.31),vec3(.36,.047,.012),pigment);
    base=mix(vec3(.34,.133,.065),base,smoothstep(.01,.31,q.x-.35*abs(q.y)));
    base*=.55+.34*valueNoise(vec2(g*119.,.7))+.28*patina+.18*fleck+.095*sin(292.*u+sin(57.*u)+valueNoise(p*43.))+.081*sin(226.*a+4.*u)*smoothstep(.4,1.,q.x);
    base*=.83+.27*valueNoise(127.*p)+.10*valueNoise(60.*p);
    float nh=max(0.,dot(n,normalize(lamp+eye)));
    vec3 c=base*lighting(n,vis);
    c+=vis*vec3(1.,.87,.75)*(.19*pow(nh,22.)+.84*pow(nh,89.));
    c+=vec3(.05,.1,.15)*pow(1.-clamp(dot(n,eye),0.,1.),3.);
    if(DEBUG_MODE==2)return .5+.5*n;
    if(DEBUG_MODE==6)return vec3(softPos(cosineTransfer(n,lamp)));
    return c;
}
vec3 beach(vec2 p,float vis,float margin,float wet){
    float g=fbm(5.*p,4);
    float grit=valueNoise(99.*p);
    vec3 n=normalize(vec3(.27*valueNoiseD(66.*p).yz,1.));
    vec3 base=mix(vec3(.016,.023,.033),vec3(.159,.124,.084),clamp(.39+g*.45+.43*(grit-.5),0.,1.));
    vec3 c=base*lighting(n,vis)*(1.-.45*wet);
    c+=wet*vec3(.06,.103,.15)*(.44+.33*g);
    for(int i=0;i<3;i++){
        float k=float(i);
        vec2 q=p*(10.+k*k*12.)+17.*k;
        vec2 id=floor(q);
        vec2 r=hash22(id);
        vec2 l=fract(q)-.5+.4*(r-.5);
        l.y*=1.45;
        float d=length(l);
        float rad=.068+.202*hash12(id+4.);
        if(r.y<.1+.24*k){
            vec3 sn=normalize(vec3(l/rad,sqrt(max(.001,1.-squareS(d/rad)))));
            c*=.66+.34*smoothstep(.66,1.55,length(l+.36*rad*lamp.xy)/rad);
            vec3 pebble=mix(vec3(.032,.029,.025),vec3(.27,.205,.154),r.x*r.x);
            c=mix(c,pebble*lighting(sn,vis),1.-smoothstep(.61,1.16,d/rad));
        }
    }
    return c*(.64+.36*smoothstep(0.,.034,-margin));
}
float tide(vec2 p){
    return p.x+.52*p.y-.99+.55*cos(t)+.135*fbm(p*3.+.32*sin(t),3);
}
vec3 scene(vec2 uv){
    vec2 base=uv*vec2(.92,1.34)+vec2(.116,-.08);
    float z=castShell(base);
    vec2 p=rayXY(base,z);
    vec4 s=shell(p);
    float vis=visibility(p,z);
    float front=tide(p);
    float wet=smoothstep(-.47,.1,front+.64*(1.-cos(t))+.15*sin(t));
    vec3 c;
    if(z>0.)c=calcium(p,z,s,vis);
    else c=beach(p,vis,s.y,wet);
    // The wave covers the low rim first. Surface ripples travel with the swash.
    if(DEBUG_MODE!=0)return z>0.?c:vec3(.035);
    vec2 waterXY=rayXY(base,.104*smoothstep(-.03,.59,tide(base)));
    vec2 drift=waterXY+vec2(.47*cos(t),.19*cos(t)+.09*sin(t));
    vec3 chop=simplexNoiseD(2.47*drift+vec2(.21*sin(t),.21*cos(t)));
    chop.yz*=.38;
    vec3 ripple=simplexNoiseD(7.4*drift+.24*chop.x);
    ripple.yz*=.38;
    float depth=(.104+.029*chop.x+.008*ripple.x)*smoothstep(-.03,.59,front)-z;
    float edge=min(front,depth*4.);
    float film=smoothstep(-.009,.017,edge);
    vec2 slope=.144*chop.yz+.065*ripple.yz+.028*gradientNoiseD(43.*drift).yz;
    slope+=.21*gaussS(edge/.042)*vec2(1.,.52);
    vec3 wn=normalize(vec3(-slope,1.));
    float glint=pow(max(0.,dot(wn,normalize(lamp+eye))),163.);
    float bounce=smoothstep(.31,.92,reflect(-eye,wn).z);
    vec3 water=c*vec3(.46,.71,.75)+mix(vec3(.24,.42,.49),vec3(.008,.068,.08),bounce)+vis*glint*2.3;
    float glaze=wet*(1.-film)*smoothstep(-.14,.08,front+.18*(1.-cos(t))-z*3.);
    c+=glaze*(vec3(.022,.052,.075)*(1.-bounce)+.46*glint*vis);
    c=mix(c,water,film);
    c+=vec3(.34,.46,.52)*gaussS(edge/.01)*smoothstep(-.009,.04,front);
    if(edge>-.024&&edge<.25){
        for(int j=0;j<2;j++){
            vec2 cell=drift*(18.+float(j)*17.);
            vec2 id=floor(cell),h=hash22(id);
            vec2 q=fract(cell)-.5+.48*(h-.5);
            float rad=.057+.18*hash12(id+7.);
            float mask=film*(1.-smoothstep(.025,.24,edge))*smoothstep(.07,.44,chop.x+.25*h.x+.06);
            c+=mask*(vec3(.48,.63,.72)*gaussS((length(q)-rad)/.063)+vec3(1.4)*gaussS(length(q-lamp.xy*rad*.73)/.082));
        }
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    t=6.2831853*fract(iTime/3.);
    lamp=normalize(vec3(-1.14*cos(t),.72+.21*sin(t),.74+.31*sin(t)));
    eye=normalize(vec3(0,-tilt,1));
    px=1.84/iResolution.y;
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        vec3 sampleColor=scene(uv);
        c+=.25*(DEBUG_MODE==0?tonemapAgX(1.13*sampleColor*exp(-.22*dot(uv,uv))):sampleColor);
    }
    fragColor=vec4(linearToSrgb(c),1.);
}
