// Akane | paper automaton
// @render time=0.05
// Half thickness, hinge rest angle and excursion in radians.
const float lift=.40, stroke=.27;
const float stock=.007;
float phase;
vec3 A,B,C,D,E,F,G,H;
void fold(){
    A=vec3(.032,.32,.07); B=vec3(.032,-.42,.07);
    C=vec3(.78,-.075,.145); D=vec3(1.62,.77,.06);
    E=vec3(.52,.57,.275); F=vec3(1.14,-.59,.065);
    G=vec3(.54,-.45,.215); H=vec3(.65,-.82,.04);
    D.z+=.075*sin(phase-.8); F.z+=.045*sin(phase-1.);
}
vec3 localWing(vec3 p){
    float w=lift+stroke*sin(phase);
    p.x=abs(p.x);
    p.xz-=A.xz;
    p.xz=mat2(cos(w),-sin(w),sin(w),cos(w))*p.xz;
    p.xz+=A.xz;
    return p;
}
void panel(inout vec2 hit,vec3 p,vec3 a,vec3 b,vec3 c,float id){
    float d=udTriangle(p,a,b,c)-stock;
    if(d<hit.x)hit=vec2(d,id);
}
// Mirror about the spine, then undo the hinge rotation for all six panels.
vec2 map(vec3 p){
    vec2 h=vec2(p.z,0.);
    vec3 q=localWing(p);
    panel(h,q,A,B,C,1.); panel(h,q,A,C,E,2.);
    panel(h,q,E,C,D,3.); panel(h,q,B,C,G,4.);
    panel(h,q,G,C,F,5.); panel(h,q,G,F,H,6.);
    p.x=abs(p.x);
    // Graduated lacquer beads on a fine brass wire
    float body=sdCapsule(p,vec3(0.,-.51,.049),vec3(0.,.34,.067),.024);
    float j=clamp(floor((.05-p.y)/.071+.5),0.,7.);
    float bead=length(p-vec3(0.,.05-.071*j,.063-.003*j))-(.063-.003*j);
    bead=min(bead,sdCapsule(p,vec3(0.,.135,.082),vec3(0.,.245,.082),.082));
    bead=min(bead,length(p-vec3(0.,.365,.071))-.071);
    if(bead<h.x)h=vec2(bead,8.);
    vec3 start=vec3(.023,.4,.095);
    for(int i=1;i<=5;i++){
        float u=float(i)*.2;
        vec3 end=vec3(.023+.06*u+.18*u*u,.4+.55*u-.09*u*u,.095+.13*u+.04*u*u*sin(phase-1.4));
        body=min(body,sdCapsule(p,start,end,.008));
        start=end;
    }
    body=min(body,length(p-start)-.022);
    return body<h.x?vec2(body,7.):h;
}
float shade(vec3 p,vec3 l){
    float s=1., t=.008;
    for(int i=0;i<36;i++){
        float d=map(p+l*t).x;
        s=min(s,5.*d/t);
        if(d<.0002||t>1.7)break;
        t+=d;
    }
    return clamp(s,0.,1.);
}
float inkLine(float d,float w){
    return 1.-smoothstep(w-.002,w+.002,abs(d));
}
// Hand-registered chrysanthemum. Each whorl has a different petal count.
vec2 bloom(vec2 p,float scale){
    p/=scale;
    float r=length(p), a=atan(p.y,p.x+.000001);
    vec2 outInk=vec2(0.);
    for(int i=0;i<3;i++){
        float k=float(i),count=21.-5.*k;
        float theta=(fract(a*count/6.2831853+.5+.37*k)-.5)*6.2831853/count;
        vec2 uv=r*vec2(cos(theta),sin(theta));
        float len=.31-.088*k;
        float d=(length((uv-vec2(.58*len,0.))/vec2(.42*len,.024-.003*k))-1.)*.022;
        outInk=mix(outInk,vec2(.09+.39*k,0.),smoothstep(-.002,.002,-d));
        outInk.y=max(outInk.y,inkLine(d,.0035));
    }
    if(r<.046)outInk=vec2(0.,.95);
    return outInk;
}
float waves(vec2 st){
    st*=4.;
    float v=0.;
    for(int i=0;i<2;i++){
        float row=floor(st.y*2.)-float(i);
        vec2 f=st-vec2(floor(st.x-.5*row+.5)+.5*row,.5*row);
        float r=length(f);
        if(r<.705)v=inkLine(fract(r*6.)-.5,.117)*smoothstep(.09,.18,r);
    }
    return v;
}
vec3 photo(vec2 uv){
    vec3 rd=normalize(vec3(.19,.56,-1.));
    vec3 x=normalize(cross(rd,vec3(.14,1.,0.)));
    vec3 p=vec3(-.065,.15,.4)+1.19*(uv.x*x+uv.y*cross(x,rd))-rd*3.;
    vec2 h;
    for(int i=0;i<116;i++){
        h=map(p);
        if(h.x<.00022)break;
        p+=h.x*rd;
    }
    vec3 n=calcNormal(p,.00018), l=normalize(vec3(-1.,.55,1.05));
    float sh=shade(p+.001*n,l);
    float ao=1.;
    for(int j=1;j<=4;j++){
        float t=.019*float(j*j);
        ao-=.19*clamp(1.-map(p+n*t).x/t,0.,1.);
    }
    vec2 st=localWing(p).xy;
    vec3 base;
    float foil=0., gloss=.03;
    if(h.y==0.){
        vec2 wood=mat2(.9,.44,-.44,.9)*p.xy;
        wood.y+=.064*valueNoise(wood*vec2(1.1,2.3))+.014*valueNoise(wood*vec2(3.,8.));
        float ring=wood.y*90.+3.*valueNoise(wood*vec2(.65,8.));
        vec3 pore=valueNoiseD(wood*vec2(16.,225.));
        float grain=valueNoise(wood*vec2(3.,66.));
        base=vec3(.012,.046,.052)*(.61+.32*grain+.085*sin(ring)+.21*pore.x);
        n=normalize(n+vec3(.4,-.9,0.)*(.023*pore.z+.013*cos(ring)));
        gloss=.005+.009*grain;
    }else if(h.y>=7.){
        base=vec3(.009,.006,.008);
        gloss=.15;
        foil=h.y==7.?1.:inkLine(p.y-.175,.009)+inkLine(p.y-.201,.003);
    }else{
        vec2 s=st+(.0025*valueNoise(st*133.)+.004*valueNoise(st*42.));
        float r=length((s-vec2(.14,-.09))*vec2(.92,1.));
        float paper=valueNoise(st*vec2(54.,245.))*.45+valueNoise(st*vec2(208.,48.))*.28+.27*valueNoise(st*13.);
        vec3 red=mix(vec3(.19,.003,.003),vec3(.91,.066,.007),.28+.6*paper+.12*sin(7.*s.y));
        vec3 blue=vec3(.009,.019,.042);
        base=mix(red,blue,smoothstep(.843,.848,r));
        float wave=waves(mix(st,s,.4))*smoothstep(.85,.87,r);
        foil=max(inkLine(r-.85,.013),inkLine(r-.81,.004));
        foil=max(foil,.24*wave);
        vec2 petals=bloom(s-vec2(.57,.19),1.);
        vec2 small=bloom(s-vec2(.64,-.32),.59);
        petals=max(petals,small);
        base=mix(base,vec3(.98,.73,.38),petals.x);
        foil=max(foil,petals.y);
        float dust=valueNoise(s*65.);
        foil=max(foil,smoothstep(.83,.91,dust)*smoothstep(.51,.79,r));
        // Subtle dark crimp and exposed fibres at the two main mountain folds.
        float crease=min(sdCapsule(vec3(st,0.),vec3(C.xy,0.),vec3(E.xy,0.),0.),
                         sdCapsule(vec3(st,0.),vec3(G.xy,0.),vec3(C.xy,0.),0.));
        base*=.62+.76*paper;
        base*=1.-.33*exp(-120.*crease);
        base+=vec3(.31,.19,.08)*inkLine(crease,.002)*paper;
        n=normalize(n+.032*(hash33(floor(vec3(st*220.,0.)))-.5));
    }
    vec3 refl=reflect(rd,n);
    float strip=exp(-14.*abs(refl.x+.39*refl.y+.31));
    float panelLight=exp(-5.*abs(refl.y-.35));
    float spot=pow(max(dot(normalize(l-rd),n),0.),56.);
    vec3 key=vec3(1.55,1.15,.91)*sh*max(0.,dot(n,l));
    vec3 fill=vec3(.12,.18,.31)*(.65+.35*n.z);
    vec3 c=base*(key+fill*ao)+gloss*(strip+panelLight+3.*sh*spot);
    float leaf=h.y==7.?1.:.36+.64*valueNoise(st*135.);
    vec3 metal=vec3(1.,.51,.103)*(.095+.26*key+leaf*(4.7*strip+1.25*panelLight+5.*spot*sh));
    // Oblique window light falls off across the tabletop.
    float beam=.49+.51*exp(-.63*pow(abs(p.x*.66-p.y-.27),2.));
    return mix(c,metal,foil)*beam*ao*exp(-.43*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    fold();
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 delta=mat2(.5,-.25,.25,.5)*(vec2(i%2,i/2)-.5);
        vec2 uv=(2.*(fragCoord+delta)-iResolution.xy)/iResolution.y;
        c+=.25*tonemapAgX(photo(uv)*1.2);
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
