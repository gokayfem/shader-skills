// A break in the canopy • gecko macro
// @render time=1.03
const float REFLEX = 2.35; // positive, 1 = sinusoidal response
const float PIGMENT = 2.1;
const int AA = 2;
float bell(float x){return exp(-x*x);}

// Rounded, tightly packed granules. Exponential weights blend across folds.
vec3 granules(vec2 p){
    vec2 g=floor(p);
    vec3 sum=vec3(0.);
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 id=g+vec2(i,j);
        vec2 v=id+.16+.68*hash22(id)-p;
        float k=hash12(id+9.);
        float w=exp(-10.*dot(v,v));
        sum+=vec3(w,w*k,w*w);
    }
    return vec3(log(sum.x)/10.,sum.y/sum.x,sum.z/(sum.x*sum.x));
}
float socket(vec2 p){
    return length(p*vec2(.904,1.076))-.722+.026*fbm(p*4.,4)+.022*p.x;
}
float dermis(vec2 p,out vec3 cell){
    float d=socket(p);
    vec2 q=p+0.066*vec2(fbm(p*3.,3),fbm(p*3.+8.,3));
    vec3 scales=granules(q*vec2(11.,16.));
    float a=atan(p.y,p.x+.000001);
    // Circumferential row of narrow shields hugging the eye.
    float rib=cos(82.*a+3.*fbm(p*8.,3)+12.*d);
    float row=bell((d-.073)*18.);
    cell=mix(scales,vec3(-.19+.17*rib,valueNoise(p*24.),.74+.25*rib),row);
    float bump=cell.x*.019+.008*cell.z+.0016*valueNoise(p*94.)+.0009*valueNoise(p*171.);
    return bump+.085*bell((d-.117)*7.)+.012*bell((d-.024)*80.)
        -.014*bell((d-.157)*39.)+.022*fbm(q*5.,3);
}

// Interpolate from a scalloped slit to the outer iris ellipse.
// Invert this material map so fibres travel with the sphincter.
vec3 stroma(vec2 p,float shut,float d,float sun){
    vec2 axes=mix(vec2(.383,.518),vec2(.038,.482),shut);
    axes.x*=1.+shut*(.29*cos(24.*p.y)+.044*sin(49.*p.y));
    vec2 outer=vec2(.82,.7);
    float lo=0.,hi=1.;
    for(int i=0;i<13;i++){
        float f=(lo+hi)*.5;
        if(length(p/mix(axes,outer,f))>1.) lo=f;
        else hi=f;
    }
    float u=hi;
    vec2 dir=p/mix(axes,outer,u);
    dir=mix(dir,p/max(length(p),.0001),.26);
    float fold=fbm(dir*5.+u*2.,4);
    vec2 v=dir+.064*fold+.009*fbm(p*21.,3);
    float fibres=valueNoise(vec3(v*91.,u*6.));
    float lace=valueNoise(vec3(v*28.,u*4.));
    float grains=valueNoise(p*142.);
    float ring=u+.13*fold+.04*lace;
    float cracks=smoothstep(.52,.76,valueNoise(vec3(v*11.,u*4.))+.19*fold);
    float density=.46*lace+.36*fibres+.29*grains+.21*fold-.32*cracks
                  +.17*bell((ring-.16)*17.)-.19*bell((ring-.32)*21.);
    float pigment=gain(clamp(density,0.,1.),PIGMENT);
    vec3 gold=mix(vec3(.048,.012,.004),vec3(1.06,.419,.073),pigment*pigment);
    gold+=vec3(.35,.32,.19)*pigment*bell((ring-.63)*4.);
    gold*=.56+.62*sun-.47*p.y;
    vec2 ellipse=p/axes;
    float margin=(length(ellipse)-1.)*length(ellipse)/max(.0001,length(ellipse/axes));
    float edge=margin+.004*fbm(p*36.,3);
    float pupil=smoothstep(.0,.008,edge);
    float shade=smoothstep(.0,.12,-d)*(.12+.88*smoothstep(.0,.35,-d-.19*p.y));
    return vec3(.001,.0017,.0024)+gold*shade*pupil*(.24+.76*smoothstep(.0,.052,edge));
}
vec3 portrait(vec2 p,float t){
    float sun=.5-.5*cos(t+.48);
    float shut=gain(.5-.5*cos(t),REFLEX);
    vec2 gaze=vec2(.046*sin(t-.7),.017*cos(t));
    float d=socket(p);
    vec3 light=normalize(vec3(-.62,.76,.46));
    float shaft=smoothstep(-.23,.24,.93*sun-.47-.38*p.x+.13*p.y+.35*fbm(p*2.1+sin(t)*.15,3));
    vec3 c;
    if(d>0.){
        vec3 s,tmp;
        float h=dermis(p,s);
        vec2 dh=vec2(dermis(p+vec2(.003,0),tmp),dermis(p+vec2(0,.003),tmp))-h;
        vec3 n=normalize(vec3(-dh/.003+p*vec2(.42,.78),1.));
        float spots=fbm(p*2.7,5)+.53*(s.y-.5)+.08*sin(9.*p.y+4.*p.x);
        vec3 skin=mix(vec3(.006,.044,.041),vec3(.19,.38,.127),gain(clamp(.45+spots,0.,1.),PIGMENT));
        skin=mix(skin,vec3(.76,.42,.093),smoothstep(.35,.58,spots+.21*bell((d-.08)*12.)));
        float ao=(.23+.77*s.z)*smoothstep(-.005,.053,d)*(.99-.44*bell((d-.16)*34.));
        c=skin*(vec3(.12,.21,.29)+vec3(1.55,1.32,.85)*(.21+.94*shaft)*max(.0,dot(n,light)+.1))*ao;
        float spec=max(0.,dot(n,normalize(light+vec3(0,0,1))));
        c+=vec3(.67,.88,1.)*(.051*pow(spec,9.)+.36*pow(spec,63.))*ao*(.37+shaft);
    }else{
        vec2 q=p-gaze;
        c=stroma(q,shut,d,sun)*(.43+.74*shaft);
        vec2 xy=(p-.24*gaze)*vec2(.971,1.1);
        vec3 normal=vec3(xy,sqrt(max(.001,1.-dot(xy,xy))));
        vec3 ray=reflect(vec3(0,0,-1),normal);
        vec2 env=ray.xy+.1*ray.z;
        float sky=smoothstep(.22,.68,env.y+.55*fbm(env*4.,4));
        float leaves=smoothstep(-.19,.13,fbm(env*8.+.064*sin(t),5)+.12);
        float limb=smoothstep(.013,.042,abs(env.x+.27-.6*env.y+.05*fbm(env*6.,3)));
        float glint=length((ray-light)*vec3(1.,1.6,1.));
        float fres=.043+.76*pow(1.-normal.z,3.);
        c+=fres*sky*limb*leaves*(vec3(0.84,1.58,2.36)+vec3(180.,160.,125.)*bell(glint*14.)*(.18+shaft));
        c+=vec3(.16,.23,.28)*bell(glint*3.)*shaft;
        c*=smoothstep(.0,.039,-d);
        // A thin meniscus catches separate fragments of sky.
        float wet=valueNoise(p*33.)*valueNoise(p*11.);
        c+=vec3(.55,.73,.81)*bell((d+.009+.004*wet)*324.)
            *max(.0,dot(normal,-light))*(.07+2.9*wet*wet);
        c+=vec3(.14,.062,.017)*bell((d+.058)*38.)*max(0.,-p.y)*sun;
    }
    return c*exp(-.38*dot(p,p));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0.);
    for(int j=0;j<AA;j++) for(int i=0;i<AA;i++){
        vec2 px=fragCoord+(vec2(i,j)+.5)/float(AA)-.5;
        vec2 p=(2.*px-iResolution.xy)/iResolution.y;
        p=mat2(.981,.194,-.194,.981)*(p-vec2(-.14,.034));
        col+=tonemapAgX(1.65*portrait(p,6.2831853*fract(iTime/3.)));
    }
    fragColor=vec4(linearToSrgb(col/float(AA*AA)),1.);
}
