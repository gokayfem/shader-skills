// Afterlight • resolved stellar eclipse
const float OBSERVER = 15.0;
const float SCALE = 10.6; // half height of image plane in Schwarzschild radii
const float RADIUS = .155; // sine of angular radius on source sky

// Angle from local inward radial direction to asymptotic source (minus pi).
float deflect(float b){
    float u=1.0/OBSERVER;
    vec2 s=vec2(u,sqrt(max(0.0,1.0/(b*b)-u*u*(1.0-u))));
    const float h=.12;
    for(int i=0;i<108;i++){
        vec2 a=nullOrbitRate(s);
        vec2 k=nullOrbitRate(s+.5*h*a);
        vec2 l=nullOrbitRate(s+.5*h*k);
        vec2 z=s+h*(a+2.0*(k+l)+nullOrbitRate(s+h*l))/6.0;
        if(z.x<=0.0) return h*(float(i)+s.x/(s.x-z.x))-3.14159265;
        if(z.x>=1.0) break;
        s=z;
    }
    return 20.0;
}

// Background stars and the absorbing spine of a molecular cloud
vec3 cloud(vec3 ray,float b){
    // Stereographic chart keeps point sources round before deflection.
    vec2 p=mat2(.86,.51,-.51,.86)*ray.xy*2.0/max(.25,1.0+ray.z);
    float w=fbm(p*3.1+3.7,5);
    float lane=p.y-.27+.18*w;
    float dust=fbm(p*9.0+w*.46,7,2.13,.62);
    float veil=exp(-6.0*abs(lane))*exp(3.1*dust+1.8*w);
    vec3 nebula=vec3(.002,.006,.014)+vec3(.016,.055,.081)*veil;
    nebula*=.052+.948*smoothstep(.0,.17,abs(lane+.063+dust*.07));
    for(int i=0;i<3;i++){
        vec2 x=p*(36.0+float(i)*67.0);
        vec3 id=hash32(floor(x));
        float d=dot2(fract(x)-.18-.64*id.xy);
        float power=pow(id.z,14.0);
        nebula+=mix(vec3(.38,.66,1),vec3(1,.69,.36),id.y)
           *power*(.46+veil)*(.82*exp(-d*260.0)+.035*exp(-d*32.0));
    }
    // A handful of brighter blue-white giants with a scattering halo
    vec2 grid=p*14.0;
    vec3 seed=hash32(floor(grid));
    float dist=dot2(fract(grid)-.21-.58*seed.xy);
    nebula+=vec3(.65,.85,1)*pow(seed.z,9.0)
        *(9.0*exp(-3200.0*dist)+.32*exp(-283.0*dist)+.04*exp(-36.0*dist));
    return mix(vec3(.008,.015,.024),nebula,smoothstep(2.61,3.38,b)*smoothstep(-.73,-.35,ray.z));
}

// Projected nested magnetic arches in the local tangent frame of the limb
float eruption(vec2 q,vec2 pole,float size,float t){
    vec2 p=vec2(dot(q,vec2(pole.y,-pole.x)),dot(q,pole)-1.0)/size;
    p.x+=.37*p.y;
    p.y*=.81+.12*sin(t);
    float r=length(p);
    float f=fbm(p*4.0+.14*vec2(sin(t),cos(t)),4);
    float shell=r+.14*f;
    float stria=fbm(vec2(shell*21.0,p.x*2.0+sin(t)),4);
    return smoothstep(-.14,.06,p.y)*exp(-10.0*abs(shell-.78))*exp(3.1*stria);
}

vec3 furnace(vec2 q,float t,vec3 sky){
    float r=length(q);
    vec2 axis=q/max(r,.0001);
    float h=r-1.0;
    vec2 spin=vec2(cos(t),sin(t));
    float field=fbm(axis*6.0+.22*spin,5);
    float jets=fbm(axis*41.0+field*1.7-axis*h*4.0+.15*spin,4);
    float mist=exp(-abs(h)*6.3+field*2.65+jets*.72);
    float loop=eruption(q,vec2(-.6,.8),.39,t)+eruption(q,vec2(.8,-.6),.24,t+3.0);
    vec3 corona=vec3(1,.104,.009)*(.21*mist+3.4*loop+.55*exp(-47.0*abs(h)+jets*3.2));
    float mu=sqrt(max(0.0,1.0-r*r));
    vec3 n=vec3(q,mu);
    vec2 warp=vec2(fbm(n*4.0,4,2.0,.52),fbm(n*4.0+7.0,4,2.0,.52));
    vec2 x=q+.112*warp+.014*spin;
    float flux=fbm(x*5.0,4);
    float cells=fbm(x*16.0+flux*.55,3,2.05,.56);
    float light=(.14+1.05*mu)*exp(1.72*flux+1.39*cells);
    float spot=length(x-vec2(.37,.14))+.046*cells;
    light*=.035+.965*smoothstep(.067,.166,spot);
    vec3 surface=vec3(1,.135,.008)*light+vec3(.63,.39,.106)*light*light;
    return mix(surface,sky,smoothstep(-.008,.008,h))+corona;
}

vec3 eclipse(vec2 p,float t){
    float b=length(p)/sqrt(1.0-1.0/OBSERVER+dot(p,p)/(OBSERVER*OBSERVER));
    if(b<2.59) return vec3(0);
    float a=deflect(b);
    if(a>15.0) return vec3(0);
    vec3 ray=vec3(-normalize(p)*sin(a),cos(a));
    vec3 center=normalize(vec3(.218+.029*cos(t),.086+.065*sin(t),1));
    vec3 right=normalize(vec3(1,0,-center.x/center.z));
    vec2 q=vec2(dot(ray,right),dot(ray,cross(center,right)))/RADIUS;
    vec3 sky=cloud(ray,b);
    if(dot(ray,center)<.85) return sky;
    return mix(sky,furnace(q,t,sky),smoothstep(.85,.93,dot(ray,center))*smoothstep(2.61,2.69,b));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 col=vec3(0);
    for(int i=0;i<4;i++){
        vec2 offset=vec2(float(i%2),float(i/2))*.5-.25;
        vec2 uv=(2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        vec3 light=eclipse((uv+vec2(.19,.098))*SCALE,6.2831853*fract(iTime/3.0));
        col+=.25*tonemapAgX(light*1.5/(1.0+.27*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1);
}
