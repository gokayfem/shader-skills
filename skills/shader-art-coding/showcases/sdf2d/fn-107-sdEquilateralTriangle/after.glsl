// Pelagic lantern | triangular diatom in dark-field illumination
// @render time=0.52
const float SIDE_HALF = 0.84;
const float CORNER = 0.118;
const float SWELL = 0.033;
const float EXPOSURE = 1.15;
const int AA = 3;
const float CYCLE = 6.28318530718;
float bell(float x){return exp(-x*x);}
mat2 turn(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}

// Suspended pennate shells outside the focal plane.
vec3 pennate(vec2 p,float w,float blur){
    p.y/=w;
    float r=length(p);
    float ribs=0.5+0.5*cos(p.x*69.0);
    float line=bell(p.y/(0.045+blur));
    float edge=bell((r-0.94)/blur);
    return vec3(0.13,0.58,0.62)*(edge+line*bell(r)+bell(r)*0.7+
        ribs*exp(-blur*10.0)*bell((r-0.66)/0.32)*2.5)*0.042/blur;
}
vec3 drift(vec2 p,float scale,float depth){
    vec2 q=p*scale;
    vec2 id=floor(q);
    vec2 seed=hash22(id);
    vec2 v=fract(q)-0.27-0.46*seed;
    float radius=mix(0.044,0.121,seed.x*seed.x)*depth;
    float u=length(v)/radius;
    return mix(vec3(0.09,0.48,0.61),vec3(1.0,0.56,0.12),smoothstep(0.78,0.96,seed.y))*
        (bell(u)+0.55*bell((u-0.82)/0.29))*seed.y*seed.y;
}
vec3 water(vec2 uv,vec2 flow){
    vec2 p=uv+0.055*flow;
    vec3 c=vec3(0.002,0.026,0.048)*exp(fbm(p*1.8,4)*1.3-0.77*p.x+0.45*p.y);
    c+=pennate(turn(-0.91)*(p-vec2(-1.53,0.57))*1.52,0.29,0.17);
    c+=pennate(turn(1.04)*(p-vec2(1.29,0.18))*1.65,0.245,0.105);
    c+=pennate(turn(-0.26)*(p-vec2(0.95,-0.95))*1.21,0.32,0.28);
    c+=drift(p,4.4,1.42)*0.24+drift(uv-0.038*flow,9.5,0.58)*0.48;
    return c;
}

// Coordinates in the sector of the nearest horn.
vec2 sector(vec2 p){
    p.x=abs(p.x);
    if(p.x>1.7320508*p.y)p=mat2(-0.5,0.8660254,-0.8660254,-0.5)*p;
    return p;
}
float shell(vec2 p){
    // Curved flanks, rounded tips and slight variation in silica deposition.
    vec2 q=p*(1.0+SWELL*(0.55-dot(p,p)));
    return sdEquilateralTriangle(q,SIDE_HALF)-CORNER+
        0.0035*(valueNoise(23.0*p)-0.5);
}
vec2 poreSite(vec2 p){
    vec2 size=vec2(1.0,1.73205);
    vec2 a=mod(p+size*0.5,size)-size*0.5;
    vec2 b=mod(p,size)-size*0.5;
    return dot(a,a)<dot(b,b)?a:b;
}
// A second, irregular packing of golden oil droplets in the plastids.
vec3 granules(vec2 p){
    vec2 id=floor(p);
    vec2 at=vec2(0.0);
    float nearest=4.0,seed=0.0;
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){
        vec2 cell=id+vec2(i,j);
        vec2 x=cell-p+0.12+0.76*hash22(cell);
        float d=dot(x,x);
        if(d<nearest){nearest=d; at=x; seed=hash12(cell+17.3);}
    }
    float r=sqrt(nearest)/(0.24+0.36*seed);
    float shine=bell(length(at-vec2(0.082,-0.13))/0.085);
    return vec3(1.0,0.32+0.32*seed,0.025)*(bell(r)*1.8+0.8*bell((r-0.92)/0.16))
        +vec3(2.8,2.2,1.15)*shine;
}
vec3 cytoplasm(vec2 p,float t){
    float noise=fbm(p*7.0,4);
    vec2 q=p+0.043*vec2(noise,fbm(p*8.0+13.0,3));
    q+=0.012*sin(11.0*p.yx+vec2(t,-t));
    vec2 s=sector(q);
    float lobe=length((s-vec2(0.0,0.455))*vec2(6.4,3.25));
    float mass=1.0-smoothstep(0.72,1.18,lobe+noise*0.55);
    float r=length(q);
    float core=bell(r/0.165);
    vec3 beads=granules(q*18.0);
    vec3 pigment=vec3(0.73,0.096,0.002)+beads*(0.65+0.65*noise);
    vec3 c=pigment*mass+vec3(0.35,0.078,0.002)*bell(lobe/1.33);
    c+=core*(vec3(0.005,0.15,0.21)+beads.bgr*0.34);
    c+=vec3(0.12,0.52,0.53)*bell((r-0.14)/0.012);
    return c;
}

vec3 sampleCell(vec2 uv,float t,vec3 bg){
    vec2 flow=vec2(cos(t),sin(t));
    vec2 p=uv+vec2(0.14,0.055)+vec2(0.054,0.032)*flow;
    p.y/=0.815+0.028*sin(t);
    p=turn(0.36+0.048*cos(t))*p;
    float d=shell(p);
    // Traveling excitation contour, dark at both ends of its path.
    float phase=fract(t/CYCLE+0.18);
    float wave=bell((d+0.93-1.25*phase)/0.092);
    vec3 scatter=vec3(0.018,0.17,0.22)*bell(d/0.063)*(0.43+wave);
    if(d>0.065)return bg+scatter;
    vec2 s=sector(p);
    vec2 horn=s-vec2(0.0,0.904);
    float hr=length(horn);
    vec2 e=vec2(0.002,0.0);
    vec2 g=vec2(shell(p+e)-shell(p-e),shell(p+e.yx)-shell(p-e.yx));
    g/=max(length(g),0.00001);
    float key=0.5+0.5*dot(g,vec2(-0.8,0.6));
    float side=shell(p+vec2(0.022,0.048));
    vec3 edge=vec3(0.022,0.19,0.21)*(0.32+key+0.28*cos(side*422.0));
    edge+=vec3(0.32,0.88,0.82)*bell(side/0.006);
    bg=mix(bg,edge,smoothstep(-0.004,0.004,-side)*smoothstep(-0.055,-0.005,side));

    // A refracted view through the valve. The pore network gradually
    // contracts around the three terminal processes.
    vec2 grid=turn(0.19)*(p*(1.0+0.23*dot(p,p))+
        0.026*vec2(valueNoise(p*4.0),valueNoise(p*5.0)))*13.6;
    vec2 a=poreSite(grid);
    vec2 seed=hash22(floor((grid-a)*10.0+0.5));
    a+=0.095*(seed-0.5);
    float r=length(a);
    float radius=0.235+0.119*seed.x;
    float field=smoothstep(0.068,0.13,-d)*smoothstep(0.098,0.151,hr);
    float opening=field*(1.0-smoothstep(radius-0.07,radius+0.05,r));
    float collar=field*bell((r-radius)/0.057);
    float flash=0.5+0.5*dot(a/max(0.01,r),vec2(-0.71,0.70));
    vec3 under=cytoplasm(p+vec2(0.006,0.022)+0.019*a*opening,t);
    vec3 silica=vec3(0.17,0.48,0.53);
    vec3 c=under*(0.66+opening*0.68)+silica*(0.032+0.13*valueNoise(p*44.0));
    c*=1.0-0.76*opening;
    c+=silica*collar*(0.09+flash*flash*1.16)*(0.38+seed.y);
    c+=vec3(0.76,0.96,1.0)*collar*pow(flash,17.0)*seed.y*2.6;
    c+=vec3(0.04,0.84,0.92)*wave*(0.13+collar+0.22*opening);
    // Ridged mantle, striae running normal to the growing margin.
    float along=dot(s,vec2(0.5,-0.8660254));
    float teeth=0.5+0.5*cos(287.0*along+valueNoise(s*19.0)*2.5);
    float rough=valueNoise(p*88.0);
    // The finer cribra sit behind each opening, in shadow under the lip.
    float meshRadius=length(poreSite(a*7.0));
    c+=opening*vec3(0.065,0.19,0.17)*bell((meshRadius-0.37)/0.14)*(0.15+flash);
    float glint=bell((r-radius+0.017)/0.032)*pow(flash,12.0);
    c+=field*glint*vec3(1.8,1.45,0.89)*rough*(0.18+key);
    float focus=bell((p.y-0.23+0.28*sin(t))/0.43);
    c+=vec3(2.6,2.3,1.84)*(0.2+focus)*bell((d+0.022)/0.003)*rough;
    float lip=bell((d+0.012)/0.007)+0.42*bell((d+0.036)/0.005)
        +0.8*bell((d+0.081)/0.005);
    c*=1.0-0.8*bell((d+0.051)/0.042);
    c+=silica*(0.26+key+wave)*(lip*(1.7+rough)+
        bell((d+0.058)/0.017)*(0.17+3.1*teeth)*rough);
    c+=vec3(1.7,1.6,1.1)*lip*(pow(key,5.0)+pow(1.0-key,9.0))*rough;
    float phi=atan(horn.y,abs(horn.x)+0.000001);
    vec2 local=horn/max(hr,0.0001);
    float grazing=0.5+0.5*dot(local,vec2(0.6,0.8));
    float spokes=0.5+0.5*cos(phi*14.0);
    c=mix(bg*0.44+vec3(0.002,0.032,0.041),c,smoothstep(0.024,0.072,hr));
    c+=vec3(0.81,0.49,0.16)*bell((hr-0.032)/0.005)*(1.0-grazing);
    c+=vec3(1.8,2.7,2.85)*bell((hr-0.059)/0.004)*grazing;
    c+=vec3(0.6,1.0,0.95)*bell((hr-0.096)/0.006)*pow(spokes,4.0);
    c+=silica*(bell((hr-0.047)/0.006)*(0.42+2.7*grazing)+bell((hr-0.083)/0.014)*spokes*1.3);
    return mix(bg,c,smoothstep(-0.002,0.004,-d))+scatter;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=CYCLE*fract(iTime/3.0);
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 bg=water(uv,vec2(cos(t),sin(t)));
    vec3 col=vec3(0);
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 off=((vec2(i,j)+0.5)/float(AA)-0.5)*2.0/iResolution.y;
        vec3 c=sampleCell(uv+off,t,bg);
        col+=tonemapAgXPunchy(c*EXPOSURE*exp(-0.23*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(col/float(AA*AA))+ditherTPDF(fragCoord,0),1.0);
}
