// Vespers — a spore shower under a lantern fungus
// @render time=1.2
const float COUNT=64.;
const float TILT=.493; // cosine to the axis
const float SCALE=1.29;
const float PERIOD=3.;
float phase;
float rnd(float k){return hash12(vec2(71.,k));}
float sq(float a){return a*a;}
float softMin(float a,float b,float k){
    return min(a,b)-.25*k*sq(max(1.-abs(a-b)/k,0.));
}
vec3 forest(vec2 p){
    vec2 q=p+.014*vec2(sin(phase),cos(phase));
    float sky=exp(-1.3*dot(q-vec2(-1.,.85),q-vec2(-1.,.85)));
    float fog=valueNoise(q*2.)+.34*valueNoise(5.*q)+.12*valueNoise(11.*q);
    float trunks=valueNoise(vec2(q.x*5.-q.y*1.3,q.y*.7));
    vec3 c=vec3(.007,.046,.067)*fog*fog*(.18+trunks)*(1.+sky*6.);
    for(int i=0;i<135;i++){
        float k=float(i);
        vec2 a=(hash22(vec2(k,5.))-.5)*vec2(4.3,2.6);
        float r=.024+.18*rnd(k);
        float d=length(q-a)/r;
        c+=mix(vec3(.13,.52,.47),vec3(1.,.65,.24),step(.9,rnd(k+92.)))
           *pow(rnd(k+155.),4.)*(.27+sky*3.)*(1.-smoothstep(.67,1.27,d));
    }
    return c;
}
// Width and release height vary independently for whole and partial gills.
vec4 blade(vec2 p,float id,float z,float r){
    vec2 q=domPolarSector(p,id,COUNT);
    float h=rnd(id), x=q.x;
    float start=.06+mod(id,2.)*(.26+.31*h);
    float y=q.y-x*(.013*sin(10.*x+id)+.004*sin(34.*x+12.*h));
    float reach=smoothstep(start-.03,start+.11,r)*(1.-smoothstep(.73,.965,r));
    float scallop=.004*sin(51.*x+id)+.0018*sin(121.*x+19.*h);
    float depth=(.081+.034*h+.007*sin(x*21.+id)+scallop)*reach;
    float w=min(.028*x,.004+.19*max(0.,depth-z));
    float d=-softMin(w-abs(y),depth-z,.009);
    return vec4(d,id,y,z/max(.001,depth));
}
vec2 axis(float z){return vec2(.158*z*z-.095*z+.007*sin(10.*z),.045*sin(3.*z));}
float radius(float z){return .071+.036*exp(-max(0.,z-.03)*14.)+.016*z+.002*sin(z*29.);}
// Approximate distance, material/sector, signed cross section, fractional height.
// The folded surface is bounded in radius and axial extent for empty-space skips.
vec4 field(vec3 p){
    float stem=length(p.xy-axis(p.z))-radius(p.z);
    float r=length(p.xy);
    if(r>1.12 || p.z>.36)return vec4(min(stem,max(r-1.08,p.z-.33)),-1.,0.,0.);
    vec2 q=p.xy;
    float roll=.033*sin(6.*q.x+2.*q.y)+.015*sin(12.*q.y-4.*q.x)+.006*sin(21.*q.x+13.*q.y);
    r+=roll*r+.004*sin(45.*q.y+18.*q.x)*r;
    float z=p.z-.115*r*r-roll-.02*pow(min(1.,r),8.);
    float skin=-softMin(1.-r,z+.08,.036);
    float disk=-softMin(-skin,-z,.043);
    // Keep both distances until after the per-ID bend and growth profile.
    // A long gill can be closer even in the short gill's half of the gap.
    vec2 ids=domPolarPair(q,COUNT);
    vec4 a=blade(q,ids.x,z,r),b=blade(q,ids.y,z,r);
    vec4 g=a.x<b.x?a:b;
    g.x=max(g.x,max(-z-.016,r-.967));
    vec4 m=g;
    if(disk<g.x)m=vec4(disk,-2.,r,z);
    m.x=softMin(g.x,disk,.014);
    if(stem<m.x)m.y=-1.;
    m.x=softMin(m.x,stem,.034);
    return m;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.0014,0.);
    return normalize(vec3(field(p+e.xyy).x-field(p-e.xyy).x,
                          field(p+e.yxy).x-field(p-e.yxy).x,
                          field(p+e.yyx).x-field(p-e.yyx).x)+vec3(1.e-8));
}
float shadeRay(vec3 p,vec3 l){
    float t=.004, s=1.;
    for(int i=0;i<22;i++){
        float d=field(p+l*t).x;
        s=min(s,5.*d/t);
        t+=clamp(.8*d,.003,.07);
        if(s<.01||t>.65)break;
    }
    return clamp(s,0.,1.);
}
vec3 tissue(vec3 p,vec3 eye,vec4 m){
    vec3 n=normalAt(p);
    vec3 l=normalize(vec3(-.84,.25,.53));
    float r=length(p.xy);
    float shadow=shadeRay(p+.002*n,l);
    float key=shadow*max(dot(n,l),0.);
    float ao=.18+.82*clamp(field(p+.04*n).x/.04,0.,1.);
    float grain=valueNoise(155.*p);
    float blush=valueNoise(13.*p)+.36*valueNoise(52.*p);
    float wave=sin(phase-5.*r+2.*p.x+1.6);
    float pulse=(.34+1.33*pow(.5+.5*wave,3.))*(.38+1.26*smoothstep(-.9,.85,p.y-p.x));
    vec3 c;
    if(m.y==-1.){
        vec2 q=p.xy-axis(p.z);
        float a=atan(q.y,q.x)+.21*sin(p.z*8.)+.056*sin(24.*p.z)+.17*valueNoise(p*17.)+.063*valueNoise(39.*p);
        vec2 strand=vec2(cos(a),sin(a));
        float fiber=valueNoise(vec3(strand*13.,p.z*8.))+.52*valueNoise(vec3(strand*29.,p.z*27.));
        float bounce=(.78+.34*sin(phase+1.))*exp(-2.9*max(0.,p.z-.15));
        c=(vec3(.84,.21,.038)*bounce*(.08+.36*max(n.y,0.)+.72*sq(n.x))
          +vec3(.086,.15,.17)*key+vec3(.012,.009,.008))*(.21+.6*fiber*fiber)*(.7+.4*blush)*ao*(.27+.74*smoothstep(.055,.25,p.z));
        c+=vec3(1.,.42,.13)*pow(1.-clamp(dot(n,eye),0.,1.),3.)*bounce;
    }else if(m.y==-2.){
        c=mix(vec3(.16,.027,.009),vec3(.57,.083,.016),smoothstep(.93,1.,m.z))
           *(.06+ao*.33+key*1.2)*(.4+blush);
        // Pores interrupt the transmitted rim light.
        float pores=smoothstep(.69,.91,valueNoise(81.*p)+.21*(grain-.5));
        c*=1.-.54*pores;
        c+=vec3(3.6,1.12,.16)*(1.-.81*pores)*(.12+pulse)*(.2+blush)*exp(-abs(m.w+.015)*61.)*smoothstep(.944,.99,m.z);
    }else{
        float h=rnd(m.y);
        float edge=smoothstep(.76,1.01,m.w);
        float thin=smoothstep(.02,1.,m.w);
        float flux=(.54+.65*h)*pulse*(.48+.77*blush)*(.47+.65*smoothstep(.12,.7,r));
        c=mix(vec3(.056,.008,.004),vec3(1.45,.24,.017),thin*thin)*flux;
        c+=vec3(.34,.13,.039)*key+vec3(3.,1.45,.29)*edge*flux;
        float fibrils=valueNoise(vec2(r*178.,m.w*4.+m.y*7.));
        c*=(.37+.63*ao)*(.67+.64*fibrils);
        c+=vec3(.017,.031,.037)*ao*(1.-thin);
    }
    // Wet patches break the highlight into smaller glints.
    float dew=smoothstep(.59,.9,grain+.13*(blush-.5));
    float glint=pow(max(dot(n,normalize(l+eye)),0.),46.);
    return c*(.76+.48*grain)+shadow*(glint+dew*.048*max(dot(n,l),0.))*vec3(.83,.93,1.)*grain;
}
vec3 photograph(vec2 uv){
    vec2 s=rot2(-.217)*(uv-vec2(-.14,.216))/SCALE;
    float k=sqrt(1.-TILT*TILT);
    vec3 eye=vec3(0.,k,TILT);
    vec3 o=vec3(s.x,TILT*s.y,-k*s.y);
    vec3 c=forest(uv);
    float hit=-3.;
    float t=min(1.26,(1.14-o.y)/k);
    for(int i=0;i<224;i++){
        vec3 p=o+eye*t;
        vec4 m=field(p);
        if(m.x<.00085){hit=t;c=tissue(p,eye,m);break;}
        t-=.55*m.x;
        if(t< -1.24 || p.z<-.25)break;
    }
    // A new cohort leaves the folds on each beat.
    for(int i=0;i<125;i++){
        float id=float(i);
        float lane=floor(COUNT*rnd(id+102.));
        float a=TAU*lane/COUNT;
        float r=mix(.43+.25*mod(lane,2.),.89,rnd(id+221.));
        vec2 q=r*vec2(cos(a),sin(a));
        // Peak of the travelling light wave, with individual release delays.
        float launch=5.*r-2.*q.x+TAU*(rnd(id+42.)-.5)*.68;
        float age=fract((phase-launch)/TAU);
        float z=.136+.112*r*r+age*(.65+.62*age);
        q.x+=.12*age+.043*(sin(age*5.+id)-sin(id));
        q.y+=.08*age*sin(id+age*4.);
        vec2 pos=vec2(q.x,q.y*TILT-k*z);
        float depth=q.y*k+z*TILT;
        float blur=smoothstep(.15,1.17,abs(depth-.32));
        float d=length(s-pos)/(.0036+.012*blur);
        float visible=smoothstep(0.,.025,depth-hit);
        c+=vec3(3.7,1.84,.46)*smoothstep(0.,.16,age)*(1.-smoothstep(.66,1.,age))
           *exp(-d*d)*visible/(1.+6.*blur);
    }
    return c*exp(-.32*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TAU*fract(iTime/PERIOD);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 sum=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=rot2(float(i)*TAU*.25)*vec2(.75,.25);
        sum+=.25*tonemapAgX(photograph(uv+offset/iResolution.y));
    }
    fragColor=vec4(linearToSrgb(sum)+ditherTPDF(fragCoord,0),1.);
}
