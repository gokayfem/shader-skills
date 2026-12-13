// AFTER THE SQUALL | Monstera adansonii, cloud forest
// @render time=0.5
#define DEBUG_MODE 0
const float BREEZE=.052;
const float WINDOW=.98;
const float EXPOSURE=1.10;
float grain(vec2 p){return valueNoise(p)-.5;}

float bell(float x){return exp(-x*x);}
vec3 grove(vec2 uv,float t){
    vec2 p=uv+vec2(.022*sin(t),.033*cos(t));
    float mist=valueNoise(p*1.95+3.5)+.38*grain(4.8*p)+.095*grain(p*11.);
    float sky=smoothstep(-.5,1.6,p.y+.5*p.x+.75*mist);
    vec3 col=mix(vec3(.001,.006,.009),vec3(.016,.11,.088),mist*mist);
    col+=sky*sky*vec3(.078,.195,.114)*(.3+mist);
    for(int i=0;i<5;i++){
        float k=float(i);
        vec2 u=p*(1.23+k*.63)+12.43*k+.058*sin(t+k);
        vec3 h=hash32(floor(u));
        float r=length(fract(u)-.38-.24*h.xy);
        float radius=.28-.03*k;
        float blur=.065+.025*cos(k*2.);
        float disc=1.-smoothstep(radius-blur,radius+blur,r);
        col+=mix(vec3(.09,.32,.21),vec3(1.9,1.55,.76),sky*sky)*disc*pow(h.z,10.)*(.12+sky);
    }
    return col;
}
float spanLeaf(float x){
    float a=clamp(x/1.47,-1.,1.);
    return .656*sqrt(1.-a*a)*(1.-.39*a-.19*a*a);
}
// y is measured away from the midrib. k indexes the spaces between ribs.
float blade(vec2 p,out vec4 ribs){
    float y=abs(p.y);
    float x=p.x+.134*bell(y/.152)*smoothstep(.9,1.4,-p.x);
    float s=p.y<0.?-1.:1.;
    float u=(p.x-y*(.46+.52*y)-.055*s)/.329;
    float k=floor(u);
    float f=fract(u);
    vec3 h=hash32(vec2(k+19.,s));
    float w=spanLeaf(x);
    float a=max(y-w,abs(x)-1.47);
    a+=smoothstep(.0,.12,w)*(.012*sin(11.*p.x+2.*s)+.027*grain(p*9.)+.008*grain(p*34.));
    float root=(k+.5)*.329+.055*s;
    // Solve for the end of this arch on the outer margin.
    float lo=0.,hi=.76;
    for(int i=0;i<8;i++){
        float m=.5*(lo+hi);
        if(m<spanLeaf(root+m*(.46+.52*m)))lo=m;else hi=m;
    }
    float v=y/max(hi,.01);
    float longAxis=.21+.145*h.y;
    float z=(v-.47-.11*(h.z-.5))/longAxis;
    float taper=clamp(1.+.22*z,.65,1.25);
    float across=(f-.5+.04*sin(7.*v+h.y*4.)+.075*(h.x-.5))/(.21+.145*h.x);
    float b=(length(vec2(across/taper,z))-WINDOW)*.083+.009*grain(p*21.)+.003*grain(p*65.);
    if(k< -4.||k>2.)b=1.;
    ribs=vec4(u,min(f,1.-f)*.329,y,v);
    return opSubtract(a,b);
}
// Reticulate tertiary venation. Keep cells bounded to avoid distant sites.
float areoles(vec2 p){
    vec2 d=vec2(5.);
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 cell=vec2(i,j);
        vec2 v=cell+.19+.62*hash22(floor(p)+cell)-fract(p);
        float r=dot(v,v);
        d=vec2(min(r,d.x),min(d.y,max(d.x,r)));
    }
    return bell((sqrt(d.y)-sqrt(d.x))*7.);
}
float clearance(vec2 p,float scale,float seed){
    vec2 g=p*scale+seed;
    vec3 h=hash32(floor(g));
    return (length(fract(g)-.29-.42*h.xy)-.056-.176*h.z*h.z)/scale;
}
// Spherical cap on wax. Contact darkening, transmitted focus and a sky reflection.
vec3 water(vec3 c,vec2 p,float scale,float seed,float t){
    vec2 g=p*scale+seed;
    vec3 h=hash32(floor(g));
    float radius=.056+.176*h.z*h.z;
    vec2 q=(fract(g)-.29-.42*h.xy)/radius;
    q.y*=1.09;
    float r=length(q);
    if(r>1.42||h.z<.25)return c;
    vec4 tmp;
    vec2 centre=p-q*vec2(1.,1./1.09)*radius/scale;
    if(scale>4. && clearance(centre,3.35,17.4)<1.31*radius/scale)return c;
    if(scale>10. && clearance(centre,8.51,3.2)<1.31*radius/scale)return c;
    if(blade(centre,tmp)>-1.62*radius/scale)return c;
    float aa=.002*scale/radius;
    vec2 sun=vec2(-.32,.83)+.08*vec2(cos(t),sin(t));
    float shade=bell(length(q+.32*sun)/.93)*(1.-smoothstep(1.08,1.39,r));
    vec3 base=c*(1.-.9*shade);
    float nz=sqrt(max(0.,1.-.94*r*r));
    vec2 refl=q*2.*nz;
    vec3 drop=c*(.17+.5*nz+.38*dot(-q,sun));
    drop+=c*4.3*bell(length((q+sun*.68)*vec2(1.9,2.9)));
    drop+=vec3(.38,.62,.76)*smoothstep(.41,.82,refl.y+.28*refl.x)*(.24+.76*r);
    drop+=vec3(6.,6.,5.)/(1.+8.*aa*aa)*bell(length(q-.57*sun)/(.105+.24*aa));
    drop+=vec3(.42,.63,.56)*bell((r-.93)/.04)*max(0.,-q.y);
    return mix(base,drop,1.-smoothstep(1.-aa,1.+aa,r));
}
vec3 forest(vec2 uv,float t){
    vec3 bg=grove(uv,t);
    vec2 p=mat2(.97,-.243,.243,.97)*(uv-vec2(.015,.095));
    p.y-=BREEZE*sin(t+1.7*p.x)+.079*sin(2.5*p.x);
    p.y*=1.+.075*sin(t+2.*p.x)+.034*sin(9.*p.x+sin(t));
    p.x+=.028*sin(t+3.*p.y);
    vec4 rib;
    float d=blade(p,rib);
    float stemWidth=.017-.008*p.x;
    float stalk=max(p.x+1.21,abs(p.y)-stemWidth);
    d=min(d,stalk);
    if(d>.005)return bg;
    float u=rib.x,y=rib.z;
    float stem=bell(y/stemWidth);
    float mainVein=bell(rib.y/(.005+.006*max(0.,1.-rib.w)));
    float ridges=cos(6.2831853*u);
    float crease=sin(6.2831853*u);
    float fine=grain(p*55.);
    float branch=y*24.+.92*sin(3.14159*fract(u))+.22*grain(p*18.);
    float net=bell((fract(branch)-.5)/.083);
    float lace=areoles(vec2(8.*u,1.35*branch)+.26*grain(p*33.));
    float flank=sign(fract(u)-.5)*bell((rib.y-.012)/.009);
    float side=smoothstep(.009,.045,y);
    float pulp=grain(p*12.)+.57*grain(p*30.)+.42*fine+.31*grain(p*127.);
    vec2 normalXY=vec2(.23*crease,.31*sign(p.y)-.28*crease*sign(p.y));
    normalXY+=.23*cos(5.*p+.6*sin(t))+.07*valueNoiseD(p*41.).yz+.05*valueNoiseD(p*119.).yz;
    normalXY*=side;
    normalXY.x-=.16*flank*side;
    normalXY.y+=.72*p.y/stemWidth*stem;
    vec3 n=normalize(vec3(normalXY,1.));
    float gloss=pow(max(0.,dot(n,normalize(vec3(-.27,.49,1.)))),29.);
    float light=smoothstep(-.68,.64,p.x*.56+p.y+.46*grain(p*2.+.18*sin(t)));
    float thin=.52+.34*pulp+.12*ridges+.098*net+.077*lace;
    vec3 pigment=mix(vec3(.004,.038,.012),vec3(.102,.37,.027),thin);
    vec3 col=pigment*(.32+light*1.31)*(.77+.33*n.y+.29*crease*side);
    col+=vec3(.48,.64,.032)*light*light*thin*thin;
    col+=vec3(.43,.57,.086)*(.21+light)*(.51*mainVein*side+.78*stem+.098*net*side+.046*lace);
    col+=vec3(.27,.42,.51)*gloss*(.29+.44*fine);
    // A translucent margin around a darker rolled lip.
    col*=1.-.42*bell((d+.007)/.006);
    col+=vec3(.74,.56,.086)*exp(-abs(d)*230.)*(.29+light);
    if(DEBUG_MODE==1)return vec3(.5+clamp(6.*d,-.5,.5));
    if(DEBUG_MODE==2)return .5+.5*n;
    col=water(col,p,3.35,17.4,t);
    col=water(col,p,8.51,3.2,t);
    col=water(col,p,15.6,28.3,t);
    return mix(col,bg,smoothstep(-.0022,.0022,d));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float phase=6.2831853*mod(iTime,3.)/3.;
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 o=vec2(float(i%2),float(i/2))-.5;
        vec3 sampleColor=forest(uv+o/iResolution.y,phase);
        sampleColor*=EXPOSURE/(1.+.16*dot(uv,uv));
        c+=.25*tonemapAgX(max(sampleColor,vec3(0.)));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
