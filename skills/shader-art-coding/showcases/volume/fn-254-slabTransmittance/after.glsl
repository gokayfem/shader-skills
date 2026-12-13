// Sanguinello — transmission study on a circular light stage
// @render time=0.25
const float cutMM = 2.8;
vec3 through(vec3 sigma, float mm) {
    return vec3(slabTransmittance(sigma.r, mm),
                slabTransmittance(sigma.g, mm),
                slabTransmittance(sigma.b, mm));
}
// Distances to the nearest two vesicle sites and a pigment seed.
vec3 sacs(vec2 p) {
    vec3 hit = vec3(9.);
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 id = floor(p)+vec2(i,j);
        vec2 v = id + .14 + .72*hash22(id) - p;
        float d = length(v);
        if(d<hit.x) hit=vec3(d,hit.x,hash12(id+65.));
        else hit.y=min(hit.y,d);
    }
    return hit;
}
const float tilt=.76;
const float sweep=.82;
float small(float x,float y,float k){
    float h=max(k-abs(x-y),0.);
    return min(x,y)-h*h*.25/k;
}
float sq(float x){return x*x;}
float bell(float x){return exp(-x*x);}
float peel(vec2 p){
    return length(p*vec2(.982,1.012))+.038*fbm(p*3.,4)+.009*fbm(p*23.,3);
}
struct Cut {
    float height;
    float edge;
    float flesh;
    float pore;
    float pit;
    float juice;
    float fibre;
    float vein;
    float tint;
};
Cut sampleCut(vec2 p,float lime){
    Cut c;
    float r=peel(p);
    float n=fbm(p*7.,4);
    float grain=fbm(p*85.,3);
    vec2 q=p+vec2(.036,-.024)+.031*vec2(n,fbm(p*6.+13.,4));
    float a=atan(q.y,q.x+1e-7);
    float angle=6.2831853/(12.-2.*lime);
    // Distort the radial divisions while holding their common origin.
    a+=.079*sin(4.*a+lime)+.044*sin(3.*a+1.)+.032*sin(2.*a+length(q)*7.);
    float index=floor(a/angle+.5);
    float b=mod(index,12.-2.*lime)*angle;
    vec2 u=vec2(cos(b),sin(b));
    vec2 s=length(q)*vec2(cos(a-b),sin(a-b));
    vec2 grid=vec2(s.x,s.y*(1.24-.56*s.x)+.044*sin(s.x*5.+b*2.));
    vec3 v=sacs(grid*vec2(9.,38.)+u*42.+.36*n+.084*grain);
    float border=v.y-v.x;
    float wall=s.x*tan(angle*.5)-abs(s.y);
    float rim=.906-r+.042*n+.006*grain+.016*lime;
    float gap=small(wall-.007-.005*n,rim,.14);
    gap=small(gap,length(q)-.056-.055*hash12(vec2(mod(index,12.-2.*lime),71.)),.05);
    c.edge=1.-r;
    c.flesh=smoothstep(-.006,.006,gap+.005*grain);
    c.pit=1.-smoothstep(.022,.04,length(q)-.16*abs(sin(6.*a))*.15+.049*n+.013*grain);
    c.juice=smoothstep(.0,.49,border);
    c.fibre=bell((wall+.003)/.004);
    c.tint=.51+.51*n+.23*(v.z-.5)+.18*sin(3.*b)+.14*fbm(p*19.,3);
    c.vein=smoothstep(.0,.058,gap);
    c.pore=grain;
    float relief=.009*c.juice+.004*v.z+.0013*grain;
    c.height=mix(.004*grain+.005*n,relief,c.flesh)
        -.021*c.pit-.026*sq(1.-smoothstep(.0,.026,c.edge))
        -.004*bell((gap+.002)/.007)+.003*fbm(p*29.,3);
    return c;
}
vec2 lightOffset;
vec3 key;
vec3 gloss(vec3 normal,float rough){
    vec3 h=normalize(key+vec3(0.,-.65,tilt));
    float d=1.-max(0.,dot(normal,h));
    return vec3(1.,.94,.8)*(2.9*exp(-d/rough)+.16*exp(-d/.082));
}
vec3 sliceColor(vec3 base,vec2 p,float lime,float px){
    float t=.093+.014*lime;
    float r=length(p);
    if(r>1.52) return base;
    float foot=peel(p+vec2(0.,t));
    float shade=smoothstep(.91,1.32,peel(p+vec2(-.093,t+.087)));
    base*=mix(.29,1.,shade)*mix(.23,1.,smoothstep(.986,1.08,foot));
    if(min(r,length(p+vec2(0.,t)))>1.065) return base;
    Cut c=sampleCut(p,lime);
    vec2 dir=p/max(.001,r);
    float oil=fbm(p*vec2(102.,64.),3);
    float side=clamp((1.-foot)/t,0.,1.);
    float gland=sacs(vec2(dir.x*48.,dir.y*47.+side*3.)).x;
    vec3 rind=mix(vec3(.9,.13,.003),vec3(.14,.32,.005),lime);
    vec3 surface=rind*(.5+.42*oil+.18*fbm(p*14.,3));
    surface*=.86+.27*smoothstep(.06,.28,gland);
    surface*=.24+.76*max(0.,-dir.x)*(.4+.6*side);
    surface*=.31+.69*smoothstep(0.,.45,side);
    surface+=vec3(.025,.064,.095)*bell((dir.x-.83+oil*.063)/.12)*side;
    base=mix(base,surface,1.-smoothstep(1.-px,1.+px,foot));
    if(c.edge < -px) return base;
    vec2 dh=vec2(sampleCut(p+vec2(.003,0.),lime).height,
                 sampleCut(p+vec2(0.,.003),lime).height)-c.height;
    vec3 normal=normalize(vec3(-dh,.0056));
    float diffuse=max(0.,dot(normal,key));
    float fleck=fbm(p*158.,2);
    float path=cutMM*(1.+.12*p.x)*mix(.76,1.14,c.juice)*(1.+.12*c.pore);
    vec3 sigma=mix(vec3(.12,.89,2.35),vec3(1.21,3.18,3.7),smoothstep(.18,.9,c.tint));
    sigma=mix(sigma,vec3(.79,.56,1.58)*(.82+.7*c.tint),lime);
    vec2 delta=p-lightOffset;
    float slant=sqrt(1.+1.16*dot(delta,delta));
    // Two matched light ports. The same offset changes both the ray
    // length inside each cut and the irradiance at its entrance.
    vec3 beam=through(sigma,path*slant)*13./(slant*slant*slant);
    vec3 juice=beam*(.39+.61*c.vein)+mix(vec3(.044,.002,.001),vec3(.046,.074,.003),lime)*diffuse;
    vec3 pith=mix(vec3(1.,.68,.33),vec3(.79,.91,.42),lime);
    pith*=(.22+.66*diffuse+.17*c.pore+.11*fleck);
    pith*=.64+.46*smoothstep(.032,.12,c.edge);
    pith*=1.-.96*c.pit;
    pith*=1.-.42*c.fibre;
    pith+=vec3(.27,.115,.022)*bell((c.edge-.06)/.035)*max(0.,-dir.x);
    pith*=.78+.22*smoothstep(.0,.15,r);
    vec3 face=mix(pith,juice,c.flesh);
    face=mix(face,rind*(.37+.58*diffuse+.34*oil),1.-smoothstep(.023,.048,c.edge+.01*c.pore));
    face+=gloss(normal,.0026)*mix(.07,.51,c.flesh)*(.65+.48*c.pore);
    return mix(base,face,smoothstep(-px,px,c.edge));
}
// A sparse field of pinned spherical caps. Distort only the plate or
// cut interior, so no ray crosses the unsupported edge of a slice.
vec3 bead(vec2 p,float scale,float salt){
    vec2 g=p*scale+salt;
    vec2 id=floor(g);
    vec2 h=hash22(id+123.2);
    float size=.022+.215*pow(hash12(id+2.),4.);
    vec2 v=fract(g)-.32-.36*h;
    v.x*=.91+.23*h.y;
    return vec3(v/scale,size/scale);
}
vec3 drops(vec2 p){
    vec3 a=bead(p,4.9,13.67);
    vec3 b=bead(p,13.,71.65);
    if(length(a.xy)<a.z*1.52) return a;
    return b;
}
vec3 meniscus(vec3 color, vec3 drop, float px, float wet){
    vec2 v=drop.xy/drop.z;
    float d=length(v);
    float aa=min(.42,px/drop.z);
    float mask=1.-smoothstep(1.-aa,1.+aa,d);
    float shadowDist=length(v+key.xy*.39);
    color*=1.-wet*.58*(1.-smoothstep(.83,1.29,shadowDist));
    vec3 n=vec3(.9*v,sqrt(max(.0,1.-.81*d*d)));
    vec3 h=normalize(vec3(key.xy,1.+key.z));
    float spot=length((n.xy-h.xy)*vec2(.76,1.4));
    vec3 reflection=vec3(1.,.94,.77)*(3.9*bell(spot/(.086+.22*aa))+.105*bell(spot/.29));
    reflection+=vec3(.18,.29,.36)*bell((d-.91)/.075)*max(0.,v.y);
    float focus=bell((length(v+key.xy*.84))/.24);
    vec3 body=color*(1.05-.63*pow(min(1.,d),4.)+focus*4.);
    return mix(color,body+reflection+vec3(.094,.16,.145)*focus,wet*mask);
}
vec3 photograph(vec2 uv,float phase){
    vec2 p=uv/vec2(1.,tilt);
    vec2 orange=vec2(-.65,.174);
    vec2 lime=vec2(1.025,-.389);
    const float R=.984;
    const float L=.606;
    vec3 drop=drops(p);
    vec2 center=p-drop.xy;
    float clearance=min(length(center-orange)-R,length(center-lime)-L);
    float wet=max(smoothstep(.14,.24,clearance),1.-smoothstep(-.24,-.17,clearance));
    wet*=smoothstep(.003,.01,drop.z);
    wet*=smoothstep(.41,.67,valueNoise(center*3.4+2.));
    wet*=1.-smoothstep(.87,.97,max(abs(center.x)/1.77778,abs(center.y)*tilt));
    float rad=length(drop.xy)/drop.z;
    p-=drop.xy*wet*.49*(1.-smoothstep(.67,1.,rad));
    lightOffset=vec2(sweep*sin(phase),.42*cos(phase));
    key=normalize(vec3(-.46+.23*sin(phase),.82,.73+.14*cos(phase)));
    float px=1.1/iResolution.y;
    float stone=fbm(p*3.,5)+.32*fbm(p*vec2(42.,89.),3);
    vec3 col=vec3(.026,.053,.068)*(.58+.49*stone)*(.91+.36*p.y);
    col+=vec3(.14,.26,.28)*bell((p.x-.09-.63*p.y)/.59)*smoothstep(-.4,1.6,p.y)*(.75+.51*stone);
    col=sliceColor(col,(p-lime)/L,1.,px/L);
    col=sliceColor(col,(p-orange)/R,0.,px/R);
    return meniscus(col,drop,px,wet)*(1.-.118*dot(uv,uv));
}
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec3 col=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 offset=(vec2(i%2,i/2)-.5)*.5;
        vec2 p=(2.*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        col+=.25*tonemapAgX(photograph(p,6.2831853*mod(iTime,3.)/3.));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
