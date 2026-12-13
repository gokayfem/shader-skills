// Sepia | Under the swell
// @render time=1.2
#define DEBUG_MODE 0
const float WARP=.97;
const int LAYERS=5;
float bell(float x){return exp(-x*x);}

// Reflection of the broken light cone seen through the moving ceiling.
vec3 ceilingLight(vec2 e,float t){
    vec2 v=e-vec2(-.31,.87);
    v.y+=.46*v.x*v.x;
    vec2 u=v*vec2(5.,16.);
    float wave=fbm(u+vec2(.35*cos(t),.48*sin(t)),4);
    float edge=length(v*vec2(.81,1.1))+.082*wave;
    float arc=1.-smoothstep(.57,.61,edge);
    float cloud=fbm(u*1.6+wave+.38*vec2(sin(t),cos(t)),3);
    float sun=bell((v.x+.03)*5.)*bell((v.y+.44)*8.);
    float sparkle=smoothstep(-.11,.39,cloud+.6*wave);
    return vec3(.34,.79,1.)*(.095*bell(edge*1.45)+
        arc*(.017+.12*sparkle+sun*(.22+5.*sparkle))+.046*bell((edge-.59)*22.));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    float px=2./iResolution.y;
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec2 p=mat2(.974,-.226,.226,.974)*(uv-vec2(-.12,.016));
    vec2 q,r;
    float f=warpedFbm(p*2.05+4.6,WARP,LAYERS,q,r);
    float pulse=.5+.5*sin(t-2.9*p.x+1.9*q.y+1.6*r.x);
    vec2 e=p/vec2(1.09,.644);
    float d=length(e)+.068*q.x+.032*r.y+.015*f;
    float micro=fbm(p*91.,3);
    float nearFocus=1.-smoothstep(1.16,2.03,d);
    // A rolled margin, compressed secondary folds and a recessed wet crease.
    float b=d-1.+.043*f+.005*micro;
    float ridge=bell((b-.088)*10.);
    float folds=sin(47.*b+2.*q.y+3.*r.x);
    vec4 pap=voronoi(p*12.+.66*r,.94);
    float node=bell(pap.x*2.9);
    float h=.107*ridge+.056*q.x+.024*r.x+.007*f+
        .032*bell((b-.38)*4.)+.012*folds*bell((b-.36)*3.)+
        nearFocus*(.012*node+.00086*micro);
    vec3 N=normalize(vec3(-dFdx(h),-dFdy(h),px));
    vec3 L=normalize(vec3(-.62,.84,.46));
    float key=max(.0,.24+.76*dot(N,L));
    float shine=pow(max(0.,dot(N,normalize(L+vec3(0,0,1)))),23.);
    // Dense fields of expandable pigment sacs over pale scattering tissue.
    vec4 sacs=voronoi(36.*p+1.6*q+.32*r,.97);
    float radius=.105+.18*hash12(sacs.zw)+.129*pulse;
    float blur=.045+.042*px*270.+.17*(1.-nearFocus);
    float pigment=1.-smoothstep(radius-blur,radius+blur,sacs.x);
    float mottle=smoothstep(-.24,.28,f+.62*r.x+.25*pulse-.13);
    vec3 skin=mix(vec3(.067,.013,.009),vec3(.94,.37,.12),mottle);
    skin=mix(skin,vec3(.51,.78,.61),smoothstep(.06,.38,q.x+.24*f));
    skin*=1.-.74*mix(.48,pigment,nearFocus);
    skin+=vec3(.11,.34,.33)*node*smoothstep(-.15,.22,r.y);
    skin*=exp(.54*nearFocus*micro+.27*folds*bell((b-.39)*3.));
    skin=skin*(.18+key)+vec3(.53,.8,1.)*(.009+.105*shine);
    skin*=smoothstep(-.033,.084,b)*(.78+.32*ridge);
    skin+=vec3(.34,.23,.12)*bell((b-.018)*47.)*(.35+key);

    // Muscle aperture lags the moving light. Flatten its W before tracing fibres.
    float open=.147+.055*sin(t-.87);
    float x=p.x/.846;
    float mid=(.132*cos(4.83*x)+.193*x*x)*bell(.54*x*x);
    float y=p.y-mid*bell(1.54*p.y)+.015*f+.006*micro;
    vec2 pupil=vec2(x,y/open);
    float slit=(length(pupil)-1.)*open;
    float aa=max(.001,.6*fwidth(slit));
    // Anchor bundle angles to tissue. Only radial compression follows dilation.
    vec2 tissue=vec2(x,y/.255);
    vec2 dir=tissue/max(.001,length(tissue));
    float stretch=length(tissue)*.255-(open-.147)*bell(slit*4.);
    float bend=.036*f+.021*r.y+.007*micro;
    dir+=bend*vec2(-dir.y,dir.x);
    float coarse=fbm(vec3(dir*14.,stretch*5.),4,2.01,.5);
    float silk=fbm(vec3(dir*57.,stretch*8.+.41*coarse),2,2.01,.5);
    float cuff=bell((slit-.035+.028*coarse)*39.);
    float ripple=sin(79.*stretch+4.*f+3.*coarse);
    vec3 iris=mix(vec3(.014,.146,.157),vec3(.89,.38,.079),
        smoothstep(-.24,.26,r.y+.58*f+.18*coarse));
    iris=mix(iris,vec3(.96,.76,.37),.71*cuff+.24*smoothstep(.1,.35,silk));
    iris*=exp(1.52*coarse+1.18*silk+.34*micro+.17*ripple);
    iris*=.14+.86*smoothstep(.0,.036,slit);
    iris*=1.-.94*smoothstep(.71,1.,d+.08*e.y);
    iris*=.74-.45*e.y;
    vec3 eye=mix(vec3(.001,.002,.003),iris,smoothstep(-aa,aa,slit));
    eye+=vec3(.014,.052,.075)*bell(2.2*(e.y-.28))*bell(2.*(e.x+.32));
    eye+=ceilingLight(e,t)*(.82-.34*sin(t))+vec3(.054,.24,.24)*bell((b+.066)*94.)*max(0.,-e.y);
    vec3 col=mix(eye,skin,smoothstep(-.044,-.018,b));
    col*=exp(-.29*dot(uv,uv)-.32*uv.x);
#if DEBUG_MODE == 5
    col=.5+vec3(q.x,r.y,f);
#endif
    fragColor=vec4(linearToSrgb(tonemapACES(max(col,vec3(0))))+ditherTPDF(fragCoord,0),1.);
}
