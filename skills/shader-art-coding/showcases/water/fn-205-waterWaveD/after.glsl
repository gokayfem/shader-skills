// Momiji | last light on a forest pool
// @render time=1.2
#define DEBUG_MODE 0
const float span=0.143;
const float tilt=0.72;
const float sizeM=0.079;
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
vec4 pool(vec2 p,float t,float px){
    vec4 w=vec4(0.);
    for(int i=0;i<14;i++){
        float f=float(i), l=.34*pow(.756,f), a=1.13+1.51*sin(f*4.22);
        float omega=waterDispersion(TAU/l,.12,9.81);
        float cycles=max(1.,floor(.5+omega*.064));
        w+=waterWaveD(p+vec2(.032,.107)*f,t*cycles*TAU/omega,vec2(cos(a),sin(a)),l,.0037*pow(.653,f),.12,px);
    }
    return w;
}
// Each lobe owns a curved midrib. Secondary ribs terminate at teeth.
vec4 blade(vec2 p,float detail){
    vec4 best=vec4(-5.);
    for(int i=-3;i<=3;i++){
        float j=float(i), b=abs(j);
        vec2 q=turn(.732*j+.065*sin(3.7*j))*p;
        float l=1.-.062*b*b+.067*sin(4.*j);
        float u=clamp(q.y/l,0.,1.);
        float x=q.x+.047*sin(u*4.)*sin(2.7*j+1.)+.009*sin(11.*u+j)*u;
        float width=.208*(1.-.112*b)*pow(max(.00001,sin(PI*pow(u,.695))),1.36);
        float cell=(q.y-.84*abs(x)+.009*sin(q.y*28.+j))*12.8+sign(x)*.23;
        float tooth=fract(cell);
        width*=.90+.065*sin(23.*u+j)+detail*.125*(tooth-smoothstep(.69,1.,tooth));
        float d=min(min(q.y+.024,l-q.y),width-abs(x));
        if(d>best.x)best=vec4(d,u,x,cell);
    }
    return best;
}
float stalk(vec2 q){
    float x=q.x-.15*q.y*q.y;
    return .011-.006*q.y-length(vec2(x,q.y-clamp(q.y,-.66,.035)));
}
float margin(vec2 q){return max(stalk(q),blade(q,0.).x);}
float fold(vec4 b){
    return abs(b.z)*(.32+.27*sin(b.y*7.))+.022*sin(13.*b.y+4.*b.z)
           +.00135*cos(TAU*(b.w+.19))+.029*smoothstep(.72,1.,b.y);
}
vec3 autumn(vec2 p,vec4 b,vec2 slope){
    float m=fbm(p*6.,5), fine=fbm(p*65.,3);
    float x=abs(b.z);
    float vein=abs(fract(b.w-.31+.12*fine)-.5);
    float gold=smoothstep(-.25,.55,-.015-.69*b.y+.78*m+.13*fine+.7*x);
    vec3 c=mix(vec3(.51,.006,.001),vec3(1.4,.44,.015),gold);
    float lattice=abs(fract(77.*x-.62*vein+.44*fine)-.5);
    float fibers=exp(-194.*x)+.48*exp(-19.*vein)+.13*exp(-12.*lattice);
    // Pigment loss at the margin and small colonies of leaf spot.
    vec2 site=p*27.;
    vec2 seed=hash22(floor(site));
    float lesion=length(fract(site)-.25-.5*seed)+.084*fine+.08*seed.x;
    float age=smoothstep(.86,.993,hash12(floor(site)+17.));
    c+=vec3(.36,.085,.005)*age*(1.-smoothstep(.13,.22,lesion));
    c*=1.-.91*age*(1.-smoothstep(.065,.14,lesion));
    c*=1.-.66*smoothstep(.02,.32,m+.34*fine)*exp(-53.*b.x);
    c*=.87+.49*m+.46*fine-.35*smoothstep(.32,.54,fine);
    c+=vec3(.74,.24,.023)*fibers;
    c+=vec3(.22,.066,.004)*exp(-175.*b.x);
    vec3 n=normalize(vec3(-slope+fine*.19,1.));
    float sun=max(0.,dot(n,normalize(vec3(-.85,.43,.46))));
    c*=.24+1.68*sun;
    c+=vec3(.28,.32,.35)*pow(max(dot(n,normalize(vec3(-.42,.03,1.))),0.),24.)*(.16+fine*.21);
    return c;
}
// Spherical cap optics, dark rim, transmitted focus and a reflected window.
vec3 bead(vec3 c,vec2 v,float rad){
    vec2 q=(turn(.71)*v)*vec2(1.,.81)/rad;
    float d=length(q);
    c*=1.-.62*exp(-2.*dot(q+vec2(-.42,.36),q+vec2(-.42,.36)));
    if(d<1.){
        float z=sqrt(max(0.,1.-d*d));
        float shine=length(q-vec2(-.42,.42));
        c*=.065+.52*z+2.65*exp(-9.*dot(q+vec2(-.33,.47),q+vec2(-.33,.47)));
        c+=vec3(.6,.78,.99)*(.34*smoothstep(.34,.81,q.y)+.25*pow(d,8.));
        c+=vec3(12.,10.,8.)*exp(-70.*shine*shine);
    }
    return c;
}
vec3 photograph(vec2 uv,float t){
    float proj=sqrt(1.-tilt*tilt)/tilt;
    float px=span/iResolution.y/tilt;
    vec2 screen=uv*span*.5/vec2(1.,tilt);
    vec2 p=screen;
    vec4 w;
    for(int j=0;j<3;j++){
        w=pool(p,t,px);
        p.y=screen.y-proj*w.x;
    }
    vec2 center=vec2(.026,-.019)+.003*vec2(sin(TAU*t),cos(TAU*t));
    vec4 ride=pool(center,t,px);
    mat2 rot=turn(-.71+.52*ride.y);
    // A compliant sheet follows the long waves while bridging short ripples.
    float plane=ride.x+dot(ride.yz,p-center);
    vec2 q=rot*(mix(p,screen-vec2(0.,proj*plane),.58)-center)/sizeM;
    vec2 dx=rot[0]*.005, dy=rot[1]*.005;
    vec4 b=blade(q,1.);
    float stem=stalk(q), d=max(stem,b.x);
    vec4 bx=blade(q+dx,1.),by=blade(q+dy,1.);
    float coast=margin(q);
    vec2 grad=vec2(margin(q+3.*dx)-margin(q-3.*dx),margin(q+3.*dy)-margin(q-3.*dy))/.03;
    grad/=max(1.,length(grad));
    // Contact slope decays over capillary length.
    vec2 slope=w.yz+.19*grad*exp(52.*min(coast,0.));
    vec3 n=normalize(vec3(-slope.x,1.,-slope.y));
    vec3 eye=vec3(0.,tilt,-sqrt(1.-tilt*tilt));
    vec3 r=reflect(-eye,n);
    vec2 env=r.xy+p*2.78;
    float light=fbm(env*4.+.25,5);
    float glint=length(env-vec2(-.19,.82));
    float gap=smoothstep(-.09,.28,light);
    vec3 sky=mix(vec3(.018,.069,.09),vec3(.36,1.36,2.13),gap);
    sky+=vec3(17.,6.4,1.2)*exp(-23.*glint*glint)*gap*gap;
    sky+=vec3(220.,135.,47.)*exp(-720.*glint*glint)/(1.+abs(w.w)*px);
    // Distant pinholes in the canopy reflected in the finite wave footprint.
    float blur=.013+min(.019,abs(w.w)*px*.72)+.018*smoothstep(.035,.119,abs(p.y));
    for(int j=0;j<9;j++){
        vec2 delta=env-vec2(-.24,.79)-vec2(.43,.25)*(hash22(vec2(j,23))-.5);
        sky+=vec3(28.,15.,4.)*.00029/(blur*blur)*(1.-smoothstep(.3*blur,1.4*blur,length(delta)));
    }
    float shadow=smoothstep(-.085,.04,margin(q+rot*vec2(-.043,.05)));
    vec3 c=vec3(.002,.018,.019)*(.84+4.*w.x+.7*fbm(p*17.,3))*(1.-.87*shadow)
      +sky*fresnelDielectric(dot(n,eye),1.,1.333);
    c*=1.-.8*exp(72.*min(d,0.));
    if(d>-.006){
        vec2 relief=(vec2(fold(bx),fold(by))-fold(b))/.005;
        vec3 leaf=autumn(q,b,relief+w.yz);
        if(stem>b.x){
            float h=(q.x-.15*q.y*q.y)/(.011-.006*q.y);
            leaf=vec3(.46,.087,.009)*(.19+1.6*exp(-4.*(h+.52)*(h+.52)));
        }
        leaf=bead(leaf,q-vec2(-.068,.392),.056);
        leaf=bead(leaf,q-vec2(-.031,.481),.018);
        leaf=bead(leaf,q-vec2(.284,.255),.031);
        leaf=bead(leaf,q-vec2(-.428,.040),.024);
        leaf=bead(leaf,q-vec2(-.471,.055),.012);
        c=mix(c,leaf,smoothstep(-.003,.003,d));
    }
    c*=max(.18,1.28-.22*dot(uv,uv));
    if(DEBUG_MODE==2)c=n*.5+.5;
    return c/(.78+c);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 off=turn(.46)*(vec2(i%2,i/2)-.5)*.55;
        vec2 uv=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y;
        c+=photograph(uv,fract(iTime/3.))*.25;
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.);
}
