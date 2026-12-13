// Sunbreak • Light moving through the canopy
// @render time=1.15
#define DEBUG_MODE 0
const float R=.717;
const float OPEN=.354, CLOSED=.076;
const float TURN=6.283185307;
float sqLen(vec2 v){return dot(v,v);}
float bell(float v){return exp(-v*v);}
float spot(vec2 v){return exp(-sqLen(v));}

// Reflection in the clear spectacle. A gap in the crown, branches and sun.
vec3 crown(vec2 p,float phase,float light){
    vec3 n=vec3(p,sqrt(max(.01,1.-dot(p,p))));
    vec3 v=reflect(vec3(0,0,-1),n);
    vec2 s=v.xy-vec2(-.33+.052*sin(phase),.48);
    vec2 u=s*vec2(.94,1.6);
    float tree=fbm(u*4.5,5)+.33*fbm(u*36.,3);
    float sky=smoothstep(-.085,.07,.38-length(u)+.42*tree);
    float limb=abs(u.x+.26+.4*u.y+.023*fbm(u*8.,3));
    sky*=smoothstep(.011,.037,limb);
    vec3 env=vec3(.32,.58,.89)*sky*(.105+.33*spot(u*3.));
    env+=vec3(.014,.032,.058)*smoothstep(.04,.8,v.y);
    env+=vec3(1.,.91,.68)*(.43*spot(s*13.)+15.*spot(s*42.))*(.17+light);
    env+=vec3(.08,.16,.17)*bell((v.y+.67+.19*v.x)/.054)*spot((v.xy-vec2(.44,-.77))*4.);
    return env;
}

vec3 eye(vec2 p,float light,float phase,float px){
    float r=max(length(p),.00001);
    vec2 dir=p/r;
    float width=remap(.5-.5*cos(phase-.39),0.,1.,OPEN,CLOSED);
    // Shallow scallops along the aperture increase as the muscle contracts.
    float h=.53;
    float pinch=.19*bell(width/.16);
    float baseRadius=1./max(length(dir/vec2(width,h)),.1);
    float w=width*(1.+pinch*cos(23.*baseRadius*dir.y));
    float pupil=1./max(length(dir/vec2(w,h)),.1);
    float t=remap(r,pupil,R,0.,1.);
    #if DEBUG_MODE == 5
    return vec3(t,1.-t,0.);
    #endif
    // Material space, pinned at the limbus. Extrapolate inside the pupil
    // for the antialiased lip, then mask the opaque interior.
    vec2 q=dir*mix(.325,R,t);
    float cloud=fbm(q*9.,4);
    float lace=fbm(q*33.,4);
    vec2 across=vec2(-dir.y,dir.x);
    vec2 strand=dir+across*(.062*cloud+.013*lace);
    float f=fbm(strand*39.+dir*t*3.,3);
    float g=fbm(strand*13.+dir*t*1.6,4);
    float filament=fbm((dir+across*(.038*cloud+.006*lace))*83.+dir*t*5.,2);
    float fleck=fbm(q*84.,3);
    float folds=t+.22*g+.12*cloud+.052*lace;
    float crypt=smoothstep(.04,.24,g-.32*lace+.19*cloud);
    vec3 iris=mix(vec3(.67,.126,.01),vec3(.86,.52,.106),smoothstep(.04,.46,folds));
    iris=mix(iris,vec3(.16,.235,.116),smoothstep(.47,1.05,folds+.49*cloud));
    iris*=exp(1.83*f+1.25*g+1.28*lace+cloud+1.36*filament+.94*fleck);
    iris*=1.-.87*smoothstep(.22,.36,cloud+.36*lace+.18*fleck);
    iris*=1.-.89*crypt*(1.-smoothstep(.24,.68,t));
    iris*=1.-.83*bell((folds-.28)/.049);
    iris+=vec3(.63,.36,.097)*bell((folds-.33)/.025);
    iris*=.034+.966*smoothstep(.015,.118,t+.026*lace);
    iris*=1.-.97*smoothstep(.74,.99,t+.13*g+.05*lace);
    iris*=.076+1.12*smoothstep(-.39,.52,-p.y+.42*p.x+.093*cloud);
    float edge=(length(p/vec2(w,h))-1.)*min(w,h);
    vec3 c=mix(vec3(.0007,.0013,.002),iris,smoothstep(-px,px,edge));
    c+=crown(p,phase,light);
    return c;
}

// Polar rows gather into a narrow raised lip at the orbit.
// x runs along the radius, y around it. Wrap cell IDs at the cut.
vec3 skin(vec2 p,float rim){
    float r=length(p);
    vec2 d=p/r;
    float a=atan(p.y,p.x);
    float grain=fbm(p*5.,4);
    float band=fbm(p*2.2,4);
    vec2 q=vec2(8.*rim+1.35*(1.-exp(-max(0.,rim)*10.)),a*76./TURN);
    q+=vec2(.43*grain,.68*band+.17*sin(a*5.+rim*9.));
    float first=8.,second=8.,id=0.;
    vec2 local=vec2(0.),other=vec2(0.);
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 cell=floor(q)+vec2(i,j);
        vec2 key=vec2(cell.x,mod(cell.y,76.));
        vec2 v=q-cell-.5-.78*(hash22(key)-.5);
        float dist=length(v);
        if(dist<first){
            second=first;other=local;
            first=dist;local=v;id=hash12(key);
        }else if(dist<second){second=dist;other=v;}
    }
    float gutter=second-first;
    vec2 slope=local*1.24+(.94*exp(-gutter*13.))*
        (local/max(first,.01)-other/max(second,.01));
    float ring=bell((rim-.049)/.053);
    float ridge=bell((rim-.193)/.13);
    slope.x+=ring*(rim-.049)*29.+ridge*(rim-.193)*8.+.42*max(0.,rim-.27);
    vec2 curl=vec2(-d.y,d.x);
    vec3 pores=valueNoiseD(p*99.);
    vec3 n=normalize(vec3(d*slope.x+curl*slope.y+.116*pores.yz+vec2(.36,p.y*.39),1.));
    vec3 L=normalize(vec3(-.74,.85,.46));
    vec3 H=normalize(L+vec3(0,0,1));
    float lambert=max(0.,dot(n,L));
    float gloss=max(0.,dot(n,H));
    float pigment=band+.52*grain+.22*(id-.5);
    vec3 c=mix(vec3(.007,.052,.056),vec3(.084,.32,.224),smoothstep(-.26,.17,pigment));
    c=mix(c,vec3(.52,.29,.068),smoothstep(.18,.35,pigment+.065*ring));
    c=mix(c,vec3(.29,.165,.044),.68*ring);
    c*=exp(1.23*(id-.5)+.68*grain+.6*(pores.x-.5));
    float occlusion=.11+.89*smoothstep(-.012,.128,gutter);
    c*=vec3(.08,.15,.21)+vec3(1.25,1.,.68)*lambert;
    c+=vec3(.54,.85,1.)*(.11*pow(gloss,9.)+.52*pow(gloss,63.));
    c*=occlusion*(.16+.84*smoothstep(-.005,.038,rim));
    c*=1.-.62*bell((rim-.105)/.036);
    c*=.45+.55*smoothstep(-.65,.53,p.y-.49*p.x+.24*grain);
    return c;
}

vec3 portrait(vec2 uv,float phase,float px){
    float light=.5-.5*cos(phase);
    vec2 p=mat2(.98,.199,-.199,.98)*(uv+vec2(.224,-.01));
    p.x*=1.045;
    float r=length(p);
    float rim=r-.741+.106*p.y*p.y+.026*p.y+.014*fbm(p*8.,4);
    vec3 c=vec3(0.);
    if(rim<px){
        c=eye(p,light,phase,px);
        c*=.065+.935*smoothstep(.0,.086,-rim);
        c+=vec3(.52,.68,.73)*bell((rim+.008+.003*fbm(p*14.,3))/.0027)
            *smoothstep(.31,.95,-p.y+.48*p.x+.85*fbm(p*19.,3));
    }
    if(rim> -px)c=mix(c,skin(p,rim),smoothstep(-px,px,rim));
    float sun=smoothstep(-.52,.22,light*1.15-.62-.46*p.x+.27*p.y);
    c*=(.39+1.42*sun)*exp(-.29*sqLen(uv));
    return tonemapAgX(c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float px=2./iResolution.y;
    float phase=TURN*mod(iTime,3.)/3.;
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0.);
    for(int i=0;i<12;i++){
        // Spiral lens samples defocus the receding cheek.
        float angle=float(i)*2.39996;
        vec2 shift=vec2(cos(angle),sin(angle))*sqrt((float(i)+.5)/12.);
        float blur=.009*smoothstep(.94,1.96,length(uv+vec2(.224,-.01)));
        c+=portrait(uv+(px*.59+blur)*shift,phase,px*.38)/12.;
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
