// Ember | last rain on a copper beech
// @render time=1.34
const float WHITE = 4.0;
const float EXPOSURE = 1.0;
float phase;
float sqrE(float x){return x*x;}
float bellE(vec2 p){ return exp(-min(30.,dot(p,p))); }
float ridgeE(float x, float w){return exp(-min(30.,sqrE(x/w)));}

vec3 grove(vec2 p){
    vec2 q=p+vec2(.038*sin(phase+p.y),.013*cos(phase));
    float mist=valueNoise(2.6*q)+.45*valueNoise(6.2*q);
    vec2 warp=vec2(valueNoise(q*3.5),valueNoise(q*4.));
    float branch=valueNoise(q*vec2(6.,1.8)+warp*.61);
    vec3 c=vec3(.034,.106,.126)*(.13+mist*mist)*(.24+1.47*branch);
    c+=vec3(1.5,.73,.23)*bellE((q-vec2(1.08,.87))*1.72)*(.23+branch);
    // Out-of-focus sun breaks seen through the far canopy.
    for(int i=0;i<69;i++){
        vec2 h=hash22(vec2(float(i),19.));
        vec2 d=q-(h*vec2(4.,2.4)-vec2(2.,1.2));
        float depth=hash12(vec2(float(i),52.));
        d.x+=.025*depth*cos(phase+8.*h.y);
        float r=.034+.21*depth;
        float v=length(d)/r;
        float blur=.13+depth*.44;
        float aperture=1.-smoothstep(1.-blur,1.+blur,v);
        float hot=pow(h.x,3.)*pow(h.y,4.);
        vec3 tint=mix(vec3(.22,.52,.53),vec3(1.,.71,.35),h.y*h.y);
        c+=tint*(.045+.5*branch*branch+4.*hot)*(.22+.94*(1.-depth))
            *(aperture+.17*ridgeE(v-.89,blur));
    }
    return c;
}

float spine(float x){return .055*sin(3.*x)-.045*x*x;}
float margin(vec2 p){
    float u=clamp((p.x+2.55)/4.08,0.,1.);
    float a=abs(p.y-spine(p.x));
    float width=.82*pow(max(0.,sin(3.141593*u)),.89);
    float tooth=fract(8.6*p.x+.18*valueNoise(p*9.)+.28*sign(p.y-spine(p.x)));
    float cut=min(tooth,3.5*(1.-tooth));
    return width*(1.+.06*valueNoise(p*5.)-.056*cut+.012*valueNoise(p*105.))-a;
}

// Leaf space: the same relief field shades both the blade and its image in water.
float opening;
vec2 lightE;
vec3 leaf(vec2 p){
    float y=p.y-spine(p.x),a=abs(y);
    float x=p.x-.66*a-.59*a*a+.044*sign(y);
    float f=x*3.55+.19*sin(4.*x)+.095*valueNoise(p*12.)+.033*valueNoise(p*31.);
    float rib=fract(f+.5)-.5;
    vec2 st=vec2(x+.4*y,y);
    float large=valueNoise(p*5.3);
    float med=valueNoise(st*18.);
    vec3 grain=valueNoiseD(p*119.);
    float pulp=.55*large+.36*med+.22*valueNoise(p*44.)+.12*grain.x;
    vec4 net=voronoi(vec2(33.,44.)*st+.61*valueNoise(36.*p),.98);
    float mesh=net.y-net.x;
    float web=ridgeE(mesh,.118);
    float cells=hash12(net.zw);
    float twig=fract(16.*a+.41*abs(rib)+.26*med+.19*valueNoise(st*46.))-.5;
    float fine=ridgeE(twig,.065);
    float branch=ridgeE(rib,.037-.018*a);
    float mainRib=y/(.022-.009*p.x);
    float root=ridgeE(mainRib,.94);
    float senescence=smoothstep(.3,1.06,pulp+.24*p.x+.15*y);
    vec3 pigment=mix(vec3(.14,.003,.005),vec3(.88,.064,.006),senescence);
    pigment=mix(pigment,vec3(1.32,.51,.032),smoothstep(.55,1.1,pulp+.3*p.x));
    pigment*=.57+.33*cells+.36*web+.32*fine+.24*grain.x;
    // Buckling between ribs, shadowed furrows and translucent raised edges.
    pigment*=1.-.62*ridgeE(rib-.043,.069)-.22*ridgeE(rib+.073,.05);
    pigment=mix(pigment,vec3(1.33,.45,.054)*(.72+.42*med),branch*.72);
    pigment*=1.-.79*ridgeE(mainRib+1.08,1.13);
    pigment=mix(pigment,vec3(.95,.32,.051)*(.52+.25*grain.x+.32*med+.19*valueNoise(vec2(p.x*21.,y*175.))),root);
    float curl=.32*sin(6.283*f)+.48*sin(6.*y+2.*p.x);
    vec2 slope=vec2(curl,-sign(y)*curl)+grain.yz*.14;
    slope+=vec2(1.,-sign(y))*(rib*18.*ridgeE(rib,.073));
    slope.y+=1.18*mainRib*root;
    vec3 n=normalize(vec3(slope,1.));
    float sky=pow(max(0.,dot(n,normalize(vec3(.23,.56,1.)))),14.);
    float sun=bellE((p-vec2(opening,.24))*vec2(1.59,1.34));
    float freckle=smoothstep(.77,.91,valueNoise(st*57.)-.3*large);
    float light=(.099+2.7*sun)*(.83+.24*curl+.34*large);
    vec3 c=pigment*light*(1.-.9*freckle);
    c+=vec3(.11,.18,.25)*sky*(.22+.65*large)*(.2+.8*grain.x);
    c+=vec3(1.,.56,.16)*ridgeE(margin(p),.005)*(.29+sun);
    return c+vec3(.004,.002,.004);
}

// Pinned spherical cap. The transmitted ray meets the lamina at z=0.
vec3 dew(vec3 c,vec2 p,vec2 center,float r){
    vec2 q=(p-center)/r;
    q.y*=1.08;
    // Bound the deformation before its scale can fold back to zero.
    if(dot(q,q)>5.)return c;
    q*=1.+.032*sin(q.x*4.+.6)*q.y+.021*sin(q.y*6.);
    float d=length(q);
    if(d>2.)return c;
    vec2 L=normalize(lightE);
    float behind=dot(q,-L);
    float transverse=dot(q,vec2(-L.y,L.x));
    float shadow=1.-smoothstep(.66,1.18,length(q+.61*L));
    c*=1.-.78*shadow;
    c*=1.-.74*ridgeE(d-1.,.067);
    c+=vec3(1.,.43,.1)*ridgeE(behind-1.22+.6*transverse*transverse,.069)*ridgeE(transverse,.37)*(.08+.52*c);
    if(d>=1.)return c;
    vec3 n=vec3(q*.94,sqrt(1.-.8836*d*d));
    vec3 refl=reflect(vec3(0.,0.,-1.),n);
    vec3 ray=refract(vec3(0.,0.,-1.),n,.75);
    vec2 foot=p-r*ray.xy*(n.z-.341)/(.94*ray.z);
    vec3 base=leaf(foot);
    float F=.021+.979*pow(1.-n.z,5.);
    vec2 s=refl.xy/(1.39+refl.z);
    float canopy=valueNoise(s*6.)+.48*valueNoise(s*17.)+.25*valueNoise(s*41.);
    float clearSky=smoothstep(.58,.75,canopy+.75*refl.y-.29);
    vec3 env=mix(vec3(.045,.07,.069),vec3(1.9,3.6,5.8)*(.42+.54*canopy),clearSky);
    float key=length(n.xy-lightE);
    env+=vec3(1.,.91,.67)*(810.*ridgeE(key,.055)+44.*ridgeE(key,.16)+8.*ridgeE(key,.38));
    env+=vec3(.72,.84,1.)*ridgeE(refl.y-.58,.055)*clearSky*4.;
    float arc=ridgeE(behind-.65+.67*transverse*transverse,.16)*ridgeE(transverse,.48);
    float transmission=.225+.33*behind+.43*ridgeE(d-.78,.18)+3.6*arc;
    c=mix(base*max(.07,transmission),env,F);
    c+=vec3(1.,.42,.095)*arc*(.38+1.6*base.g);
    c*=1.-.78*smoothstep(.88,1.,d);
    return c;
}
vec3 sceneE(vec2 uv){
    float t=.32+.024*cos(phase);
    vec2 p=mat2(cos(t),-sin(t),sin(t),cos(t))*(uv*.945+vec2(.052,.12));
    float edge=margin(p);
    if(edge<=0.)return grove(uv)*.31;
    vec3 c=leaf(p);
    c=dew(c,p,vec2(-.35,.287),.277);
    c=dew(c,p,vec2(.31,-.18),.148);
    c=dew(c,p,vec2(.62,.23),.078);
    c=dew(c,p,vec2(-.75,.16),.076);
    c=dew(c,p,vec2(.033,.35),.047);
    c=dew(c,p,vec2(.127,-.315),.036);
    c=dew(c,p,vec2(-.52,-.33),.052);
    c=dew(c,p,vec2(.46,.24),.02);
    c=dew(c,p,vec2(.5,.18),.032);
    // Small beads collect in irregular patches of wax away from the main drops.
    vec2 id=floor(p*12.);
    vec2 h=hash22(id);
    vec2 seed=(id+.21+.58*h)/12.;
    if(h.x<.32 && margin(seed)>.034 &&
       length(seed-vec2(-.35,.287))>.326 && length(seed-vec2(.31,-.18))>.192 &&
       length(seed-vec2(.62,.23))>.113 && length(seed-vec2(-.75,.16))>.113 &&
       length(seed-vec2(.033,.35))>.073 && length(seed-vec2(.127,-.315))>.068 &&
       length(seed-vec2(-.52,-.33))>.089 && length(seed-vec2(.48,.2))>.091){
        c=dew(c,p,seed,.005+.012*h.y*h.y);
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    opening=.02+.46*sin(phase);
    lightE=vec2(.23+.21*sin(phase),.606+.051*cos(phase));
    vec3 total=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 j=vec2(i%2,i/2)*.5-.25;
        vec2 uv=(2.*(fragCoord+j)-iResolution.xy)/iResolution.y;
        vec3 hdr=sceneE(uv)*EXPOSURE/(1.+.095*dot(uv,uv));
        total+=tonemapReinhard(hdr, WHITE);
    }
    fragColor=vec4(linearToSrgb(total*.25)+ditherTPDF(fragCoord,0),1.);
}
