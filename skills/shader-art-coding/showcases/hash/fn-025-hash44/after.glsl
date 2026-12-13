// Tidal lace | sea nettle in a shaft of light
// @render time=1.2
#define PALE 0
#define AA 2
#define THREADS 88
#define FOLDS 6
const float turnJ=6.283185307;
float px;
float sqJ(float x){return x*x;}
float G(float x){return exp(-x*x);}
float maskJ(float d,float w){return 1.-smoothstep(-w,w,d);}
float tissue(vec2 q){return valueNoise(q)*.55+valueNoise(q*2.17)*.3+valueNoise(q*4.23)*.15;}
vec3 sea(vec2 p,float t){
    vec2 s=vec2((p.x-.72)/(2.2-p.y),.044*cos(t));
    float light=.25+.53*valueNoise(s*vec2(5,1))+.063*tissue(s*vec2(23,1));
    light*=.48+.67*G((s.x+.52)*1.92);
    light+=.09*tissue(p*2.+.12*sin(t));
    vec3 c=vec3(.003,.048,.084)*exp(1.04*p.y+.06*p.x)*(.04+light*light);
    for(int j=0;j<7;j++){
        float k=float(j);
        vec2 q=p*(2.1+2.7*k)+.29*vec2(cos(t+k),sin(t+k));
        vec4 r=hash44(vec4(floor(q),k,42));
        float l=length(fract(q)-.17-.66*r.xy);
        float w=.012+.072*pow(r.z,3.);
        c+=vec3(.33,.8,1.)*G(l/w)*(.011+.42*pow(r.w,7.))*.015/w*(1.-smoothstep(.12,.17,l));
    }
    return c;
}
float radiusJ(float t){return .558+.051*cos(t)-.014*cos(2.*t);}
float wake(float h,float t){
    return -.34*h*h/(.7+h)+.052*h*sin(3.8*h-t);
}
// Strands follow the earlier bell displacement farther downstream.
vec3 fringe(vec3 c,vec2 p,float t,float side){
    for(int i=0;i<THREADS/2;i++){
        float j=float(i);
        vec4 r=hash44(vec4(j,side,3,9));
        float a=3.141593*((j+.87*r.x)*2./float(THREADS));
        float root=(.573-.079*cos(t))*.181*side*sin(a);
        float h=max(0.,-p.y-root);
        float L=.62+1.43*r.y;
        if(h>L||p.y>.16)continue;
        float u=h/L;
        float f=t-4.6*h;
        float X=cos(a)*radiusJ(f)*(.991-.59*u)
              +wake(h,t)+.076*h*sin(f+6.*r.z)+.019*h*sin(14.*h-t+a*5.);
        float slope=cos(a)*((.2346*sin(f)-.1288*sin(2.*f))*(.991-.59*u)-.59*radiusJ(f)/L)-.34*h*(1.4+h)/sqJ(.7+h)
          +.052*(sin(3.8*h-t)+3.8*h*cos(3.8*h-t))
          +.076*(sin(f+6.*r.z)-4.6*h*cos(f+6.*r.z))
          +.019*(sin(14.*h-t+a*5.)+14.*h*cos(14.*h-t+a*5.));
        float gap=abs(p.x-X)*inversesqrt(1.+slope*slope);
        float w=(.0011+.003*r.w)*(1.-.72*u*u);
        float blur=px*.57+(side<0.?.0028:.00035)*sin(a);
        float m=maskJ(gap-w,blur)*min(1.,w/blur)*(1.-smoothstep(.8,1.,u))
            *smoothstep(-.034,.0,-p.y-root);
        float beads=.65+.35*sin(h*(126.+61.*r.z)+a);
        vec3 strand=mix(vec3(.23,.64,.89),vec3(1.,.49,.16),r.x*r.x);
        c=mix(c,strand*(.17+.76*r.w)*beads,m*(.62+.2*side));
    }
    return c;
}
// A stack of fluted semi-transparent skirts around each feeding arm.
vec3 arms(vec3 c,vec2 p,float t){
    float h=max(0.,-p.y);
    for(int j=0;j<6;j++){
        float k=float(j);
        vec4 seed=hash44(vec4(k,1,3,9));
        float u=h/(.78+.94*seed.x);
        if(u>=1.)continue;
        float a=h*(6.+2.*seed.z)-t+4.*k;
        float X=wake(h,t)+(.335*cos(k*2.4)+.085*sin(a))*(1.-.33*u)+.023*sin(2.7*h*6.-t+k);
        float width=(.084+.041*seed.y)*(1.-u*u)*(.85+.15*cos(2.*a));
        if(abs(p.x-X)>width*1.85+px)continue;
        float occlusion=(.18+.82*smoothstep(.05,.42,h))*(.21+.156*k);
        float across=(p.x-X)/max(width,.0001);
        // The thicker midrib absorbs transmitted light. Upper folds catch the key.
        occlusion*=.54+.72*G((across+.72)*1.45)+.14*sin(2.*a);
        c*=1.-.48*G((across-.45)*1.36)*maskJ(p.y,.085)*(1.-smoothstep(.72,1.,u));
        for(int i=0;i<FOLDS;i++){
            vec4 r=hash44(vec4(k,i,4,1));
            float phase=6.28*r.x;
            float wave=(23.+17.*r.y)*h+phase-t+.95*sin(13.*h-t+k);
            float edge=sin(wave)+.29*sin(wave*3.+phase)+.11*sin(wave*5.+phase);
            float offset=.55*cos(phase+a)+.19*edge;
            float l=across-offset;
            float rough=tissue(vec2(l*3.+phase,h*38.+k));
            float b=.42+.19*cos(wave)+.18*(rough-.5);
            float d=(abs(l)-b)*width;
            float blur=.002+.006*sqJ(1.-.2*k);
            float m=maskJ(d,px+blur)*(1.-smoothstep(.84,1.,u));
            float glint=G(d/(px+blur))*.004/(.002+blur);
            float pleat=.5+.5*sin(2.*wave+5.*l+rough*4.);
            vec3 base=mix(vec3(.12,.015,.019),vec3(1.36,.38,.14),rough);
            vec3 col=base*(.27+.81*pleat*pleat)+vec3(1.96,1.41,.94)*glint*(.22+rough);
            c=mix(c,col*occlusion,.72*m*maskJ(p.y-.043,.081));
        }
    }
    return c;
}
// Projected hemispherical shell. Far rim is visible through the near one.
vec3 hood(vec3 c,vec2 p,float t,float side){
    vec2 q=p/vec2(radiusJ(t),.573-.079*cos(t));
    float y=q.y;
    float z=sqrt(max(0.,1.-q.x*q.x));
    float l=length(vec2(q.x,max(y,0.)));
    if(l>1.04)return c;
    float n=sqrt(max(.0,1.-l*l));
    float a=atan(q.x,n+.0001)+.045*sin(t);
    float ang=a*16.+.37*sin(5.*a+2.*y)+.35*y;
    float fold=cos(ang*2.)*smoothstep(.0,.23,z);
    float rim=-side*.181*z+.024*fold+.006*sin(5.*ang)*z;
    float dy=y-rim;
    float field=l-1.-.009*fold*(1.-smoothstep(.0,.6,y));
    float aa=px*1.66;
    float hit=maskJ(field,aa)*maskJ(-dy,aa*1.5);
    float grain=tissue(q*43.);
    float cells=tissue(vec2(a*18.,y*8.));
    float A=ang+.41*(grain-.5)+.19*sin(17.*y+a*4.);
    float band=.5+.5*cos(A);
    float veins=(G(sin(A)*7.)+.42*G(sin(A*2.)*8.))*smoothstep(.05,.37,n);
    float ribs=smoothstep(.62,.91,band+.52*(cells-.54)-.29*y)*smoothstep(.0,.2,n);
    float lip=G((dy-.045)*19.);
    float edge=G(field*34.);
    float caustic=G((field+.076+.019*cells)*57.);
    vec3 ice=vec3(.36,.92,1.16);
    vec3 amber=vec3(1.69,.34,.059);
#if PALE
    amber=vec3(.41,1.08,1.4);
#endif
    vec3 nor=normalize(vec3(q.x+.045*sin(2.*ang)*n,max(0.,y),n+.001));
    float sun=max(0.,dot(nor,normalize(vec3(-.87,.41,.23))));
    float fres=pow(1.-n,2.);
    float shine=G((dot(nor,normalize(vec3(-.59,.72,.36)))-1.)*44.);
    vec3 shell=ice*(.022+.16*fres+.25*sun*sun)+amber*(.024+.34*ribs+.53*veins)*(.28+.86*cells);
    shell+=ice*(edge*1.27+caustic*.29+shine*.54);
    shell+=amber*(lip*(.64+.63*fold)+G(dy*98.)+G((dy-.13)*70.)*.4);
    shell+=ice*(.35*G((dy-.082)*68.)+1.04*G(dy*112.));
    shell*=.61+grain*.78;
    // Tiny pigmented nodules, carried by the expanding surface.
    vec2 uv=q*40.;
    vec4 spot=hash44(vec4(floor(uv),7,3));
    float node=length(fract(uv)-.26-.48*spot.xy);
    shell+=vec3(1.8,1.22,.69)*G(node/(.07+.13*spot.z))*smoothstep(.56,.94,spot.w)*(.26+band);
    return mix(c,c*vec3(.72,.78,.83)*(1.-.52*ribs-.33*lip)+shell*(side>0.?1.:.38),hit);
}
vec3 exposeJ(vec2 fragCoord){
    vec2 p=(2.*fragCoord-iResolution.xy)/iResolution.y;
    px=2./(float(AA)*iResolution.y);
    float t=turnJ*mod(iTime,3.)/3.;
    vec3 c=sea(p,t);
    float angle=.45+.035*cos(t);
    vec2 v=vec2(sin(angle),cos(angle));
    vec2 q=mat2(v,vec2(-v.y,v.x))*(p-vec2(.69,.135));
    // Forward impulse during contraction, relative to the tracking camera.
    q.y+=.058*cos(t-.28);
    c=hood(c,q,t,-1.);
    c=fringe(c,q,t,-1.);
    if(q.y<.17)c=arms(c,q,t);
    // Diffuse tissue connects the arms behind the transparent hood.
    vec2 b=q/vec2(radiusJ(t),.573-.079*cos(t));
    float sac=length(vec2(b.x*1.18,(b.y-.04)*1.86));
    float fleck=tissue(b*13.);
    float rim=sac+.26*(fleck-.5);
    vec3 innards=vec3(1.1,.22,.038)*(.16+fleck*fleck+.44*G((rim-.81)*16.));
    c=mix(c,innards,.81*maskJ(rim-.89,.14)*smoothstep(-.21,.17,b.y));
    c=fringe(c,q,t,1.);
    c=hood(c,q,t,1.);
    return tonemapACES(c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 delta=(vec2(i,j)+.5)/float(AA)-.5;
        sum+=exposeJ(fragCoord+delta);
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA)),1);
}
