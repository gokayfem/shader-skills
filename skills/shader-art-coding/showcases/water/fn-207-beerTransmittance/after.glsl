// Acacia | against the apiary window
// @render time=0.40
#define DEBUG_MODE 0 // 6 shows first-segment transmittance
const vec3 dye=vec3(1.25,5.25,23.);
const float eta=1.49;
float phase, lift;
mat3 basis;
vec3 center, spout;
vec3 localPos(vec3 p){return (p-center)*basis;}
float melt(float a,float b,float k){
    float h=max(0.,1.-abs(a-b)/k);
    return min(a,b)-.25*k*h*h;
}
float corner(vec2 d,float r){
    d+=r;
    return length(max(d,0.))+min(max(d.x,d.y),0.)-r;
}
float wood(vec3 q){
    float r=length(q.yz);
    float nearId=floor(q.x/.38+2.5);
    float disc=10.;
    for(int j=0;j<2;j++){
        float id=clamp(nearId+float(j),0.,5.);
        float x=(id-2.5)*.38;
        disc=min(disc,corner(vec2(abs(q.x-x)-.112,r-.596+.135*x*x),.046));
    }
    float core=corner(vec2(abs(q.x)-1.,r-.33),.09);
    float stem=r-.166-.016*cos(4.*q.x)-.028*exp(-110.*(q.x-1.38)*(q.x-1.38))-.072*smoothstep(1.8,3.4,q.x);
    return melt(min(core,disc),max(stem,-q.x),.06);
}
float sq(float x){return x*x;}
float syrup(vec3 p){
    vec3 q=localPos(p);
    float a=sign(q.x)*melt(abs(q.x),.95,.10);
    float sag=.5+.5*sin(phase+3.*a);
    float low=smoothstep(.15,.74,-q.y);
    float r=.732-.128*a*a+(.032-.018*low)*cos(a*16.535+3.14159+.65*sin(phase+q.y*5.+a*4.));
    r+=.016*sin(q.y*5.+a*7.+phase)+low*(.065+.072*sag)+.011*sin(q.z*9.+a*6.-phase);
    float d=corner(vec2(abs(q.x)-1.224,length(q.yz)-r),.182);
    // Meniscus climbs the spindle at the wet/dry transition.
    d=melt(d,corner(vec2(abs(q.x-1.16)-.185,length(q.yz)-.201),.058),.119);
    vec3 s=p-spout;
    s.x+=.025*sin(phase+s.y*3.);
    float w=.092+.012*cos(s.y*8.+phase*2.)+.177*exp(min(0.,s.y*4.));
    float strand=max(length(s.xz)-w,s.y);
    vec3 drop=q-vec3(.36,-.82-.065*sag,.135);
    drop.x-=.27*drop.y;
    d=melt(d,length(drop)-.147,.17);
    return melt(d,strand,.31);
}
vec3 normAt(vec3 p,bool dry){
    vec2 e=vec2(.001,0.);
    vec3 g;
    for(int i=0;i<3;i++){
        vec3 b=vec3(0);b[i]=e.x;
        g[i]=dry?wood(localPos(p+b))-wood(localPos(p-b)):syrup(p+b)-syrup(p-b);
    }
    return g/max(.000001,length(g));
}

float windowPane(vec2 uv,vec2 size,float blur){
    vec2 d=abs(uv)-size;
    return 1.-smoothstep(-blur,blur,max(d.x,d.y));
}
vec3 studio(vec3 r){
    vec3 c=vec3(.009,.014,.018);
    vec2 uv=r.xz/max(.001,r.y);
    float pane=windowPane(uv+vec2(.65,-.42),vec2(.34,.44),.045);
    pane*=smoothstep(.009,.04,abs(uv.x+.56));
    c+=pane*vec3(21.,24.,26.);
    c+=vec3(5.,3.,1.)*windowPane(uv-vec2(1.6,.3),vec2(.1,.96),.085);
    c+=vec3(.37,.21,.09)*exp(-42.*sq(r.y+.86));
    c+=vec3(.24,.15,.08)*smoothstep(.15,.96,-r.z)+vec3(3.5,3.,2.)*smoothstep(.925,.997,-r.z);
    c+=vec3(34.,21.,7.)*smoothstep(.96,.995,dot(r,normalize(vec3(-.78,.26,-.84))));
    c+=vec3(10.,6.,2.)*smoothstep(.964,.99,dot(r,normalize(vec3(1.,-.23,-.78))));
    c+=vec3(4.,5.,6.)*smoothstep(.99,.999,dot(r,normalize(vec3(-1.,.24,.2))));
    c+=vec3(1.,.65,.36)*windowPane(r.xy-vec2(.38,.21),vec2(.046,.52),.035)*smoothstep(.4,.7,r.z);
    return c;
}
vec3 timber(vec3 p){
    vec3 q=localPos(p),n=normAt(p,true);
    float rings=length(q.yz+vec2(.24,.32))+.036*valueNoise(q*5.);
    q.yz+=.011*sin(q.x*3.+q.zy*6.)+.003*valueNoise(q*12.);
    float grain=valueNoise(vec3(8.,122.,122.)*q);
    float fiber=valueNoise(vec3(2.,36.,36.)*q);
    float bands=sin(136.*rings+fiber*3.);
    vec3 albedo=mix(vec3(.23,.069,.018),vec3(.98,.54,.19),clamp(.48*grain+.58*fiber+.18*bands,0.,1.));
    float pores=smoothstep(.68,.92,valueNoise(q*vec3(21.,113.,113.)));
    albedo*=1.-.45*pores;
    vec3 l=normalize(vec3(-.7,.89,.19));
    float key=max(0.,dot(n,l));
    float ao=clamp(wood(localPos(p+n*.12))/.12,.0,1.);
    float shadow=1.;
    for(int j=1;j<=7;j++){
        float t=.056*float(j);
        shadow=min(shadow,clamp(3.*wood(localPos(p+l*t))/t,0.,1.));
    }
    float wet=1.-smoothstep(1.33,1.41,q.x);
    return mix(.49,1.,smoothstep(1.24,1.61,q.x)+wet*(1.-smoothstep(1.17,1.34,q.x)))*albedo*(vec3(.115,.093,.065)*ao+shadow*key*vec3(1.85,1.6,1.23)+
        vec3(1.34,.73,.24)*max(0.,dot(n,normalize(vec3(.6,-.5,-.6)))))*mix(1.,.84,wet);
}
vec3 orchard(vec2 uv){
    vec2 a=uv*.94;
    float light=valueNoise(a*1.12+vec2(13.,0.))+.24*valueNoise(a*2.3);
    vec3 c=mix(vec3(.002,.005,.008),vec3(.029,.081,.075),smoothstep(.29,1.08,light));
    c+=vec3(.63,.21,.028)*exp(-1.6*length(uv+vec2(1.3,.68)));
    for(int i=0;i<42;i++){
        vec3 rnd=hash33(vec3(i,2,81));
        vec2 v=uv-(rnd.xy-.5)*vec2(6.,3.7);
        float d=length(v)-.036-.124*rnd.z;
        c+=vec3(1.,.62,.28)*(.018+.14*pow(rnd.z,6.))*(1.-smoothstep(-.105,.105,d));
    }
    return c*exp(-.15*dot(uv,uv));
}
vec3 photo(vec2 uv){
    vec3 p=vec3(uv,2.);
    vec3 v=vec3(0,0,-1);
    float h=1.,b=1.;
    for(int i=0;i<90;i++){
        h=syrup(p); b=wood(localPos(p));
        if(min(h,b)<.0006||p.z< -2.)break;
        p+=v*min(h,b)*.78;
    }
    if(min(h,b)>.001)return orchard(uv);
    if(b<h)return timber(p);
    vec3 n=normAt(p,false);
    vec3 ray=refract(v,n,1./eta);
    // Follow normalized interior rays until they meet timber or the sugar-air boundary.
    vec3 light=vec3(0),T=vec3(1),weight=vec3(1);
    float firstPath=0.;
    vec3 start=p;
    for(int bounce=0;bounce<3;bounce++){
        float path=.002;
        vec3 q=start;
        for(int i=0;i<96;i++){
            q=start+ray*path;
            b=wood(localPos(q)); h=-syrup(q);
            if(min(h,b)<.00035)break;
            path+=min(h,b)*.72;
        }
        vec3 segment=beerTransmittance(dye,path);
        if(bounce==0){ T=segment; firstPath=path; }
        weight*=segment;
        if(b<h){
            light+=weight*timber(q);
            break;
        }
        vec3 m=normAt(q,false);
        float fr=fresnelDielectric(clamp(dot(ray,m),0.,1.),eta,1.);
        if(fr<1.)light+=weight*(1.-fr)*studio(refract(ray,-m,eta));
        weight*=fr;
        if(weight.x<.018)break;
        ray=reflect(ray,m);
        start=q-.001*m;
    }
    float f=fresnelDielectric(max(0.,n.z),1.,eta);
#if DEBUG_MODE == 6
    return T;
#endif
    // Shallow air inclusions. Search the eight neighboring cells around
    // the refracted segment midpoint, fading near both material boundaries.
    vec3 u=localPos(p);
    vec3 dir=refract(v,n,1./eta)*basis;
    u+=vec3(.018*sin(phase+4.*u.y),.034*cos(phase+u.x),.012*sin(phase));
    for(int k=0;k<2;k++){
        float density=k==0?6.7:12.8;
        float reach=min(firstPath,.85/density);
        float fall=spout.y-p.y;
        bool flowing=fall>.405;
        vec3 samplePos=u;
        vec3 sampleDir=dir;
        if(flowing){
            samplePos=p-spout;
            samplePos.y+=phase*12./(6.2831853*density);
            sampleDir=refract(v,n,1./eta);
        }
        vec3 anchor=floor((samplePos+.5*reach*sampleDir)*density-.5);
        for(int j=0;j<8;j++){
            vec3 cell=anchor+vec3(j%2,(j/2)%2,j/4);
            vec3 key=cell;
            if(flowing)key.y=mod(key.y,12.);
            if(hash13(key+31.)<.54)continue;
            vec3 rnd=hash33(key+float(k)*43.);
            vec3 rel=(cell+.16+.68*rnd)/density-samplePos;
            float t=dot(rel,sampleDir);
            float radius=(.059+.108*pow(hash13(key),4.))/density;
            vec3 off=sampleDir*t-rel;
            float dist=length(off);
            if(dist<radius+.003 && t>0. && t<reach){
                vec3 nb=(off-sampleDir*sqrt(max(0.,radius*radius-dist*dist)))/radius;
                float rim=smoothstep(.53,.99,dist/radius);
                float spark=smoothstep(.55,.97,dot(nb,normalize(vec3(-.36,.72,.56))));
                vec3 foam=light*(.36+.63*rim)+vec3(2.8,1.8,.71)*(spark+.18*rim)*beerTransmittance(dye,t);
                float visible=smoothstep(.4*radius,1.5*radius,min(t,reach-t));
                visible*=smoothstep(.0,.10,abs(fall-.405));
                light=mix(light,foam,visible*(1.-smoothstep(radius-.003,radius+.003,dist)));
            }
        }
    }
    return mix(light,studio(reflect(v,n)),f);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    lift=sin(phase);
    vec3 x=normalize(vec3(1.,.32+.038*lift,-.54+.055*cos(phase)));
    vec3 z=normalize(cross(x,vec3(0,1,0)));
    basis=mat3(x,cross(z,x),z);
    center=vec3(-.19,.226+.108*lift,0);
    spout=center+basis*vec3(-.77,-.61,0.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(i%2,i/2)-.5;
        c+=.25*tonemapAgX(1.18*photo((uv+offset/iResolution.y)*1.52));
    }
    fragColor=vec4(linearToSrgb(c),1.);
}
