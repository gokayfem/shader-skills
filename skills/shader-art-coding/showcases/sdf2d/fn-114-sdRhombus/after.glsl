// Copper wash | respiration in the coils
// @render time=0.4
#define DEBUG_MODE 0
const int SAMPLES=64;
const float APERTURE=.026;
const vec2 pitch=vec2(.226,.133);
float bell(float x){return exp(-x*x);}
float plate(vec2 q,float seed){
    q.y*=1.+.36*q.x;
    q.x+=.31*q.y*q.y;
    return sdRhombus(q*pitch,pitch*vec2(.395,.343))-.027-.004*seed;
}
// Test the four surrounding centres in the staggered lattice.
vec2 cover(vec2 g){
    vec2 id=floor(g+.5);
    float best=10.;
    for(int i=0;i<4;i++){
        float x=.5*floor(2.*g.x)+.5*float(i-1);
        vec2 c=vec2(x,floor(g.y-x+.5)+x);
        float d=plate(g-c,hash12(c));
        float rank=max(0.,d)*350.+x-g.x;
        if(rank<best){best=rank;id=c;}
    }
    return id;
}
float roof(vec2 f,float seed){
    float d=plate(f,seed);
    float keel=bell((f.y+.015*sin(8.*f.x+seed*5.))*10.);
    return .018*(f.x+.36)-.051*f.y*f.y-.023*f.x*f.x
        +.0052*keel*bell((f.x-.08)*2.8)+.0045*smoothstep(-.004,.009,-d);
}
vec3 skin(vec2 uv,vec3 n,vec3 u){
    vec2 g=uv/pitch+.17*(vec2(valueNoise(uv*4.),valueNoise(uv*5.+23.))-.5);
    vec2 id=cover(g),f=g-id;
    float seed=hash12(id),d=plate(f,seed);
    float h=roof(f,seed);
    vec2 slope=(vec2(roof(f+vec2(.007,0),seed),roof(f+vec2(0,.007),seed))-h)/(.007*pitch);
    // Long grooves follow the direction of growth and flare toward the tip.
    vec2 grain=vec2(uv.x*97.,(uv.y+.024*f.x*f.y)*202.);
    vec3 pore=valueNoiseD(grain);
    float fleck=valueNoise(uv*56.);
    slope+=.098*pore.yz+.11*(hash22(id)-.5);
    vec3 m=normalize(n-u*slope.x-cross(n,u)*slope.y);
    vec2 mark=(id+.37*f)*pitch;
    mark.x=mod(mark.x+.805,1.61)-.805;
    float edge=sdRhombus(mark,vec2(.68,.49))+.09*(seed-.5)+.055*(fleck-.5);
    float ink=smoothstep(-.09,-.015,edge)*(1.-smoothstep(.01,.042,edge));
    vec3 pigment=mix(vec3(.083,.025,.009),vec3(.49,.216,.063),smoothstep(.045,.15,edge));
    pigment=mix(pigment,vec3(.017,.008,.005),ink);
    pigment=mix(pigment,vec3(.92,.72,.396),smoothstep(.018,.043,edge)*(1.-smoothstep(.09,.126,edge)));
    pigment*=.6+.76*seed;
    pigment*=.44+.53*pore.x+.59*fleck;
    pigment*=1.-.74*smoothstep(.72,.96,valueNoise(uv*36.)+.21*pore.x);
    float ao=.39+.61*smoothstep(-.002,.009,-d);
    vec3 l=normalize(vec3(-.51,.81,.27));
    vec3 r=reflect(vec3(0,0,-1),m);
    float sky=bell((r.y-.38)*3.)*bell((r.x+.32)*2.1);
    float glint=pow(max(0.,dot(r,l)),32.);
    float rim=bell((r.x-.71)*5.)*bell((r.y+.52)*4.);
    vec3 light=vec3(1.,.84,.61)*3.6*max(0.,dot(m,l))+.22*vec3(.33,.63,1.);
    vec3 spec=vec3(.55,.78,1.)*(.17*sky+.35*rim)+vec3(1.,.81,.49)*2.25*glint;
    if(DEBUG_MODE==2)return .5+.5*m;
    if(DEBUG_MODE==1)return vec3(smoothstep(-.02,0.,d));
    return (pigment*light+spec*(.42+pore.x))*ao;
}
vec3 scene(vec2 p,float t,vec2 lens){
    mat2 camera=mat2(.936,-.352,.352,.936);
    vec2 v=camera*p;
    float breath=sin(t-.83*v.x);
    float radius=.714+.021*breath;
    vec2 polar=v-vec2(.36,-3.16+.033*breath);
    float dist=length(polar)-3.26;
    // Intersect a tilted lens ray in the local circular cross section.
    // At the crown every ray converges. At the silhouette each can miss.
    float k=dot(camera*lens,normalize(polar))/radius;
    float base=dist+radius*k;
    float disc=(1.+k*k)*radius*radius-base*base;
    float depth=(base*k+sqrt(max(0.,disc)))/(1.+k*k);
    polar+=camera*lens*(1.-depth/radius);
    dist=length(polar)-3.26;
    float x=atan(polar.x,polar.y)*3.26;
    bool front=disc>0. && depth>0.;
    float shadow=1.;
    vec2 axis=transpose(camera)*normalize(polar.yx*vec2(1,-1));
    if(!front){
        shadow=smoothstep(-.05,.54,abs(dist)-radius)*.48+.021;
        p+=lens*1.85;
        axis=vec2(.8,-.6);
        x=dot(axis,p)+4.;
        dist=mod(dot(vec2(.6,.8),p)+.88,1.76)-.88;
        radius=.88;
    }
    float s=clamp(dist/radius,-1.,1.),z=sqrt(max(0.,1.-s*s));
    if(front)z=clamp(depth/radius,0.,1.);
    vec3 n=vec3(vec2(-axis.y,axis.x)*s,z);
    vec2 uv=vec2(x+.039*cos(t-.45*x),asin(s)*.72+.06*sin(x*2.-.3)+.016*sin(t-x));
    vec3 c=skin(uv,n,vec3(axis,0.));
    float penumbra=.24+.76*smoothstep(-.65,.56,cos(3.6*p.x-2.1*p.y+.42*sin(p.y*6.)));
    c*=mix(vec3(.22,.45,.73),vec3(1.32,1.08,.91),penumbra);
    if(!front)c*=vec3(.47,.65,.89);
    return c*shadow*(.04+.96*smoothstep(0.,.62,z));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.);
    vec3 sum=vec3(0);
    float spin=6.2831853*hash12(floor(fragCoord));
    for(int i=0;i<SAMPLES;i++){
        float j=float(i)+.5;
        vec2 off=fract(j*vec2(.75487767,.56984029))-.5;
        float a=spin+j*2.399963;
        vec2 lens=APERTURE*sqrt(j/float(SAMPLES))*vec2(cos(a),sin(a));
        vec2 p=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y;
        sum+=scene(p,t,lens)*exp(-.29*dot(p,p));
    }
    fragColor=vec4(linearToSrgb(tonemapAgX(sum/float(SAMPLES)))+ditherTPDF(fragCoord,0),1.);
}
