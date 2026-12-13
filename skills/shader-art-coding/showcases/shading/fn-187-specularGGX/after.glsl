// Nocturne • steel blue ink, two-tone gold and black hard rubber
// @render time=0.09
const float cycle = 3.0;
const float polishR = .235;
const vec3 gold = vec3(.98,.543,.164);
const vec3 platinum = vec3(.73,.76,.8);
const vec3 V = vec3(0,0,1);
float t;
vec3 key;
float sqrN(float a){return a*a;}
float bell(float x){return exp(-x*x);}
float strip(float x,float w,float blur){
    return 1.0-smoothstep(w-blur,w+blur,abs(x));
}
float segN(vec2 p,vec2 a,vec2 b){
    vec2 ab=b-a;
    return length(p-a-ab*clamp(dot(p-a,ab)/dot(ab,ab),0.,1.));
}
// Reflection of large studio cards. The smaller traveling lamp and
// cold kicker are evaluated independently at every surface sample.
vec3 studio(vec3 n,float rough,vec3 f0){
    vec3 r=reflect(-V,n);
    float s=r.y+.29*r.x+.112*sin(t);
    float blur=rough*rough;
    vec3 env=vec3(.018,.019,.024);
    env+=vec3(.83,.94,1.16)*strip(s+.68,.22,blur*1.8)*(.42+.56*r.z);
    env+=vec3(1,.89,.73)*(strip(s-.74,.128,blur)+.56*strip(s-.48,.033,blur));
    env+=vec3(.57,.41,.29)*bell((s+.17)*5.)*smoothstep(-.34,.36,r.x);
    env+=vec3(.28,.34,.43)*smoothstep(.69,1.,-r.x);
    vec3 col=fresnelSchlick(n.z,f0)*max(env,vec3(.0));
    col+=vec3(1.,.91,.77)*.24*specularGGX(n,V,key,rough,f0);
    col+=vec3(.6,.77,1.)*.32*specularGGX(n,V,normalize(vec3(-.36,-1.54,.19)),rough+.036,f0);
    return col;
}
float shoulder(float x){
    float a=.042+.112*x+.115*x*x;
    float b=.398+.178*exp(-4.4*max(x-1.73,-.14));
    return min(a,b)-.032*pow(max(0.,1.-abs(a-b)/.128),2.);
}
float rimD(vec2 p){
    return min(shoulder(p.x)-abs(p.y),p.x);
}
float vent(vec2 p){
    return length((p-vec2(1.012,0))*vec2(1.12,1))-.081;
}
// Hallmark runs across the nib. Coordinates read upward toward the section.
float mark18(vec2 p){
    vec2 q=vec2(-p.y,p.x-1.503);
    vec2 u=q+vec2(.123,0);
    float d=segN(u,vec2(0,-.064),vec2(0,.064));
    d=min(d,segN(u,vec2(-.028,.04),vec2(0,.064)));
    d=min(d,segN(u,vec2(-.029,-.064),vec2(.029,-.064)));
    q.x+=.014;
    d=min(d,abs(length(vec2(q.x,abs(q.y)-.032))-.033));
    q.x-=.105;
    d=min(d,segN(q,vec2(0,-.064),vec2(0,.064)));
    d=min(d,segN(q,vec2(0,-.004),vec2(.066,.065)));
    return min(d,segN(q,vec2(.023,.019),vec2(.068,-.064)));
}
float filigree(vec2 p){
    float x=p.x,y=abs(p.y),a=rimD(p),b=vent(p);
    float line=min(abs(a-.039),abs(a-.099));
    float wave=.019*sin(84.*x+11.*y);
    line=min(line,abs(abs(a-.069)-abs(wave))+.0015);
    line=max(line,max(.46-x,.021-y));
    line=min(line,abs(b-.034));
    if(x>1.12){
        float arc=length((p-vec2(1.51,0))*vec2(1.32,1.));
        line=min(line,abs(arc-.213));
        line=min(line,abs(arc-.237));
        line=min(line,mark18(p));
        // Fan of tapered flutes cut into the shoulders.
        vec2 u=vec2(x-1.51,y);
        float angle=atan(u.y+.0001,u.x);
        float fan=abs(sin(angle*24.))*length(u)/24.;
        line=min(line,max(fan,max(.156-b,max(.253-arc,.128-a))));
    }
    return line;
}
float heightN(vec2 p){
    float a=rimD(p);
    float d=min(a,min(vent(p),max(abs(p.y)-.006, p.x-1.01)));
    return -.024*exp(-max(0.,d)*62.)-.006*bell(filigree(p)/.007);
}
vec3 nib(vec2 p){
    vec2 e=vec2(.002,0);
    vec2 g=vec2(heightN(p+e)-heightN(p-e),heightN(p+e.yx)-heightN(p-e.yx))/.004;
    float a=rimD(p),b=vent(p),cut=filigree(p);
    vec2 u=p+vec2(.0,.006*p.x*p.x);
    vec3 grain=valueNoiseD(u*vec2(11.,315.));
    float patina=valueNoise(p*13.)*.6+valueNoise(p*37.)*.4;
    float scratch=smoothstep(.77,.96,valueNoise((p+vec2(0,.091*p.x))*vec2(7.,190.)));
    float inlay=smoothstep(.096,.101,a)*smoothstep(.03,.038,b)*smoothstep(.47,.48,p.x);
    float seal=length((p-vec2(1.51,0))*vec2(1.32,1.));
    inlay*=smoothstep(.21,.216,seal);
    vec3 f=mix(gold,platinum,inlay);
    float z=sqrt(max(.12,1.-sqrN(p.y/.639)));
    vec2 slope=vec2(-.31+.097*p.x-.072*cos(4.*p.x),p.y/(.639*z));
    slope+=.015*valueNoiseD(p*7.).yz+vec2(.003,.016)*grain.yz;
    vec3 n=normalize(vec3(slope-g,1));
    float rough=polishR+.066*(grain.x-.5)+.093*(patina-.5)+.09*scratch+.045*inlay;
    vec3 c=studio(n,rough,f);
    c*=1.-.73*bell(cut/.005);
    c*=.27+.73*smoothstep(0.,.104,2.01+.21*p.y*p.y-p.x);
    return c;
}
vec3 section(vec2 p,float x){
    float y=p.y;
    float band=min(abs(x-.059)-.033,abs(x-.146)-.009);
    float fluting=max(0.,1.-x/.34);
    float r=.527+.048*fluting*fluting;
    float z=sqrt(max(.002,1.-sqrN(y/r)));
    float bevel=.9*exp(-max(0.,x)*39.)+.42*exp(-abs(band)*190.)*sign(band);
    vec3 n=normalize(vec3(-.18-bevel-.25*fluting,y/r,z));
    float stria=valueNoise(p*vec2(233,6));
    vec3 c=studio(n,.205+.08*stria,band<0.?gold:vec3(.041));
    return c*(1.-.62*bell(band/.004))+.002;
}
// Pressure and path vary together along a cubic. Return signed
// edge distance and the local gradient for the liquid meniscus.
vec3 stroke(vec2 p,vec2 a,vec2 b,vec2 c,vec2 d,vec2 widths){
    vec3 best=vec3(10,0,0);
    vec2 prev=a;
    for(int i=1;i<=32;++i){
        float f=float(i)/32.,s=1.-f;
        vec2 pt=s*s*s*a+3.*s*f*(s*b+f*c)+f*f*f*d;
        vec2 v=pt-prev;
        float h=clamp(dot(p-prev,v)/dot(v,v),0.,1.);
        vec2 delta=p-prev-h*v;
        float radius=mix(widths.x,widths.y,smoothstep(.0,1.,(float(i)-1.+h)/32.));
        float dist=length(delta)-radius;
        if(dist<best.x)best=vec3(dist,delta/max(length(delta),.001));
        prev=pt;
    }
    return best;
}
vec3 closer(vec3 a,vec3 b){return a.x<b.x?a:b;}
vec3 paper(vec2 uv,vec2 p){
    float x=p.x,y=p.y;
    vec3 fine=valueNoiseD(uv*vec2(186,261));
    float rag=.45*valueNoise(uv*43.)+.33*fine.x+.22*valueNoise(uv*vec2(49,370));
    vec3 c=vec3(.89,.77,.56)*(.47+.28*rag+.081*fine.y+.055*valueNoise(uv*vec2(290,77)));
    float offset=(.23+.091*sin(t))*x;
    float shade=1.-smoothstep(-.065*max(x,0.),.048+.34*max(x,0.),abs(y+offset)-.187*x);
    shade*=smoothstep(-.084,.13,x);
    vec3 ink=stroke(uv,vec2(-2.,-.43),vec2(-.48,.06),vec2(-.55,.97),vec2(-1.03,.65),vec2(.012,.035));
    ink=closer(ink,stroke(uv,vec2(-1.03,.65),vec2(-1.53,.32),vec2(-1.22,-.95),vec2(-.69,-.52),vec2(.035,.077)));
    ink=closer(ink,stroke(uv,vec2(-1.97,-.85),vec2(-1.44,-.81),vec2(-.99,-.04),vec2(-.39,.016),vec2(.037,.004)));
    for(int i=0;i<11;i++){
        vec2 h=hash22(vec2(float(i),6.));
        vec2 d=uv-vec2(-.55,-.75)-(h-.5)*vec2(.74,.24);
        float r=.006+.039*pow(h.y,4.);
        ink=closer(ink,vec3(length(d)-r,d/max(.001,length(d))));
    }
    float edge=ink.x+(rag-.5)*.012;
    if(edge<.014){
        float pool=bell(length(p)/.124);
        float lip=exp(min(0.,ink.x)*69.);
        vec2 slope=ink.yz*.56*lip+.022*fine.yz;
        slope+=pool*(vec2(.912*p.x-.410*p.y,.410*p.x+.912*p.y)*2.8+.076*sin(2.*t+length(p)*62.));
        vec3 n=normalize(vec3(mat2(.912,-.410,.410,.912)*slope,1));
        vec3 wet=vec3(.001,.022,.045)*(.28+rag+.38*lip)+studio(n,.225-.047*pool,vec3(.026));
        // Long skylight reflected by the domed shoulders of the stroke.
        wet+=vec3(.29,.52,.76)*bell((slope.y+.27-.041*cos(t))*13.)*(.2+.8*rag);
        c=mix(wet,c,smoothstep(-.003,.003,edge));
    }
    c*=mix(vec3(1),vec3(.085,.094,.12),shade);
    c*=.17+1.25*bell(1.12*(uv.x+.42+.36*uv.y))*bell(.79*(uv.y+.19));
    return c;
}
vec3 scene(vec2 uv){
    vec2 p=mat2(.912,-.410,.410,.912)*(uv+vec2(.69,.52));
    float x=p.x,y=p.y;
    float barrel=x-2.01-.21*y*y;
    if(barrel>0. && abs(y)<.527+.048*sqrN(max(0.,1.-barrel/.34)))return section(p,barrel);
    // Split iridium tipping with a film of ink along the lower lip.
    vec2 tip=p*vec2(.76,1.);
    if(length(tip)<.049){
        if(abs(y)<.0045)return vec3(.001,.005,.012);
        vec3 n=normalize(vec3(tip-vec2(.009,.013*sign(y)*bell((abs(y)-.0045)/.007)),
                              sqrt(max(.00001,.049*.049-dot(tip,tip)))));
        float coat=smoothstep(-.032,-.017,y+.17*x);
        return studio(n,.31,mix(vec3(.025),platinum,coat));
    }
    if(rimD(p)>0.){
        if(vent(p)<0. || (x<1.012 && abs(y)<.006))
            return vec3(.001,.004,.008)+vec3(.08,.17,.21)*bell((vent(p)+.016)*160.)*smoothstep(-.03,.06,y);
        return nib(p);
    }

    return paper(uv,p);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    t=6.2831853*fract(iTime/cycle);
    key=normalize(vec3(-.55+.24*cos(t),1.32*sin(t),1));
    vec3 col=vec3(0);
    vec2 center=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float focus=.8*center.x+.52*center.y;
    float blur=.0012+.013*sqrN(max(0.,abs(focus)-.59))+.024*sqrN(max(0.,center.y-center.x*.58-.44));
    for(int i=0;i<25;i++){
        vec2 off=(vec2(i%5,i/5)-2.)/5.;
        float a=float(i)*2.399963;
        vec2 iris=sqrt((float(i)+.5)/25.)*vec2(cos(a),sin(a));
        vec2 uv=center+2.*off/iResolution.y+blur*iris;
        col+=tonemapAgXPunchy(scene(uv));
    }
    fragColor=vec4(linearToSrgb(col/25.)+ditherTPDF(fragCoord,0),1);
}
