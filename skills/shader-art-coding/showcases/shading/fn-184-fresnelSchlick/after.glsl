// MORPHO — rain in the understory
// @render time=1.32
#define DEBUG_MODE 0 // 5 isolates the water Fresnel weight at 4x
#define SAMPLES 20
const float waterF0=.02;
const float contactHeight=.44; // centre height in radii
float phase; // one cycle every three seconds
vec3 sun;
float bell(float x){return exp(-x*x);}
float cut(float x,float w){return 1.-smoothstep(-w,w,x);}

// Warp into the fan of cells between veins.
vec3 wing(vec2 p){
    float y=p.y-.36*p.x+.11*p.x*p.x;
    float u=p.x+.27*y;
    float v=y/max(.23,1.+.19*p.x)+.035+.032*sin(3.1*u+2.*y);
    float grain=gradientNoise(p*47.);
    float d=abs(fract(v*1.24)-.5)*.806;
    float fork=abs(v+.403+.51*max(0.,u-.33));
    d=min(d,fork);
    float drift=gradientNoise(vec2(u*3.,v*7.));
    vec2 q=vec2(16.*u+1.19*sin(6.*v)+drift,22.*v+.55*sin(5.*u+3.*v)+.3*drift);
    q+=.42*vec2(gradientNoise(.44*q),gradientNoise(.37*q+17.));
    // Shingles grow toward the margin. Resolve overlaps in root order.
    float a=.5,h=0.,b=0.,ribs=0.,w=.5;
    for(int i=-1;i<=1;i++){
        float row=floor(q.x)+float(i);
        float k=q.y+.5*row+.32*hash11(row);
        for(int j=-1;j<=1;j++){
            vec2 cell=vec2(row,floor(k)+float(j));
            vec2 r=hash22(cell);
            float x=q.x-row+.53*(r.x-.5);
            float z=(k-cell.y-.5+.21*(r.y-.5)+.12*x*(r.x-.5))/(1.04+.29*r.y);
            float rib=39.*z+4.*r.y;
            float edge=x-1.31*z*z+.047*cos(rib)+.035*grain;
            if(edge>0. && abs(z)<.505 && x<2.4){
                a=r.x; w=r.y; h=z; b=edge; ribs=cos(rib);
            }
        }
    }
    float tilt=.38*p.x+.8*p.y+.28*sin(phase)+.26*drift+.39*(a-.5)+.22*h-.19;
    float flash=bell(tilt*2.5);
    vec3 pigment=mix(vec3(.009,.038,.168),vec3(.004,.39,.54),smoothstep(-.31,.53,tilt+.45*w));
    float margin=u+.17*sin(7.8*v)+.22*drift+.2*a;
    pigment=mix(pigment,vec3(.054,.029,.018),smoothstep(.83,1.04,margin));
    // Broken submarginal markings follow the cell, including worn edges.
    vec2 mark=vec2(u,v)-vec2(1.26,.01);
    mark.x-=.32*mark.y;
    float spot=length(mark*vec2(1.23,1.55));
    spot=min(spot,length((mark-vec2(.033,.19))*vec2(2.2,3.2)));
    spot=min(spot,length((mark-vec2(-.048,-.185))*vec2(1.8,3.7)));
    spot+=.062*a+.069*drift+.021*grain;
    pigment=mix(pigment,vec3(1.24,.85,.46),cut(spot-.19,.022));
    float ridge=(.68+.32*ribs)*(.38+.62*cut(abs(h)-.41,.11));
    float relief=(.26+.74*smoothstep(.0,.26,b))+.52*bell((b-.037)*33.);
    vec3 c=pigment*(.42+1.95*flash)*(.41+1.02*a)*ridge*relief;
    c+=vec3(.27,.48,.57)*bell((tilt+.12*ribs)*11.)*ridge*relief*w*w;
    // Scales creep up the sides of the vein, leaving its crown exposed.
    float vein=d+.002*grain-.004*drift;
    float lip=.008*(w-.5)+.004*cos(h*6.);
    float width=max(.007,.019-.005*p.x);
    vec3 chitin=vec3(.015,.009,.008)*(.8+grain)+vec3(.083,.072,.052)*bell((vein/width-.57)*4.)*max(.0,.69+grain+drift);
    return mix(chitin,c*(1.-.72*bell(vein/.053)),smoothstep(width+lip,width+lip+.006,vein));
}
vec3 canopy(vec3 r){
    float hole=r.y-.3*r.x+.36*gradientNoise(3.1*r.xy+1.5*r.z)+.18*gradientNoise(9.*r.yz);
    vec3 sky=vec3(.038,.06,.09)+vec3(2.,3.3,4.3)*smoothstep(.29,.42,hole);
    float angle=length(r-sun);
    sky+=vec3(1.,.83,.57)*(310.*cut(angle-.085,.012)+21.*bell(angle*4.));
    sky+=vec3(32.,16.,4.)*bell(length(r-vec3(.84,.47,.27))*8.);
    sky+=vec3(6.,9.,12.)*bell((r.y-.86-.3*r.x)*19.);
    return sky;
}
vec3 picture(vec2 p){
    vec2 q=vec2(0.);
    float dist=99.,rad=.1,shadow=1.;
    vec2 shape=vec2(1.);
    vec3 drops[12]=vec3[12](
        vec3(-.31,-.036,.425),vec3(.72,.268,.184),vec3(-.96,-.48,.097),
        vec3(.35,.535,.056),vec3(.466,.418,.034),vec3(.81,-.48,.087),
        vec3(-1.23,.05,.146),vec3(-.88,.182,.043),vec3(-.18,.51,.04),
        vec3(.545,-.37,.029),vec3(-1.10,-.338,.026),vec3(.20,-.268,.053));
    for(int i=0;i<12;i++){
        float r=drops[i].z;
        // Pinned beads flex slightly in the breeze. Opposite changes of
        // the two axes preserve volume. The smaller beads lead the large one.
        float stretch=1.+.032*sin(2.*phase-4.*r)+.019*cos(phase+float(i));
        vec2 axes=vec2(stretch,1./stretch);
        vec2 s=(p-drops[i].xy)/(r*axes);
        vec2 offset=s+.60*sun.xy;
        shadow*=1.-.89*cut(length(offset)-1.04,.55);
        shadow*=1.-.72*bell((length(s)-.87)*3.);
        if(length(s)<dist){q=s;dist=length(s);rad=r;shape=axes;}
    }
    if(dist>=1.){
#if DEBUG_MODE == 5
        return vec3(0.);
#else
        return wing(p)*shadow;
#endif
    }
    float height=sqrt(max(0.,1.-dist*dist));
    vec3 n=normalize(vec3(q/shape,height));
    // Orthographic view along -Z gives NoV = n.z.
    vec3 F=fresnelSchlick(n.z,vec3(waterF0));
    vec3 ray=vec3(0,0,-1);
    vec3 T=refract(ray,n,.75);
    vec2 foot=q*shape-T.xy*(contactHeight+height)/T.z;
    // Broad caustic on the sunward ray bundle's far side.
    float focus=bell(length(foot+.72*sun.xy)*3.7);
    vec3 c=wing(p+rad*(foot-q*shape))*(.21+6.5*focus);
    c+=vec3(1.2,.76,.29)*bell(length(foot+.62*sun.xy)*13.);
    vec3 R=reflect(ray,n);
    vec3 env=canopy(R);
    // A grazing ray sees the adjacent wing reflected back into the bead.
    if(R.z<0.){
        vec2 hit=p+rad*R.xy*(height+contactHeight)/max(.18,-R.z);
        vec3 bounce=wing(hit)*1.5;
        // Wing cuticle catches skylight near the horizon.
        vec3 cuticle=fresnelSchlick(-R.z,vec3(.045));
        bounce=mix(bounce,canopy(vec3(R.xy,-R.z)),cuticle);
        bounce+=vec3(.6,1.3,1.6)*bell((R.z+.89)*11.)*smoothstep(-.45,.5,-q.x+q.y);
        env=mix(env,bounce,smoothstep(0.,.28,-R.z));
    }
#if DEBUG_MODE == 5
    return F*4.;
#endif
    return mix(c,env,F);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    sun=normalize(vec3(-.65+.34*sin(phase),.62+.24*cos(phase),.52));
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 c=vec3(0.);
    for(int j=0;j<SAMPLES;j++){
        float f=float(j)+.5;
        float angle=f*2.399963;
        vec2 disc=vec2(cos(angle),sin(angle))*sqrt(f/float(SAMPLES));
        float blur=.008*pow(abs(uv.y-.48*uv.x-.11),2.);
        vec2 p=uv+disc*(1.25/iResolution.y+blur);
        c+=tonemapAgXPunchy(picture(p)*1.97*exp(-.43*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(c/float(SAMPLES))+ditherTPDF(fragCoord,0),1.);
}
