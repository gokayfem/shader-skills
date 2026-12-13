// Last rain | an autumn leaf in the canopy
// @render time=0.65
const int samples=32;
const float wind = 0.055;
const uint seed = 17u;
float bell(float x){ return exp(-x*x); }
vec2 pairAt(vec2 id,uint stream){
    uvec2 h=pcg3d(uvec3(uvec2(ivec2(id)),seed+stream)).xy;
    return uintToUnit(h);
}
// Distance difference between the two closest growing cells
float wall(vec2 p){
    vec2 ds=vec2(20.);
    for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
        vec2 k=floor(p)+vec2(i,j);
        vec2 r=k+.09+.82*pairAt(k,3u)-p;
        float d=dot(r,r);
        ds=vec2(min(ds.x,d),min(ds.y,max(ds.x,d)));
    }
    return sqrt(ds.y)-sqrt(ds.x);
}
// Rounded vascular bundles. One side catches the sky, the other occludes the blade.
vec3 tissue(vec2 p){
    float f=fbm(p*3.4,6);
    float y=p.y+.235-.06*p.x*p.x+.013*sin(5.*p.x);
    float x=p.x-.82*abs(y)-.28*y*y+.04*f+.13*sign(y)+.09*sin(p.x*2.);
    float branch=(fract(x*1.64+.5)-.5)/2.36;
    vec2 q=vec2(x,y)+.026*vec2(f,fbm(p*8.,3));
    float lace=wall(q*vec2(9.,13.));
    float pores=wall(p*72.);
    float u=y/(.038-.009*p.x);
    float v=branch/(.014-.008*smoothstep(.0,1.2,abs(y)));
    float grain=valueNoise(vec2(p.x*24.,y*222.));
    float pigment=smoothstep(-.29,.47,f*.68+.29*p.x+.22*sin(p.x*3.+p.y*2.)+.09*pores);
    vec3 c=mix(vec3(.11,.003,.012),vec3(1.24,.145,.008),pigment);
    c=mix(c,vec3(1.6,.61,.045),smoothstep(.38,.86,f+.43*p.x));
    c*=.49+.55*valueNoise(p*124.)+.37*pores;
    c*=1.-.62*bell((v-.99)/.96);
    c+=vec3(.68,.24,.032)*smoothstep(.42,1.3,abs(u))*(.44*bell(lace/.076)+.11*bell(lace/.27));
    c=mix(c,vec3(.92,.31,.054)*(.43+.7*bell((v+.52)/.51)),.86*bell(v));
    c*=1.-.76*bell((u+1.25)/1.05);
    c=mix(c,vec3(1.,.39,.073)*(.28+.73*bell((u-.58)/.64))*(.55+.72*grain),1.-smoothstep(.67,1.24,abs(u)));
    c+=vec3(.43,.39,.28)*bell((u-.61)/.15)*grain;
    return c;
}
// xy in contact radii, z radius
vec3 beads(vec2 p,float scale,uint stream){
    vec2 k=floor(p*scale);
    vec2 s=pairAt(k,stream);
    float radius=(.023+.176*pow(pairAt(k,stream+1u).x,3.))/scale;
    // Reserve the complete shadow footprint, even at a cell boundary.
    float pad=max(.105,2.15*radius*scale);
    vec2 v=p-(k+mix(vec2(pad),vec2(1.-pad),s))/scale;
    return vec3(v/radius,radius);
}
// Accumulate all projected shadows independently of visibility.
void wet(inout vec3 c, inout vec3 visible,vec3 bead,vec2 sun){
    vec2 a=bead.xy;
    float size=smoothstep(.03,.3,bead.z);
    a.y*=1.+.095*size;
    a.x+=size*(.068*a.y*a.y+.035*sin(4.*a.y));
    float r=length(a);
    if(r>2.)return;
    float along=dot(sun,a);
    float side=dot(vec2(-sun.y,sun.x),a);
    float shade=length(vec2((along+.48)*.84,side));
    c*=1.-.79*(1.-smoothstep(.64,1.24,shade));
    c*=1.-.57*bell((r-1.)/.096);
    c*=1.+2.2*bell((shade-.68)/.089)*bell((along+1.27)/.32);
    if(r<1.)visible=vec3(a,bead.z);
}
vec3 rain(vec2 p,vec2 sun,inout vec3 c){
    vec3 b=vec3(0.);
    vec2 mainCenter=vec2(-.24,.17);
    wet(c,b,vec3((p-mainCenter)/.304,.304),sun);
    for(int i=0;i<2;i++){
        vec3 a=beads(p,i==0?1.58:5.1,11u+uint(i)*2u);
        vec2 center=p-a.xy*a.z;
        if(length(center-mainCenter)<.344+a.z)continue;
        if(i==1){
            vec3 parent=beads(center,1.58,11u);
            if(length(parent.xy)*parent.z<parent.z+a.z+.012)continue;
        }
        wet(c,b,a,sun);
    }
    return b;
}
// A bright opening framed by branches in the reflected hemisphere.
vec3 canopy(vec3 R,float t){
    vec2 q=1.45*R.xy/max(.48,1.+R.z)+vec2(.13*sin(t),.08*cos(t));
    float woods=fbm(q*4.,6);
    float gap=smoothstep(-.06,.06,.50-length((q-vec2(-.32,.57))*vec2(.76,1.18))+.81*woods);
    float twig=abs(q.y+.52*q.x-.39+.035*sin(q.x*9.)+.024*woods);
    gap*=smoothstep(.012,.032,twig);
    vec3 sky=mix(vec3(.015,.038,.042),vec3(3.7,7.3,10.9),gap);
    sky+=vec3(.15,.28,.48)*smoothstep(-.3,.44,R.y);
    sky+=vec3(1.,.63,.31)*smoothstep(.67,.95,-R.y);
    return sky;
}
vec3 scene(vec2 uv,float t,float footprint){
    vec2 p=mat2(.908,-.42,.42,.908)*uv;
    p.y+=wind*sin(t+.85*p.x)+.021*cos(2.*t+p.x);
    vec2 sun=normalize(vec2(-.61+.22*sin(t),.79));
    vec3 c=tissue(p);
    vec3 d=rain(p,sun,c);
    vec2 a=d.xy;
    float r=length(a);
    float along=dot(sun,a);
    float crossSun=dot(vec2(-sun.y,sun.x),a);
    // Water to air index ratio inverted for the incoming camera ray.
    if(d.z>0.){
        float z=sqrt(1.-r*r);
        vec3 n=normalize(vec3(a+z*z*vec2(.085*sin(t-.45),.056*cos(t)),z));
        vec3 R=reflect(vec3(0,0,-1),n);
        vec3 L=normalize(vec3(sun,.38+.18*sin(t)));
        vec3 ray=refract(vec3(0,0,-1),n, .7502);
        vec2 hit=p+d.z*.91*z*ray.xy/max(.1,-ray.z);
        c=tissue(hit)*(.19+.86*smoothstep(.01,.68,z))*(1.-.56*along);
        // Concentrate transmitted light on the tissue opposite the sun.
        float focus=length(vec2(along+.17,crossSun*.83));
        float arc=bell((focus-.64)/.058)*smoothstep(.01,.73,-along);
        c+=vec3(1.,.47,.09)*((arc*1.9+.73*bell((focus-.56)/.19)*smoothstep(.18,.7,-along))*(.14+1.8*c.r)*bell((crossSun-.12)/.59));
        float fresnel=.023+.977*pow(max(0.,1.-n.z),5.);
        vec3 sky=canopy(R,t);
        // Spread subpixel glints over the projected aperture.
        float spread=clamp(.50*footprint/d.z,0.,.86);
        sky=mix(sky,vec3(.38,.63,.87)*smoothstep(.05,.85,R.y),spread);
        float sunDist=length(R-L);
        sky+=vec3(1.,.89,.69)*((.9526*bell(sunDist/(.063+spread))/(.00397+spread*(.126+spread))+8.*bell(sunDist/.23))*(1.-spread));
        c*=.42+.58*smoothstep(.04,.45,z);
        c=mix(c,sky,fresnel);
        c+=vec3(.17,.25,.32)*bell((r-.86)/.046)*smoothstep(.31,.87,along)*valueNoise(15.*R);
        c+=(1.-spread)*vec3(.82,.93,1.)*bell((r-.954)/.016)*smoothstep(.37,.96,along);
    }
    float beam=.29+1.25*bell((p.x-.31*p.y+.25+.36*sin(t))/.94);
    return c*beam*exp(-.37*dot(uv,uv))+vec3(.001,.004,.008);
}
// Tilted focal plane through the main lens, fixed aperture pattern.

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0.);
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    float blur=.011*smoothstep(.30,1.22,abs(uv.y-.31*uv.x-.12));
    for(int i=0;i<samples;i++){
        float angle=2.399963*float(i);
        vec2 disk=vec2(cos(angle),sin(angle))*sqrt((float(i)+.5)/float(samples));
        vec2 q=uv+(1.22/iResolution.y+blur)*disk;
        sum+=tonemapACES(scene(q,6.2831853*fract(iTime/3.),blur+1./iResolution.y));
    }
    fragColor=vec4(linearToSrgb(sum/float(samples))+ditherTPDF(fragCoord,0),1.);
}
