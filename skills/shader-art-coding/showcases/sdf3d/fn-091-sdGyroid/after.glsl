// THE NIGHT NURSERY | lantern morels
// @render time=0.45
const float frequency=17.5;
const float wall=.031;
float phase;
float sizeAt(vec3 p){return p.x>.19?.66:(p.x< -1.06?.39:1.);}
vec3 localP(vec3 p,float s){
    p-=s>.9?vec3(-.394,-1.16,0):s>.6?vec3(.54,-1.04,.24):vec3(-1.29,-1.25,.06);
    p/=s;
    p.x+=p.y*(s>.9?.093:s>.6?-.18:.14)+.033*sin(p.y*3.+s);
    p.y-=1.41;
    return p;
}
float envelope(vec3 q){
    return length(q*vec3(1.,.62,1.))-.487+.084*q.y+.018*sin(q.y*9.+q.x*5.)*sin(q.z*10.+q.x*6.);
}
float pulse(vec3 q,float s){
    float v=.5+.5*cos(phase-3.9*q.y+6.*s+q.x);
    return v*v*v;
}
float bed(vec3 p){
    return p.y+1.14-.105*p.x+.28*p.z*p.z;
}
vec2 map(vec3 p){
    float s=sizeAt(p);
    vec3 q=localP(p,s);
    // Smooth intersection rolls the exposed lips of the sheet.
    float b=envelope(q)+.006*sin(q.x*42.)*sin(q.y*39.)*sin(q.z*42.);
    vec3 w=q+.048*sin(q.zxy*6.+s*8.)+.012*sin(q.yzx*16.);
    w.y*=.81;
    float sheet=sdGyroid(w+s,frequency,wall+.004*sin(q.z*17.+q.x*13.));
    float h=max(.0,.026-abs(sheet-b));
    float cap=max(sheet,b)+h*h/.104;
    vec2 a=q.xz+.004*sin(q.zx*87.+q.y*4.);
    float stem=max(length(a)-.139-.052*q.y*q.y-.014*sin(q.y*9.),q.y+.46);
    vec2 d=vec2(min(cap,stem)*s,stem<cap?2.:1.);
    d.x=min(d.x,.032+min(abs(p.x-.19),abs(p.x+1.06)));
    float y=bed(p);
    if(y<.48 && y>-.05){
        float soil=y-.15*valueNoise(p*vec3(3,2,4))-.062*valueNoise(p*vec3(17,6,17))-.037*valueNoise(p*vec3(68,12,68));
        if(soil<d.x)d=vec2(soil*.63,3.);
        vec2 cell=floor(p.xz*8.);
        vec3 r=hash33(vec3(cell,17));
        vec2 m=(fract(p.xz*8.)-.5)*.125;
        float top=.123+.285*r.x*r.x;
        // Keep each fruiting stalk inside its own patch, clear of the stipes.
        vec3 root=vec3((cell.x+.5)*.125,-.95,(cell.y+.5)*.125);
        float rs=sizeAt(root);
        if(r.z<.28 || length(localP(root,rs).xz)*rs<.27*rs+.04)top=.055;
        m+=.043*(r.yz-.5)+y*vec2(.048*sin(9.*r.z)+.018*sin(phase+4.*p.x),.038*cos(6.*r.y));
        float stalk=max(length(m)-.0035,abs(y-top*.5)-top*.5);
        float bud=length(vec3(m,(y-top)*.5))-.009*(.85+.44*r.z);
        float sprout=min(stalk,bud);
        // Bound the step into adjacent patches even when this one is empty.
        sprout=min(sprout,.006+.125*min(.5-abs(fract(p.x*8.)-.5),.5-abs(fract(p.z*8.)-.5)));
        if(sprout<d.x)d=vec2(sprout,bud<stalk?5.:4.);
    }
    if(y<=-.05)return vec2(y,3.);
    d.x=min(d.x,max(.025,(y-.43)*.55));
    return d;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(.00065,0);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
}
// Defocused cedar grove
vec3 grove(vec2 uv){
    vec2 a=uv+vec2(.19*uv.y,0);
    float haze=exp(-1.45*length(uv-vec2(-1.,.74)));
    float wood=valueNoise(a*vec2(4.,.46))*.72+.28*valueNoise(a*vec2(14.,2.));
    vec3 c=vec3(.004,.012,.02)+vec3(.26,.53,.59)*haze*wood*wood;
    for(int i=0;i<74;i++){
        vec3 h=hash33(vec3(i,14,31));
        vec2 pt=h.xy*vec2(4.,2.)-vec2(2.,.84);
        float d=length(uv-pt);
        float radius=.014+.12*h.z;
        c+=vec3(.77,.91,.65)*(1.-smoothstep(radius*.64,radius+.023,d))*haze*h.y*wood;
    }
    float mist=valueNoise(uv*3.+vec2(0.,.07*sin(phase)));
    return c*smoothstep(-1.1,.22,uv.y)+vec3(.014,.043,.038)*mist*exp(-5.*abs(uv.y+.48));
}
// Sparse spore clouds lofted from the two open crowns. Fade each cohort
// at both ends of its flight so the wrapped age has no visible seam.
vec3 spores(vec2 uv){
    vec3 c=vec3(0);
    for(int j=0;j<54;j++){
        vec3 seed=hash33(vec3(j,45,8));
        float age=fract(phase/6.2831853+seed.x);
        vec2 a=j<26?vec2(-.48,.72):vec2(.65,.26);
        a+=vec2((seed.y-.5)*.32+age*(.34+seed.z*.41),age*(.47+seed.y*.37));
        a.y+=.034*sin(phase+seed.y*13.);
        float d=length(uv-a);
        float r=.002+seed.z*seed.z*.009;
        float k=smoothstep(.0,.24,age)*(1.-smoothstep(.46,1.,age));
        c+=vec3(1.,.52,.145)*k*(.62*(1.-smoothstep(.0,r+.004,d))+.069*exp(-68.*d));
    }
    return c;
}
vec3 scene(vec2 uv,vec2 aperture,vec3 forest){
    vec3 ro=vec3(aperture,5.6),rd=normalize(vec3(uv.x,uv.y-.045,-4.42)-vec3(aperture*.84,0));
    float t=4.08;
    vec2 hit;
    // Integrate a thin scattering halo in front of the luminous walls.
    float halo=0.;
    for(int i=0;i<320;i++){
        vec3 pos=ro+rd*t;
        hit=map(pos);
        float scaleHere=sizeAt(pos);
        vec3 nearQ=localP(pos,scaleHere);
        float gap=max(0.,envelope(nearQ));
        float falloff=smoothstep(.0,.147,min(abs(pos.x-.19),abs(pos.x+1.06)));
        halo+=min(hit.x*.75,.19)*exp(-9.*gap)*(.048+pulse(nearQ,scaleHere))*falloff;
        if(hit.x<.00046||t>7.25)break;
        t+=hit.x*.75;
    }
    vec3 air=vec3(.155,.035,.004)*halo;
    if(hit.x>=.00046||t>7.25)return forest+air;
    vec3 p=ro+rd*t,n=normalAt(p);
    float s=sizeAt(p);
    vec3 q=localP(p,s);
    vec3 l=normalize(vec3(-.78,1.,-.49));
    float sh=1.,r=.009;
    for(int i=0;i<36;i++){
        float d=map(p+n*.003+l*r).x;
        sh=min(sh,7.*d/r);
        if(sh<.01||r>1.)break;
        r+=clamp(d,.003,.09);
    }
    sh=clamp(sh,0.,1.);
    float ao=clamp(.08+3.*map(p+n*.15).x+8.*map(p+n*.049).x+21.*map(p+n*.014).x,.08,1.);
    float grain=valueNoise(p*135.);
    float fleck=valueNoise(p*47.);
    float power=pulse(q,s);
    vec3 honey=vec3(1.,.215,.023);
    vec3 base=vec3(.55,.206,.048);
    vec3 lum=vec3(0);
    if(hit.y==1.){
        float depth=-envelope(q);
        base*=mix(vec3(1.22,1.6,2.),vec3(.45,.22,.13),smoothstep(-.01,.037,depth));
        lum=honey*(.3+4.1*power)*smoothstep(.0,.165,depth)*(.54+.7*fleck);
        lum+=vec3(.29,.043,.004)*power;
        float lip=exp(-105.*abs(depth-.014));
        lum+=vec3(.46,.118,.009)*lip*(power+.17)*(.5+grain);
        base*=.56+.89*fleck;
    }else if(hit.y==2.){
        float fiber=valueNoise(q*vec3(145,9,145));
        base=vec3(.85,.63,.36)*(.26+.96*fiber);
        lum=honey*(.16+.53*power)*exp(4.4*(q.y+.47));
    }else{
        base=mix(vec3(.033,.044,.009),vec3(.32,.42,.055),fleck*fleck);
        if(hit.y==5.)base=vec3(.52,.19,.036);
        float spill=0.;
        for(int j=0;j<3;j++){
            float sizeJ=j==0?1.:j==1?.66:.39;
            vec3 offset=localP(p,sizeJ);
            spill+=exp(-4.1*length(offset.xz))*(.24+pulse(vec3(offset.x,-.52,offset.z),sizeJ));
        }
        lum=vec3(1.,.33,.035)*.56*spill*(.24+ao)*(.4+grain);
    }
    vec3 key=vec3(4.,5.,5.3)*sh;
    vec3 lighting=vec3(.145,.206,.25)*(.65+.35*n.y)+key*max(0.,dot(n,l));
    float spec=pow(max(0.,dot(n,normalize(l-rd))),32.);
    vec3 c=base*(.45+.72*grain+.32*fleck)*ao*lighting+lum;
    c+=key*spec*.24*(grain+.1);
    c+=vec3(.19,.28,.36)*pow(clamp(1.+dot(n,rd),0.,1.),3.)*ao*max(0.,n.y+.3);
    vec3 edgeLight=normalize(vec3(1.,.32,-.48));
    float edge=max(0.,dot(n,edgeLight));
    c+=vec3(.15,.24,.29)*ao*edge*edge*(.35+grain)*smoothstep(.0,.52,1.+dot(n,rd));
    return mix(c,forest,smoothstep(5.9,7.25,t))+air;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0),forest=grove(uv)+spores(uv);
    for(int i=0;i<9;i++){
        vec2 h=(vec2(i%3,i/3)-1.)*.667;
        c+=tonemapAgXPunchy(scene(uv+h/iResolution.y,vec2(-h.y,h.x)*.055,forest)*1.66);
    }
    fragColor=vec4(linearToSrgb(c/9.)+ditherTPDF(fragCoord,0),1.);
}
