// Transparent sea gooseberry study. Two visible interfaces and eight longitudinal ciliary rows.
// @render time=2.5
// @variant DEBUG_MODE=3
#define DEBUG_MODE 0 // 3 front and back rows and optical thickness
// Semi-axes before the gentle swim deformation. Keep positive.
const vec3 RADII=vec3(0.56,0.77,0.50);
const float KEY_LIGHT=1.0;
const float BEAT_SPEED=2.6; // radians per second
const float PLATES=32.0; // periods from pole to pole, before tapering

// A blackwater macro portrait. All lengths below are in half-frame heights.
float bell(float x){ return exp(-x*x); }
float thread(float x,float r,float px){
    return (1.0-smoothstep(max(0.0,r-px*.5),r+px*.5,abs(x)))*min(1.0,2.0*r/px);
}

// Backscatter in a slanting column of light. Each layer has its own
// circle of confusion. Keep every kernel inside its cell through drift.
vec3 waterField(vec2 p){
    float beam=p.x-.51*p.y+.1*sin(.23*iTime+p.y);
    float r=gradientNoise(vec2(3.6*beam,.51*p.y+.07*iTime));
    float l=exp(.92*(p.y-1.0))*bell((beam-.68)*.72);
    float caustic=gradientNoise(vec2(12.0*beam,.67*p.y+.057*iTime));
    vec3 c=vec3(.0008,.002,.008)+vec3(.008,.103,.141)*l*(1.0+.88*r+.24*caustic);
    c+=vec3(.018,.037,.064)*bell((p.x+1.62)*2.5)*bell((p.y-.71)*1.5);
    for(int i=0;i<6;i++){
        float z=float(i);
        vec2 q=p*(1.03+z*z*.52)+vec2(-.092*iTime,13.3*z+.047*iTime);
        vec3 h=hash32(floor(q));
        vec2 dp=fract(q)-.5-(h.xy-.5)*.51;
        float radius=(.032+.151*h.y)/(1.0+.22*z);
        float d=length(dp)/radius;
        float disk=1.0-smoothstep(.25,1.21,d)+.22*bell((d-.79)*6.0);
        c+=mix(vec3(.22,.76,1),vec3(1,.75,.41),h.x*h.x)
           *smoothstep(.61+.06*z,.99,h.z)*disk*(.024+.028*z)*(.5+3.0*l);
    }
    return c;
}

// +Y is oral. Both sheaths lie in the Z=0 plane. The bulb, stem and
// exposed tentacle share one continuous centreline in that plane.
float cable(float y,float side){
    float s=max(0.0,-y-.56);
    float delay=4.5*s-.93*iTime+side;
    float bend=smoothstep(0.0,.53,s);
    float start=.203+.088*smoothstep(.14,.60,-y)-.044*smoothstep(.04,.25,y);
    return side*(start+.085*bend+.046*s*sin(delay)+.038*s*sin(7.5*s-.65*iTime)-.135*s*s)
         +bend*(.082*sin(4.9*s-.68*iTime)+.032*sin(9.2*s-.87*iTime)-.366*s);
}
vec3 tentacles(vec2 p,float px){
    vec3 c=vec3(0);
    float s=-p.y-.56;
    if(s<-.58 || s>1.49) return c;
    for(int i=0;i<2;i++){
        float side=float(i)*2.0-1.0;
        float tip=1.225+.049*side;
        float dx=p.x-cable(p.y,side);
        float fade=1.0-smoothstep(.38,tip,s);
        float width=.00165+.0032*fade;
        float core=thread(dx,width,px);
        float wall=thread(dx+width*.62,width*.47,px*1.2);
        float flare=bell(dx/(width*3.0));
        float gain=.73+.24*sin(22.0*s+side)+.14*cos(43.0*s)+.36*bell((s-.07)*20.0);
        float ends=smoothstep(-.57,-.49,s)*(1.0-smoothstep(tip-.033,tip,s));
        c+=ends*gain*(vec3(.52,.31,.17)*(core+.29*flare)+vec3(.46,.68,.71)*wall);
        if(s>.02 && abs(dx)<.38){
            float base=floor(s*32.0);
            for(int j=0;j<9;j++){
                float id=base-float(j);
                vec3 h=hash32(vec2(id,side));
                float root=(id+.66*h.x)/32.0;
                float u=(s-root)/(.075+.155*h.y);
                if(u<0.0 || u>1.0 || root<.03 || root>tip-.24) continue;
                // Arched tentilla trail the stem. Fine colloblast clusters
                // ride their own branch coordinate as it flexes.
                float arc=u*(1.83-1.05*u+.35*sin(11.0*root+side-iTime+u*3.0))+.096*sin(8.0*u+h.y*4.0)*u;
                float x=dx-side*(.056+.128*h.z)*arc;
                float bead=bell(sin(22.0*u+h.y*12.0)*2.25);
                float fiber=thread(x,.00147+.00102*bead,px*1.42);
                float cluster=bell(x/.004)*bead*bead;
                float light=.33+.59*h.x;
                c+=mix(vec3(.25,.63,.7),vec3(1,.63,.28),h.y)
                    *light*(fiber+.16*bell(x/.006)+.36*cluster)*(1.0-smoothstep(.72,1.0,u));
            }
        }
    }
    return c;
}

// A weakly fluted ellipsoid. cos(8*longitude) by three double angles.
// Squaring radius in the deformation suppresses wrinkles at the poles.
float skin(vec3 p){
    vec3 u=p/RADII;
    float r2=dot(u.xz,u.xz);
    float h=(u.x*u.x-u.z*u.z)/max(r2,1e-7);
    h=2.0*h*h-1.0;
    h=2.0*h*h-1.0;
    h=2.0*h*h-1.0;
    float profile=.024*h-.075*u.y+.026*sin(u.y*5.0-.83*iTime);
    return dot(u,u)-1.0+profile*r2+.013*u.x*sin(6.0*u.y+.62*iTime);
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.0007,0);
    return normalize(vec3(skin(p+e.xyy)-skin(p-e.xyy),
                          skin(p+e.yxy)-skin(p-e.yxy),
                          skin(p+e.yyx)-skin(p-e.yyx)));
}
// The library intersection brackets the surface. Locate the minimum near
// tangency before bisecting to keep the silhouette stable under motion.
bool enterBody(vec3 ro,vec3 rd,out vec3 p){
    vec2 span=iEllipsoid(ro,rd,RADII*1.14);
    if(span.y<=0.0) return false;
    float a=span.x,b=.5*(a+span.y);
    if(skin(ro+rd*b)>-.035){
        for(int k=0;k<3;k++){
            vec3 m=ro+rd*b;
            float fa=skin(m-.02*rd),fb=skin(m+.02*rd);
            b-=clamp(.01*(fb-fa)/max(.0009,fa+fb-2.0*skin(m)),-.056,.056);
        }
        if(skin(ro+rd*b)>0.0) return false;
    }
    for(int i=0;i<15;i++){
        float mid=.5*(a+b);
        if(skin(ro+mid*rd)>0.0) a=mid; else b=mid;
    }
    p=ro+b*rd;
    return true;
}
float exitDepth(vec3 p,vec3 ray){
    float lo=0.0,hi=iEllipsoid(p,ray,RADII*1.14).y;
    for(int i=0;i<16;i++){
        float mid=.5*(lo+hi);
        if(skin(p+mid*ray)<0.0) lo=mid; else hi=mid;
    }
    return .5*(lo+hi);
}

// Integrate the chord of a succession of elliptical cross sections.
// Wall folds live on the chord angle, so the rim compresses their spacing.
vec4 viscera(vec2 p,float px){
    float y=p.y;
    float x=p.x-.009*sin(11.0*y+.58*iTime);
    float fold=gradientNoise(p*vec2(38,13));
    float width=.012+.053*bell((y-.26)*4.4)+.048*smoothstep(.51,.8,y)+.018*bell((y+.035)*18.0);
    float a=x/width;
    float wall=abs(a)+fold*.14;
    float chord=sqrt(max(0.0,1.0-wall*wall));
    float crease=sin(17.0*asin(clamp(a,-1.0,1.0))+7.5*fold+10.0*y);
    float fleck=gradientNoise(p*vec2(113,72));
    float pharynx=smoothstep(-.17,.01,y);
    float pulp=chord*(.19+.13*crease+.28*fold+.14*fleck);
    vec3 c=mix(vec3(.18,.53,.69),vec3(.98,.41,.16),pharynx)
          *(pulp+.31*bell((wall-.91)*9.0)+.12*bell(a*.7));
    float density=.81*chord;
    float lips=length(vec2(x/.062,(y-.741)/.024));
    c+=vec3(.79,.43,.24)*(.34*bell((lips-1.0)*4.9)+.09*bell(lips));
    float cavity=length(vec2(x/.055,(y+.04)/.071))+.13*fold;
    c+=vec3(.62,.39,.22)*(.17*bell((cavity-1.0)*7.0)+.29*bell(cavity));
    for(int i=0;i<2;i++){
        float side=float(i)*2.0-1.0;
        float t=(y-.028)*5.4;
        float dx=side*(p.x-cable(y,side));
        float u=dx/.052+.26*fold;
        float d=length(vec2(u,t));
        float depth=sqrt(max(0.0,1.0-d*d));
        float spiral=sin(36.0*t+8.0*u+12.5*fold);
        float coil=bell((u-.56*sin(18.0*t+side+fold*3.0))*6.0);
        c+=depth*vec3(1.0,.52,.19)*(.29+.11*spiral+.22*coil+.37*fold+.34*fleck);
        density+=1.55*depth;
        float sheath=smoothstep(-.65,-.56,y)*(1.0-smoothstep(.10,.23,y));
        float w=.013+.052*bell(t*1.24)+.003*fold;
        float shell=thread(abs(dx)-w,.0021,px);
        c+=vec3(.42,.79,.92)*sheath*(.43*shell+.16*bell((abs(dx)-w)*89.0)
           +.44*bell((d-1.0)*16.0)+.19*bell(dx/w));
        // Paired transverse and pharyngeal canals.
        float lateral=y+.071-.043*sin(17.0*abs(x))-.008*fold;
        float vein=thread(lateral,.0027,px)*(1.0-smoothstep(.16,.24,abs(x)));
        float flank=thread(x-side*width*1.32,.0024,px)*pharynx;
        c+=vec3(.28,.57,.69)*(.23*vein+.32*flank);
    }
    return vec4(c,exp(-density));
}

// Each paddle has a fixed root. Evaluate the stroke at the plate index,
// never at a moving UV, so the coloured wave overtakes stationary bases.
vec4 combSurface(vec3 p,vec3 n,vec3 view,float px){
    vec3 u=normalize(p/RADII);
    float lat=asin(clamp(u.y,-1.0,1.0));
    float lon=dot(u.xz,u.xz)>1e-10 ? atan(u.z,u.x) : 0.0;
    float radius=length(u.xz);
    float row=floor(8.0*lon/TAU);
    float az=(row+.5)*TAU/8.0;
    float lane=fract(8.0*lon/TAU)-.5;
    float len=(lat+.046*sin(lat*3.0+az*2.0))*PLATES/PI;
    float id=floor(len+.5);
    vec3 seed=hash32(vec2(id,mod(row,8.0)));
    float gate=1.0-smoothstep(1.04,1.38,abs(lat)+.095*sin(az*4.0)+.058*lat);
    float w=(.067+.046*radius)*(.90+.16*seed.x);
    float a=(lane+.023*sin(9.0*lat+az*3.0))*radius/w;
    float beat=8.6*id*PI/max(PLATES,1.0)-BEAT_SPEED*iTime+.62*sin(az*2.0)+.28*sin(az);
    float pivot=sin(beat+.29*sin(beat));
    float v=len-id+.132*a*a-.105*pivot+.041*(seed.y-.5);
    float endFade=1.0-smoothstep(.40,.50,abs(len-id));
    float face=clamp(abs(dot(n,view)),0.0,1.0);
    float blur=smoothstep(.15,.48,px*PLATES/(PI*.68*max(.04,face)));
    float fan=(1.0-smoothstep(.79,1.02,abs(a)-.31*v))*endFade;
    float fibers=.60+.40*cos(22.0*a*(1.0-.29*v)+seed.z*3.0);
    float root=bell((v+.137)*14.0);
    float lip=bell((v-.128)*13.0);
    float paddle=(1.06*lip+1.12*fibers*bell(v*5.0)+.21*root)*fan;
    paddle=mix(paddle,.31*bell(a),blur);
    float light=.19+.81*smoothstep(-.58,.98,dot(n,normalize(vec3(.84,.41,.22))));
    float flash=bell((pivot-.33)*2.25);
    float phase=beat+.83*sin(az)+1.05*a+3.2*v+.53*seed.y;
    vec3 band=.5+.5*cos(phase+vec3(.0,2.12,4.23));
    vec3 hue=band*band*band+.022;
    hue=mix(vec3(.15,.37,.52),hue,.45+.55*smoothstep(-.24,.44,pivot));
    float intensity=gate*light*(.38+5.8*flash);
    vec3 c=hue*intensity*(paddle+.095*bell(a*.56)*bell((len-id)*3.8));
    c+=vec3(.63,.90,1.0)*light*gate*(.46*root*fan+.66*lip*fan*flash)*(1.0-blur);
    float offset=abs(a*w);
    float rail=thread(offset-.094*radius,.0033,px*2.0);
    float stem=thread(offset,.0039,px*2.0);
    float bead=bell((abs(a)-1.07)*7.0)*bell((len-id)*11.0)*seed.z;
    c+=vec3(.39,.81,1)*light*(gate*(.17*rail+.93*bead)+.29*stem+.065*bell(a));
    // Narrow grazing reflections on the fluted mesoglea.
    float micro=gradientNoise(u*vec3(42,18,42));
    vec3 r=reflect(-view,n);
    float window=bell((r.y-.43+.023*micro)*25.0)*bell((r.x-.86)*4.1);
    float edge=bell((r.z+.41+.046*micro)*14.0)*bell((r.y+.71)*3.7);
    c+=vec3(1.0,.57,.19)*edge*(.32+.48*micro);
    // The grazing surface sees a cool overhead source and warm edge light.
    float rim=1.0-face;
    // Oral slit on the front end and the small aboral sensory dome at
    // the convergence of the meridional rows.
    float slit=length(u.xz*vec2(11.0,25.0));
    float dome=length(u.xz)*23.0;
    if(u.y>0.0){
        c+=vec3(.96,.63,.38)*(.48*bell((slit-1.0)*6.0)+.21*bell((slit-1.4)*4.0));
    }else{
        c+=vec3(.45,.85,1.0)*(.74*bell((dome-1.0)*4.6)+.97*bell(dome*2.1));
    }
    float arc=bell((face-.28+.049*micro)*13.0)*smoothstep(-.34,.72,n.x-.42*n.y);
    c+=vec3(.46,.85,1.0)*arc*(.46+.52*micro);
    c+=vec3(1.0,.51,.24)*bell((face-.12)*11.0)*smoothstep(.12,.91,n.y-.39*n.x)*(.37+.38*micro);
    float speck=gradientNoise(u*82.0)*smoothstep(.03,.49,face);
    c+=vec3(.55,.92,1.0)*(window*(.49+.58*micro)+.66*light*smoothstep(.37,.61,speck));
    c+=vec3(.29,.71,1.0)*(.16+1.31*light)*rim*rim*(.62+.88*micro+.91*speck);
    return vec4(KEY_LIGHT*c,paddle*gate);
}

// A canal follows each comb at a small depth below the epidermis.
// Evaluate on a smaller ellipsoid so that it separates from the comb
// towards the limb. Wall thickness and illumination follow the chord.
vec3 canals(vec3 p,vec3 ray,float px){
    vec2 hit=iEllipsoid(p,ray,.928*RADII);
    if(hit.x<=0.0) return vec3(0);
    vec3 u=normalize((p+ray*hit.x)/RADII);
    float az=dot(u.xz,u.xz)>1e-10 ? atan(u.z,u.x) : 0.0;
    float lat=asin(clamp(u.y,-1.0,1.0));
    float lane=fract(8.0*az/TAU)-.5;
    float undulate=gradientNoise(u*vec3(16,27,16));
    float dist=(lane+.021*sin(9.0*lat+az*3.0)+.023*undulate)*length(u.xz);
    float rad=.041+.018*undulate;
    float wall=thread(abs(dist)-rad,.004,px*2.4);
    float chord=sqrt(max(0.0,1.0-dist*dist/(rad*rad)));
    float grains=gradientNoise(u*vec3(39,123,39));
    float gate=smoothstep(0.0,.24,hit.y-hit.x)*(1.0-smoothstep(1.05,1.36,abs(lat)));
    return gate*(.57+.38*u.x)*(vec3(.12,.38,.54)*wall
        +vec3(.65,.48,.27)*chord*(.17+.68*smoothstep(.09,.51,grains)));
}

vec3 portrait(vec2 uv,float px){
    float t=iTime;
    vec2 center=vec2(-.54+.033*sin(.48*t),-.016+.022*sin(.59*t));
    mat2 roll=rot2(1.644+.03*sin(.53*t));
    vec2 q=transpose(roll)*(uv-center)*.844;
    mat2 yaw=rot2(-.19+.053*sin(.55*t));
    mat2 tilt=rot2(-.49+.066*sin(.46*t));
    vec3 ro=vec3(q,2.0),rd=vec3(0,0,-1);
    ro.xz=yaw*ro.xz; rd.xz=yaw*rd.xz;
    ro.yz=tilt*ro.yz; rd.yz=tilt*rd.yz;
    vec3 p;
    if(!enterBody(ro,rd,p)){
        return waterField(uv)+tentacles(ro.xy-rd.xy*(ro.z/rd.z),px);
    }
    // Snell at entry, a second intersection along the bent path, and
    // Snell again at exit. Project the emergent ray onto distant plankton.
    vec3 n=normalAt(p);
    const float eta=.989;
    vec3 ray=refract(rd,n,eta);
    float path=exitDepth(p,ray);
    vec3 b=p+ray*path;
    vec3 nb=normalAt(b);
    vec3 outRay=refract(ray,-nb,1.0/eta);
    vec3 shift=b-p-rd*path+1.12*(outRay-rd);
    shift.yz=transpose(tilt)*shift.yz;
    shift.xz=transpose(yaw)*shift.xz;
    vec4 front=combSurface(p,n,-rd,px);
    vec4 back=combSurface(b,nb,ray,px*1.65);
    vec3 transmit=exp(-path*vec3(.83,.41,.29));
    vec3 col=waterField(uv+roll*shift.xy)*step(.1,dot(outRay,outRay));
    col=(col+.22*back.rgb)*transmit;
    // The exit pore can lie on either side of the silhouette. Order
    // exposed filaments against both interfaces before compositing.
    float depth=-p.z/min(-.01,ray.z);
    vec3 foreground=vec3(0);
    if(p.z<0.0) foreground=tentacles(ro.xy-rd.xy*(ro.z/rd.z),px);
    if(b.z>0.0 && outRay.z<-.01)
        col+=transmit*tentacles(b.xy-outRay.xy*(b.z/outRay.z),px);
    if(depth>0.0 && depth<path){
        vec2 section=p.xy+depth*ray.xy;
        vec4 organ=viscera(section,px);
        col=col*organ.a+(organ.rgb+tentacles(section,px))*exp(-depth*vec3(.61,.33,.23));
    }
    col+=KEY_LIGHT*canals(p,ray,px);
    col+=vec3(.001,.012,.029)*path;
    col=col*(1.0-.45*smoothstep(.03,.65,front.a))+front.rgb+foreground;
#if DEBUG_MODE == 3
    col=vec3(front.a,back.a,path*.6);
#endif
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=2.0/iResolution.y;
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        // Rotated four-sample grid for nearly horizontal filaments.
        vec2 offset=mat2(.5,.25,-.25,.5)*(vec2(i%2,i/2)-.5);
        col+=.25*tonemapNeutral(portrait(uv+px*offset,px*.65));
    }
    fragColor=vec4(linearToSrgb(col),1);
}
