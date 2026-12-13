// Medusa | copper in the thermocline
// @render time=0.35
// @variant DEBUG_MODE=5
#define DEBUG_MODE 0 // 0 beauty | 5 filtered pigment
const float TURN = 6.283185307;
const float RAYS = 16.0; // keep integral at the azimuth seam
const float PULSE = .074;
const vec3 AMBER = vec3(1.,.32,.079);
const vec3 ICE = vec3(.45,.85,1.);

float squareM(float x){return x*x;}
float bloomM(float x){return exp(-x*x);}
vec3 sea(vec2 p,float t){
    vec2 v=p+vec2(.016*cos(t),.025*sin(t));
    float beam=.35+.5*valueNoise(v*vec2(2.,1.))+.15*valueNoise(vec2(9.*v.x-4.*v.y,v.y));
    vec3 c=vec3(.001,.016,.025)*exp(2.*p.y+.45*p.x)*beam;
    c+=vec3(.002,.048,.071)*exp(-1.9*length(v-vec2(.9,.68)));
    for(int i=0;i<5;i++){
        float j=float(i);
        vec2 q=p*(1.6+j*j*1.55)+j*9.0+.27*vec2(cos(t+j),sin(t));
        vec2 id=floor(q);
        float r=length(fract(q)-.19-.62*hash22(id));
        float dust=pow(hash12(id+8.),5.);
        c+=ICE*exp(-r*r*(65.+j*j*43.))*dust*(.012+.009*j*j);
    }
    return c;
}
// Thin strands: integrate projected diameter across a pixel normal to the curve.
float fibre(float d,float w){
    float fw=max(.0001,fwidth(d));
    return clamp((w+.5*fw-abs(d))/fw,0.,min(1.,2.*w/fw));
}
vec3 portrait(vec2 uv,float t){
    float stroke=sin(t);
    vec2 axis=vec2(.852525,.522687);
    vec2 u=uv-vec2(.565,.085)-axis*.066*cos(t);
    vec2 p=vec2(dot(u,vec2(axis.y,-axis.x)),dot(u,axis));
    float radius=.69+PULSE*stroke;
    float h=.578-.066*stroke, tilt=.225+.028*sin(t+.6);
    float px=2./iResolution.y;
    vec3 c=sea(uv,t);
    // Far skirt, seen through the cavity.
    float ring=length(p/vec2(radius,tilt));
    c+=AMBER*(.11*bloomM((ring-.94)*19.)+.49*bloomM((ring-.94)*62.))*smoothstep(.055,.17,p.y);
    for(int i=0;i<32;i++){
        float k=float(i);
        vec2 seed=hash22(vec2(k,18.));
        float a=k*TURN/32.+.052;
        float d=-p.y-tilt*sin(a)+.022;
        float s=max(d,0.);
        float drag=smoothstep(0.,1.45,s);
        float tail=1.1+.82*seed.x+.16*sin(a)-.14*abs(cos(a));
        float x=radius*cos(a)*(1.-.31*s)-.125*s*s;
        x+=s*(.063*sin((4.+seed.x*2.)*s-t+k)+.029*sin(9.*s-2.*t+k));
        x+=.12*drag*sin(3.*s-t)+.009*s*sin(19.*s-t+8.*seed.y);
        float bead=.7+.3*sin(128.*s+k+3.*sin(33.*s));
        float width=(.0012+.003*seed.y)*(1.-smoothstep(0.,tail,s)*.8)*(.76+.24*bead);
        float line=fibre(p.x-x,width);
        float shine=fibre(p.x-x+width*.64,width*.32);
        float fade=smoothstep(-.015,.014,d)*(1.-smoothstep(tail-.32,tail,s));
        vec3 tissue=mix(vec3(1.,.19,.041),vec3(1.,.74,.39),seed.y*seed.y);
        c+=fade*(tissue*(line*(.45+.5*bead)+.12*bloomM((p.x-x)*91.))+shine*.63)*(.59+.29*sin(a))*exp(-s*.42);
    }
    // Each arm is a stack of crimped, twisting membranes. Accumulate
    // optical thickness where a fold is nearly tangent to the viewing ray.
    for(int i=0;i<5;i++){
        float k=float(i);
        float s=max(0.,.295-p.y);
        float len=2.08-.118*k+.09*sin(4.*k);
        float taper=(1.-smoothstep(.55,len,s));
        float x=(k-2.)*.104-.126*s*s+.075*sin(s*6.+k*2.-t)+.056*sin(3.*s-t);
        float twist=s*(8.+k)+2.*k+.68*sin(13.*s-t+k)-.4*sin(t);
        float span=(.121+.025*sin(s*11.+k-t)+.045*sin(s*3.))*taper;
        float core=p.x-x;
        float life=smoothstep(0.,.27,taper)*smoothstep(0.,.21,s);
        float density=0.,scatter=0.,previous=0.;
        for(int j=0;j<=52;j++){
            float v=float(j)/26.-1.;
            float ripple=33.*s+6.*v+1.8*sin(s*16.-t+k)+k-t;
            float curl=twist+v*1.8+.63*sin(ripple)+.16*sin(2.3*ripple+v);
            float width=span*(1.+.22*sin(ripple)+.12*sin(ripple*3.+k));
            float dist=core-width*v*cos(curl);
            float thick=(.005+.014*taper*(.55+.45*cos(curl)))*(.46+.54*smoothstep(0.,.33,taper));
            // Match the variance of a finite projected membrane segment.
            float footprint=sqrt(thick*thick+squareM(dist-previous)/6.);
            float edge=j==0 ? 0. : .264*thick/footprint*bloomM(.5*(dist+previous)/footprint);
            previous=dist;
            density+=edge;
            scatter+=edge*(.27+.61*squareM(v)+.28*cos(curl))*(.65+.35*sin(ripple+v));
        }
        float lace=valueNoise(vec2(core*178.,s*138.+k));
        float lum=(.035*density+scatter)*(.43+.66*lace)*(.66+.34*cos(twist));
        vec3 arm=AMBER*lum+vec3(.86,.69,.39)*lum*lum*.55;
        c=c*exp(-density*.47*life)+life*(arm+.14*AMBER*density);
    }

    // Orthographic projection of an inclined pulsating half ellipsoid.
    float H=length(vec2(h,tilt));
    vec2 q=p/vec2(radius,H);
    float pleat=sin(49.*q.x+3.*q.y)*.006+.004*sin(q.y*42.+q.x*57.);
    q*=1.+pleat*(1.-smoothstep(.0,.76,q.y));
    float rr=length(q);
    float z=sqrt(max(0.,1.-dot(q,q)));
    float lat=(h*q.y+tilt*z)/H;
    vec2 disc=vec2(q.x,(h*z-tilt*q.y)/H);
    float angle=atan(disc.y,disc.x+.000001);
    float a=angle*RAYS/TURN;
    float lobe=cos(2.*TURN*a+.54*sin(7.*angle));
    float lip=lat+smoothstep(.42,.7,length(disc))*(.024*lobe+.021*sin(5.*angle)+.007*sin(47.*angle));
    float mask=(1.-smoothstep(1.-px,1.+px,rr))*smoothstep(-px*2.,px*2.,lip);
    vec2 st=vec2(disc.x,lat);
    float cloud=valueNoise(st*11.)+.56*valueNoise(st*27.);
    float speck=valueNoise(st*134.);
    float phase=a+.115*sin(6.*lat+2.*angle)+.084*cloud+.022*speck;
    // Unwrap screen differences to avoid a false wide footprint at +/- pi.
    vec2 slope=vec2(dFdx(phase),dFdy(phase));
    slope-=RAYS*floor(slope/RAYS+.5);
    float fw=max(.001,length(slope));
    float bands=filteredStripes(phase,fw);
    float needles=filteredStripes(phase*9.,fw*9.);
    float root=length(disc);
    float vein=abs(fract(phase)-.75);
    float ink=bands*smoothstep(.045,.26,root)*smoothstep(.025,.23,lip);
    ink*=.58+.42*smoothstep(.29,.71,cloud)+.15*(needles-.5);
    float rings=filteredStripes(lip*46.,fwidth(lip)*46.);
    float rim=exp(-abs(lip)*14.);
    float canal=exp(-vein*36.)*smoothstep(.08,.21,root)*(1.-smoothstep(.035,.21,fw));
    // Radial canals buckle the outer skin and break up the reflected skylight.
    vec2 gradient=valueNoiseD(st*32.).yz;
    float ridge=sin(TURN*phase)*smoothstep(.1,.5,root);
    vec3 N=normalize(vec3(q,z)+vec3(.012*gradient+.056*ridge*vec2(disc.y,-disc.x),0.));
    float key=max(0.,dot(N,vec3(-.82,.54,.21)));
    float fres=exp(-z*6.5);
    float glint=pow(max(0.,dot(N,normalize(vec3(-.74,.54,.38)))),65.);
    vec3 transmission=exp(-vec3(.19,1.68,2.54)*ink*1.8);
    vec3 inner=vec3(.008,.019,.027)+vec3(.24,.52,.59)*(.06+.15*cloud+.042*rings+.12*needles)*(.38+key);
    inner+=vec3(.74,.28,.09)*(.12+cloud)*exp(-squareM((root-.68)*7.));
    inner+=AMBER*rim*(.3+.88*rings+.24*lobe);
    vec3 gel=(c*.29+inner)*transmission;
    gel+=vec3(.73,.066,.007)*ink*(.18+key);
    gel+=vec3(1.,.65,.36)*(.25*canal+.026*speck+.014*needles)*(key+.4);
    gel+=vec3(1.,.83,.54)*(fres*(1.3+key*3.)+1.9*exp(-abs(lip)*126.));
    float sky=dot(N,normalize(vec3(-.48,.68,.55)));
    float strip=bloomM((sky-.924)*85.)*smoothstep(-.25,.56,q.y);
    float cells=smoothstep(.74,.95,speck);
    float flecks=cells*(.17+rim+canal)*(.3+key);
    gel+=ICE*glint*(.28+speck)+ICE*key*key*.14;
    gel+=vec3(.73,.93,1.)*(strip*.49+flecks*.55+fres*speck);
    gel+=AMBER*2.8*rim*rim*canal;
    c=mix(c,gel,mask);
#if DEBUG_MODE == 5
    c=vec3(bands*mask);
#endif
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 sum=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 off=vec2(float(i%2),float(i/2))-.5;
        vec3 col=portrait(uv+off/iResolution.y,TURN*fract(iTime/3.));
        sum+=.25*tonemapAgXPunchy(col);
    }
    fragColor=vec4(linearToSrgb(sum)+ditherTPDF(fragCoord,0),1.);
}
