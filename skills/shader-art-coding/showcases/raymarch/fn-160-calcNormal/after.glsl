// Field lines / pulsed ferrofluid
// @render time=0.55
#define DEBUG_MODE 0 // 2 = raw tetrahedral normals
#define SAMPLES 8
const float DRIVE = .20; // peak height modulation
const float FILTER = .0005; // normal radius per unit of optical path
float phase;
float joinField(float a,float b,float k){
    float h=max(k-abs(a-b),0.);
    return min(a,b)-.25*h*h/k;
}
// Evaluate the three vertices of the enclosing equilateral triangle.
float thorn(vec2 ij,vec3 p){
    vec2 center=.49*vec2(ij.x+.5*ij.y,.8660254*ij.y);
    float d=length(center);
    center+=.023*sin(ij.yx*4.+ij*9.);
    center+=.018*sin(phase-3.*d)*center;
    float pulse=.84+DRIVE*sin(phase-2.6*d+center.x);
    float h=1.27*pulse*exp(-.87*d*d)+.046-.15*d;
    vec2 q=p.xz-center-.063*p.y*center;
    float y=clamp(p.y,0.,1.4);
    float radius=.212*(h-p.y)+.094*y*(y-h);
    return (length(vec3(q,.024))-radius)*.92;
}
vec2 map(vec3 p){
    float r=length(p.xz);
    float pool=p.y-.0028*sin(17.*r-2.*phase+.65*p.x)*smoothstep(.4,1.2,r)
                   -.038*exp(23.*min(0.,r-1.95));
    float fluid=pool;
    if(r<2.0 && p.y<1.55){
        vec2 g=p.xz/.49;
        g.y/=.8660254;
        g.x-=.5*g.y;
        vec2 i=floor(g);
        vec2 f=fract(g);
        float a=thorn(i+vec2(1,0),p);
        float b=thorn(i+vec2(0,1),p);
        float c=thorn(i+step(1.,f.x+f.y),p);
        fluid=joinField(pool,joinField(joinField(a,b,.06),c,.06),.142);
        fluid=min(fluid,.096+.18*max(p.y,0.));
    }else fluid=min(pool,max(r-1.72,p.y-1.31)*.8);
    fluid=max(max(fluid,r-2.),-p.y-.14);
    // Rolled copper edge, turned groove, recessed foot and wire bead.
    vec2 wall=abs(vec2(r-2.04,p.y+.062))-vec2(.076,.097);
    float rim=length(max(wall,0.))+min(max(wall.x,wall.y),0.)-.022;
    rim=max(rim,.009-length(vec2(r-2.137,p.y+.056)));
    vec2 foot=vec2(r-2.065,abs(p.y+.148)-.021);
    rim=min(rim,length(max(foot,0.))+min(max(foot.x,foot.y),0.)-.016);
    rim=min(rim,length(vec2(r-2.132,p.y+.116))-.013);
    return rim<fluid?vec2(rim,2.):vec2(fluid,1.);
}
float strip(float x,float width,float blur){
    return 1.-smoothstep(width,width+blur,abs(x));
}
vec3 studio(vec3 w){
    vec3 c=vec3(.032,.054,.079)+vec3(.22,.37,.54)*max(w.y,0.);
    c+=vec3(2.3,4.6,6.5)*smoothstep(.56,1.,dot(w,normalize(vec3(-.9,.7,-.3))));
    c+=vec3(15.,18.,21.)*strip(w.z+.36,.105,.06)*smoothstep(.1,.46,-w.x)*smoothstep(-.24,.05,w.y);
    c+=vec3(18.,5.,1.2)*smoothstep(.76,.99,dot(w,normalize(vec3(.9,.28,-.6))));
    c+=vec3(22.,14.,7.)*strip(w.y-.46,.034,.04)*smoothstep(.46,.72,w.x);
    c+=vec3(4.,5.,6.)*strip(w.x+.34,.085,.04)*smoothstep(.2,.6,w.z);
    c+=vec3(6.,7.,8.)*strip(w.z+.15,.08,.1)*smoothstep(.72,.95,w.y);
    return c;
}
vec3 bench(vec3 ro,vec3 rd,vec2 uv){
    vec2 x=(ro-rd*(ro.y+.185)/rd.y).xz;
    float grain=valueNoise(x*3.)+.45*valueNoise(x*24.)+.22*valueNoise(x*138.);
    float r=length(x);
    float shade=smoothstep(2.,2.24,r)*(.3+.7*smoothstep(1.9,2.9,r));
    float shadowRadius=length(x-vec2(.27,.14));
    shade*=.39+.61*smoothstep(2.05,2.55,shadowRadius);
    // Fine directional abrasion on the bench falls away beyond focus.
    vec2 st=mat2(.8,.6,-.6,.8)*x;
    float score=smoothstep(.81,.98,valueNoise(st*vec2(2.,94.)));
    score+=smoothstep(.81,.98,valueNoise(x*vec2(105.,1.7)));
    grain+=.9*score*(1.-smoothstep(-.65,.13,uv.y));
    vec3 slate=vec3(.019,.034,.049)*(.56+.48*grain)*shade*(1.1-.48*uv.x);
    vec3 back=vec3(.018,.046,.073)*exp(-2.*length(uv+vec2(.95,-.42)));
    for(int j=0;j<17;j++){
        vec2 h=hash22(vec2(j,6));
        float dist=length(uv-vec2(4.*h.x-2.,.32+.86*h.y));
        back+=mix(vec3(.13,.34,.48),vec3(1.,.34,.07),smoothstep(.45,.76,h.x))
            *(.007+.12*h.y)*strip(dist,.025+.104*h.y,.088);
    }
    return mix(slate,back,smoothstep(.16,.51,uv.y));
}
// Angular clearance for the extended emitters
float visibility(vec3 p,vec3 v){
    float d=.012,clearance=1.;
    for(int j=0;j<42;j++){
        float h=map(p+d*v).x;
        clearance=min(clearance,9.*h/d);
        if(h<.0004 || d>2.7 || p.y+d*v.y>1.45)break;
        d+=max(.004,h);
    }
    return smoothstep(.0,1.,clearance);
}
vec3 picture(vec2 xy){
    vec2 uv=(2.*xy-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(1.05,1.78,6.3);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(0,.255,0),0.),uv,4.52);
    vec3 hit=raymarch(ro,rd,3.8,9.,.94);
    if(hit.x<0.)return bench(ro,rd,uv);
    vec3 p=ro+hit.x*rd;
    vec3 n=calcNormal(p,FILTER*hit.x);
#if DEBUG_MODE == 2
    return .5+.5*n;
#endif
    vec3 w=reflect(rd,n);
    float f=pow(1.-clamp(dot(n,-rd),0.,1.),5.);
    float ao=calcAO(p,n,.22);
    float vis=visibility(p+.005*n,w);
    if(hit.y>1.5){
        float r=length(p.xz);
        // Brushing follows the lathe path across the rolled lip.
        float line=valueNoise(vec2(285.*(r+p.y),.4));
        float patina=smoothstep(.56,.86,valueNoise(p*4.)+.24*valueNoise(p*44.));
        float brush=valueNoise(vec2(r+p.y,p.x+.2*p.z)*vec2(175.,4.));
        w=normalize(w+.081*(brush-.5)*vec3(p.x,1.,p.z));
        float tarnish=valueNoise(p*7.)+.34*valueNoise(p*50.);
        vec3 cu=mix(vec3(.24,.058,.014),vec3(.94,.43,.142),line*.48+tarnish*.35);
        cu=mix(cu,vec3(.13,.056,.021),patina*.54);
        vec3 light=studio(w)+.24*studio(normalize(w+.17*n))+.11*studio(normalize(w-.16*n))+.1;
        light*=.66+.46*brush;
        light+=vec3(.08,.072,.058)*smoothstep(-.12,-.04,p.y);
        return ao*cu*light*(.052+.41*vis)*(.55+.45*smoothstep(-.19,-.106,p.y));
    }
    vec3 light=studio(w)*vis;
    // One extra specular hit for the inverted peaks in the pool.
    if(vis<.99){
        vec3 bounce=raymarch(p+.006*n,w,.012,1.8,.93);
        if(bounce.x>0.){
            vec3 q=p+.006*n+w*bounce.x;
            vec3 m=calcNormal(q,FILTER*(hit.x+bounce.x));
            vec3 v=reflect(w,m);
            light+=(1.-vis)*studio(v)*visibility(q+.006*m,v)
                *(bounce.y>1.5?vec3(.65,.25,.09):vec3(.14)+.5*pow(max(0.,1.-abs(dot(m,w))),5.));
        }
    }
    return (.4+.6*ao)*(vec3(.001,.002,.003)+mix(vec3(.054,.069,.084),vec3(.74),f)*(light+.025*studio(w)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    vec3 c=vec3(0);
    for(int i=0;i<SAMPLES;i++){
        vec3 sampleColor=picture(fragCoord+aaOffset(i));
#if DEBUG_MODE == 0
        sampleColor=tonemapAgX(1.65*sampleColor);
#endif
        c+=sampleColor;
    }
#if DEBUG_MODE == 2
    fragColor=vec4(c/float(SAMPLES),1.);
    return;
#endif
    fragColor=vec4(linearToSrgb(c/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
