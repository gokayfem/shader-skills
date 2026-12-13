// Rip line | basalt skerries, last light
// @render time=0.7
#define DEBUG_MODE 0 // 2 normals | 5 foam | 6 sunlight
const float TAU_RIP=6.283185307;
const float CHOP=0.57;
const vec3 SUN_RIP=vec3(-0.97,0.24,0.53);

float spur(vec2 p,vec2 c,vec2 size,float lean){
    p-=c;
    p.x+=lean*p.y;
    vec2 a=abs(p/size);
    return (1.0-max(max(a.x,a.y),0.73*(a.x+a.y)))*size.x;
}
// Jointed bedrock. Broad planes fracture into smaller plates.
float ridge(vec2 p){
    float d=spur(p,vec2(0.21,0.17),vec2(.216,.39),-.24);
    d=max(d,spur(p,vec2(-.14,-.36),vec2(.133,.185),-.43));
    d=max(d,spur(p,vec2(-.37,-.55),vec2(.063,.093),.21));
    d=max(d,spur(p,vec2(.5,.54),vec2(.088,.21),.48));
    d=max(d,spur(p,vec2(.53,-.16),vec2(.071,.104),-.24));
    d=max(d,spur(p,vec2(-.18,.31),vec2(.054,.088),-.3));
    return d;
}
float stone(vec2 p){
    float d=ridge(p);
    if(d<-.19)return d;
    float chip=fbm(p*8.2,5,2.05,.54);
    vec2 q=vec2(p.x-.37*p.y,p.y+.24*p.x);
    vec4 v=voronoi(q*vec2(9.,5.)+chip*.36,0.94);
    float joint=v.y-v.x;
    float base=d+.103*fbm(q*4.2,4,2.1,.53)+.042*chip;
    return min(base*1.47,.077+.38*base)-.045*v.x
           -.025*exp(-joint*14.)+.012*min(joint,.4);
}
float sunlight(vec2 p,float h){
    float shade=1.;
    float s=.009;
    for(int i=0;i<26;i++){
        vec2 at=p+SUN_RIP.xy*s;
        if(ridge(at)>-.15){
            float clearance=h+s*SUN_RIP.z-stone(at);
            shade=min(shade,smoothstep(-.004-.125*s,.004+.125*s,clearance));
        }
        s=s*1.082+.005;
    }
    return shade;
}
vec3 coast(vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec2 p=mat2(.91,.415,-.415,.91)*uv;
    float t=TAU_RIP*fract(iTime/3.);
    float px=2./iResolution.y;
    float h=stone(p);
    float grit=fbm(p*72.,3,1.95,.59);
    float bed=fbm(p*2.5,6,2.04,.49);
    float ripple=fbm(vec2(p.x*34.,p.y*4.)+bed,3,2.1,.5);
    float sandX=p.x-.71-.19*bed-.063*sin(3.*p.y);
    float surge=.156*sin(t+.65*p.y-.3*bed);
    vec2 q=p-vec2(surge,.031*cos(t+p.y));
    float bend=fbm(q*3.7,5,2.01,.51);
    vec2 drift=vec2(cos(t),sin(t));
    // Split the backwash around the two principal obstacles.
    vec2 eddy=p-vec2(.21,.17);
    vec2 side=p-vec2(-.14,-.36);
    vec2 flow=eddy*exp(-7.*dot(eddy,eddy))+side*exp(-16.*dot(side,side));
    vec2 r=q+vec2(.057*bend,.067*fbm(4.*q+8.,4,2.06,.53))+.026*drift
           +.52*cos(t-.6)*vec2(-flow.y,flow.x);
    float swirl=fbm(r*8.,5,2.01,CHOP);
    float bubbles=fbm((r+vec2(.012,-.018)*swirl)*32.,3,2.13,.62);
    float wash=surge-sandX+.066*swirl+.018*bubbles;
    float wet=smoothstep(-.01,.004,wash);
    float depth=max(0.,-sandX+.11*bed+.07*swirl);
    // A new crest travels shoreward each period, curling over the shoals.
    float phase=TAU_RIP*(p.x+.55-.18*bed-.12*bend)/1.34-t;
    float crest=sin(phase);
    float breaker=smoothstep(.12,.56,depth)*(1.-smoothstep(1.08,1.96,depth+.46*bed));
    float lip=exp(-(8.+3.*crest)*(1.-cos(phase)))*breaker;
    float wake=exp(-2.3*(1.-cos(phase+.72)))*breaker;
    float shoal=exp(-10.*max(0.,-h));
    float level=.018*wet*(.53+.6*lip+.21*swirl+.22*sin(t-1.));
    float sun=sunlight(p,max(h,level));
    vec3 sand=vec3(.85,.52,.264)*(.85+.19*bed+.22*grit+.036*ripple);
    float damp=1.-smoothstep(.15,.26,sandX+.024*ripple);
    // Fine dark mineral bands left by previous high-water lines.
    float tide=sandX+.024*ripple+.014*grit+.052*bed;
    float deposit=exp(-44.*abs(tide-.236))+.45*exp(-58.*abs(tide-.32));
    sand*= (1.-.54*damp)*(1.-deposit*(.19+.16*bed));
    float fleck=smoothstep(.44,.68,grit+.14*bed+.18*deposit);
    sand*=1.-.76*fleck;
    vec3 sea=mix(vec3(.009,.325,.292),vec3(.001,.016,.041),smoothstep(.41,2.26,depth+.4*bed+.13*crest));
    vec3 transmit=exp(-vec3(6.,3.,3.8)*max(0.,wash));
    vec3 col=mix(sea,sand,transmit);
    col*=1.+.37*swirl+.10*bubbles+.24*crest;
    // Submerged ledges follow the same joint direction as the exposed slabs.
    float reef=fbm(vec2(p.x-.37*p.y,p.y)*vec2(6.,3.)+.038*swirl,5,2.09,.62);
    col*=1.-.67*smoothstep(.09,.48,reef-.17*bed)*smoothstep(.2,.7,depth)*(1.-smoothstep(1.25,2.1,depth));
    col*=1.-.72*shoal*wet;
    col+=vec3(.006,.11,.082)*wake;
    col*=1.-.32*exp(-24.*abs(wash+.015));
    col+=vec3(.09,.11,.135)*damp*(1.-wet)*(.6+.32*ripple);
    // Wind facets and sky reflection.
    float wind=fbm(p*vec2(24.,10.)+drift*.58+swirl*.23,4,2.02,.55);
    float slope=wind+.32*bubbles+.16*crest;
    float gleam=exp(-2.3*pow(abs(uv.y-.34*uv.x-.35),2.));
    col+=vec3(.017,.039,.067)*(damp*.37+wet*(.52+.72*wind));
    col+=vec3(1.,.77,.49)*gleam*wet*(.14*smoothstep(.3,.68,slope)+3.2*smoothstep(.515,.86,slope));
    float lace=abs(swirl+.5*bubbles);
    float line=exp(-24.*abs(wash-.019));
    float rush=exp(-5.5*max(wash,0.));
    float foam=.72*line+.33*rush+.69*lip+.19*wake+.65*shoal+.44*swirl+.33*bubbles;
    foam+=.11*wind+.13*bend;
    foam+=.33*(1.-smoothstep(.022,.172,lace))*(rush+lip+shoal+.57*wake);
    float mask=smoothstep(.29,.62,foam)*clamp(rush*3.+lip+1.5*wake+3.*shoal,0.,1.)*wet;
    col*=1.-.31*mask*(1.-mask)*3.;
    col=mix(col,vec3(.89,.97,1.)*(1.02+.39*bubbles+.33*swirl+.13*wind),mask);
    col*=1.-.49*exp(-68.*abs(h-level));
    col*=mix(vec3(.19,.28,.42),vec3(1.12,1.03,.92),sun);
    vec3 n=vec3(0.,0.,1.);
    if(h>level-.004){
        vec2 e=vec2(px*.76,0.);
        n=normalize(vec3(stone(p-e)-stone(p+e),stone(p-e.yx)-stone(p+e.yx),2.*e.x));
        float key=max(0.,dot(n,normalize(SUN_RIP)));
        vec3 albedo=mix(vec3(.051,.045,.045),vec3(.36,.224,.127),smoothstep(.01,.14,h+.048*grit+.06*bed));
        float vein=fbm(vec2(p.x-.37*p.y,p.y)*vec2(37.,9.)+bed,3,2.21,.51);
        albedo*=.91+.56*grit+.57*vein;
        albedo+=vec3(.13,.116,.086)*smoothstep(.29,.53,vein+.18*grit);
        vec3 rock=albedo*(vec3(.18,.235,.31)*(.55+.45*n.z)+vec3(2.,1.53,1.04)*key*sun);
        rock+=vec3(.36,.29,.2)*sun*pow(max(0.,dot(n,normalize(normalize(SUN_RIP)+vec3(0.,0.,1.)))),22.)*exp(-21.*h);
        col=mix(col,rock,smoothstep(-.003,.003,h-level));
    }
    col*=1.-.084*dot(uv,uv);
    col=col/(.89+.34*col);
#if DEBUG_MODE == 2
    col=n*.5+.5;
#elif DEBUG_MODE == 5
    col=vec3(mask);
#elif DEBUG_MODE == 6
    col=vec3(sun);
#endif
    return max(col,vec3(0.));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    // Rotated four-point pixel footprint for spray and wet mineral edges.
    vec2 d=vec2(.375,.125);
    vec2 b=vec2(-d.y,d.x);
    vec3 c=coast(fragCoord+d)+coast(fragCoord-d)
          +coast(fragCoord+b)+coast(fragCoord-b);
    fragColor=vec4(linearToSrgb(c*.25),1.);
}
