// The last room | raking lamplight across a book of guests
// @render time=0.12
#define DEBUG_MODE 0
#define AA 3
const float K=10.5;
const float turn=6.283185307;
const vec3 hub=vec3(-1.46,.18,0);

vec2 foldArc(vec2 p,float count){
    float a=(floor(atan(p.y,p.x+1e-8)*count/turn+.5))*turn/count;
    return mat2(cos(a),-sin(a),sin(a),cos(a))*p;
}
float wire(vec2 q,float r,float y,float w){
    return length(q-vec2(r,y))-w;
}
// Rounded margins on the outside and inside of each pierced petal.
float relief(float d,float y,float depth,float bevel){
    vec2 q=vec2(d,abs(y)-depth)+bevel;
    return length(max(q,0.))+min(max(q.x,q.y),0.)-bevel;
}
float rose(vec3 q){
    vec2 p=foldArc(q.xz,6.);
    vec2 h=vec2(length(q.xz),q.y);
    float leaf=max(length(p-vec2(.365,.099))-.251,length(p-vec2(.365,-.099))-.251);
    float d=relief(max(h.x-.677,-leaf),q.y,.06,.021);
    d=min(d,wire(h,.65,0.,.057));
    d=min(d,wire(h,.585,.055,.016));
    d=min(d,wire(h,.661,.055,.021));
    vec2 beads=foldArc(q.xz,60.);
    d=min(d,length(vec3(beads-vec2(.619,0.),q.y-.061))-.023);
    // Six domed studs in the spandrels
    vec2 gap=vec2(.8660254*p.x+.5*abs(p.y),.8660254*abs(p.y)-.5*p.x);
    d=min(d,length(vec3(gap-vec2(.504,0),q.y-.055))-.049);
    d=min(d,wire(h,.151,.07,.029));
    d=min(d,wire(h,.177,.055,.015));
    // Back of the setting rests on the cover at the same height as the stops.
    d=min(d,wire(h,.137,-.138,.042));
    return min(d,sdCylinder(q+vec3(0,.037,0),.107,.129)-.01);
}
float barrel(vec3 p){
    float r=length(p.yz);
    float d=relief(r-.095,p.x-.675,1.525,.015);
    float a=atan(p.z,p.y+1e-8);
    // Twisted fluting between turned stops
    float flute=.009*cos(10.*a+16.*p.x);
    d=min(d,.73*relief(r-.105-flute,p.x-.485,1.058,.023));
    for(int i=0;i<2;i++){
        float x=p.x-(-.694+float(i)*2.37);
        vec2 h=vec2(r,x);
        d=min(d,wire(h,.13,0.,.05));
        d=min(d,wire(vec2(r,abs(x)),.119,.076,.024));
        d=min(d,wire(vec2(r,abs(x)),.104,.114,.012));
        d=min(d,relief(r-.135,x,.068,.013));
    }
    d=min(d,wire(vec2(r,p.x),.095,2.145,.019));
    vec3 q=p-vec3(1.921,0,.315);
    float bit=sdBox(q.xz,vec2(.24,.276));
    bit=max(bit,-sdBox(vec2(abs(q.x)-.104,q.z-.245),vec2(.041,.11)));
    bit=max(bit,-sdBox(q.xz-vec2(.24,.024),vec2(.175,.04)));
    bit=max(bit,-sdBox(q.xz-vec2(-.21,-.052),vec2(.121,.038)));
    bit=max(bit,.041-length(q.xz-vec2(-.026,.034)));
    float blade=relief(bit,q.y,.068,.011);
    // Hairline border cut with a round graver.
    blade=max(blade,.0055-length(vec2(bit+.027,q.y-.069)));
    return min(d,blade);
}
vec2 map(vec3 p){
    vec3 q=p-hub;
    float d=barrel(p-vec3(0.,.18,0));
    if(q.x-.714<d) d=min(d,rose(q));
    vec2 hit=vec2(d,1.);
    float stone=length(q-vec3(0,.05,0))-.136;
    if(stone<d)hit=vec2(stone,2.);
    return p.y<hit.x?vec2(p.y,0):hit;
}

// Leather pores and broken double gilt fillet
vec2 binding(vec2 p){
    vec2 u=mat2(.988,-.154,.154,.988)*p;
    float d=min(1.42+u.y,1.73-u.y);
    float border=min(abs(d),abs(d-.064)-.006);
    float stamp=abs(abs(mod(u.x,.155)-.0775)+abs(d+.094)-.039);
    float line=min(border,stamp+.002);
    float pore=valueNoise(89.*p+3.*valueNoise(12.*p));
    float fold=valueNoise(p*vec2(19.,45.)+valueNoise(9.*p)*3.);
    vec2 cells=voronoi(p*vec2(29.,44.)+.62*fold,1.).xy;
    float grain=.36*pore+.22*fold+.22*valueNoise(181.*p)+.28*smoothstep(.0,.28,cells.y-cells.x);
    float foil=1.-smoothstep(.003,.012,line+.006*(grain-.5));
    return vec2(.0032*grain-.004*exp(-2600.*line*line),foil);
}
vec3 cover(vec3 p,vec3 ray,vec3 light,vec3 lamp, float ao){
    vec2 u=p.xz;
    vec2 b=binding(u);
    vec2 slope=(b.x-vec2(binding(u+vec2(.004,0)).x,binding(u+vec2(0,.004)).x))/.004;
    vec3 n=normalize(vec3(slope.x,1,slope.y));
    float dye=.44+.55*valueNoise(2.7*u)+.25*valueNoise(8.*u)+.22*valueNoise(46.*u);
    vec3 skin=vec3(.009,.031,.035)*dye;
    float leaf=b.y*smoothstep(.09,.4,valueNoise(u*115.));
    vec3 diffuse=mix(skin,vec3(.43,.217,.045),leaf);
    float lobe=pow(max(dot(reflect(ray,n),light),0.),9.);
    return (diffuse*(vec3(.32,.44,.57)*ao+lamp*max(dot(n,light),0.))+
           lamp*lobe*(.019+.24*leaf))*ao;
}
vec3 studio(vec3 r,vec3 p,float rough){
    vec3 dir=normalize(r+.19*p);
    float soft=.025+.5*rough;
    float strip=1.-smoothstep(.13,.13+soft,abs(dir.z+.47+.62*dir.x));
    float edge=1.-smoothstep(.055,.055+soft,abs(dir.x+.8));
    return vec3(.018,.023,.026)+vec3(.085,.145,.19)*max(0.,r.y)
        +vec3(2.9,3.3,3.85)*strip*smoothstep(.15,.48,dir.y)
        +vec3(3.,1.9,.86)*edge*smoothstep(-.18,.08,dir.y)
        +vec3(.115,.17,.19)*max(-r.y,0.);
}
vec3 metal(vec3 p,vec3 n,vec3 ray,vec3 light,vec3 lamp,float ao,float id){
    vec3 q=p-hub;
    float radial=length(q.xz);
    vec2 lathe=q.x<.72?vec2(radial,atan(q.z,q.x+1e-8)):vec2(p.x,atan(p.z,q.y+1e-8));
    float rings=valueNoise(lathe*vec2(215.,4.));
    if(p.x>1.78 && p.z>.11) {
        // File marks run across the teeth.
        rings=valueNoise(p.xz*vec2(28.,172.));
    }
    float fleck=valueNoise(p*133.);
    float tarnish=valueNoise(12.*p)+.52*valueNoise(46.*p)+.36*fleck;
    float patina=smoothstep(.94,1.66,tarnish+.56*(1.-ao));
    // Follow the bevel with a chased line, blackened in the recess.
    vec2 petal=foldArc(q.xz,6.);
    float outline=length(vec2(petal.x-.365,abs(petal.y)+.099))-.251;
    float cut=abs(outline-.04);
    float arc=abs(length(vec2(.8660254*petal.x+.5*abs(petal.y)-.504,
                           .8660254*abs(petal.y)-.5*petal.x))-.063);
    float chase=1.-smoothstep(.002,.008,min(cut,arc));
    chase*=step(radial,.567)*step(.2,radial)*step(.054,q.y)*step(q.y,.062);
    patina=mix(patina,1.,chase);
    vec3 grain=vec3(fleck,valueNoise(137.*p+21.),valueNoise(95.*p))-.5;
    vec3 tangent=q.x<.72?vec3(q.x,0,q.z):vec3(1,0,0);
    n=normalize(n+grain*(.062+.14*patina)+tangent*(rings-.5)*.082);
    vec3 r=reflect(ray,n);
    float rough=.22+.27*patina+.09*fleck;
    vec3 brass=mix(vec3(.87,.485,.153),vec3(.109,.066,.031),patina);
    vec3 color=brass*(.68+.42*rings+.13*fleck);
    float nl=max(dot(n,light),0.);
    vec3 indirect=studio(r,p,rough)*mix(.2,1.,smoothstep(.02,.15,p.y));
    vec3 glint=shadePBR(n,-ray,light,color,rough,1.);
    vec3 c=color*(indirect*ao+.105*nl*lamp)+glint*lamp;
    c*=1.-.78*chase;
    if(id>1.5){
        n=normalize(q-vec3(0,.05,0));
        indirect=studio(reflect(ray,n),p,.035);
        nl=max(dot(n,light),0.);
        float rim=pow(1.-clamp(dot(-ray,n),0.,1.),3.);
        float caustic=pow(max(0.,dot(n,normalize(vec3(-light.x,.52,-light.z)))),6.);
        c=vec3(.24,.004,.005)*(.09+.095*nl*lamp.r+caustic*5.4)+indirect*(.054+rim)
            +shadePBR(n,-ray,light,vec3(.045),.18,1.)*lamp;
    }
    return c*sqrt(ao);
}
vec3 scene(vec2 uv){
    float phase=turn*fract(iTime/3.);
    vec3 target=vec3(-.11,0,.21);
    vec3 eye=normalize(vec3(-.48,1.04,1))*7.1+target;
    vec3 ray=cameraRay(cameraMatrix(eye,target,0.0),uv,4.76);
    vec3 hit=raymarch(eye,ray,3.,18.,.86);
    vec3 p=eye+hit.x*ray;
    // Converge close-up highlights and keep the cover texture world-locked.
    if(hit.y<.5) p=eye-ray*(eye.y/ray.y);
    else for(int i=0;i<4;i++) p+=ray*map(p).x;
    vec3 n=hit.y<.5?vec3(0,1,0):calcNormal(p,.0018);
    vec3 light=normalize(vec3(-.14+.84*sin(phase),.74+.18*cos(phase+.42),-1.));
    // One visibility term for both direct diffuse and the lamp reflection.
    float s=softShadow(p+.004*n,light,.015,6.,K);
    float ao=calcAO(p,n,.32);
    // A broad lamp swings across the binding. Its pool lags the angle.
    float beam=dot(p.xz,vec2(.47,-.78))+.28*sin(phase-.6);
    vec3 lamp=vec3(4.8,3.61,2.27)*s*(.16+.84*exp(-1.23*beam*beam));
    vec3 c;
    if(hit.y<.5)c=cover(p,ray,light,lamp,ao);
    else c=metal(p,n,ray,light,lamp,ao,hit.y);
#if DEBUG_MODE == 2
    return .5+.5*n;
#elif DEBUG_MODE == 5
    return vec3(s);
#endif
    return tonemapAgX(c*1.34*exp(-.21*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 uv=(2.*(fragCoord+(vec2(i,j)+.5)/float(AA)-.5)-iResolution.xy)/iResolution.y;
        c+=scene(uv);
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1.);
}
