// The Blue Pocket | a polished agate under a travelling inspection lamp
// @render time=1.2
const float TURN=6.2831853;
const float LAMP_TRAVEL=.86;
const float POCKET_SIZE=.73;
const int AA=3;

float rock(vec3 p){
    float n=0.0, w=1.0;
    for(int i=0;i<6;i++){
        n+=w*gradientNoise(p);
        p=p.yzx*2.09+3.61;
        w*=.48;
    }
    return n;
}
float growth(vec2 p){
    vec2 q=mat2(.94,-.34,.34,.94)*p;
    return length(q*vec2(.74,1.39))+.34*rock(vec3(q*1.5,4.3))-POCKET_SIZE;
}
float sqrG(float x){return exp(-x*x);}
vec3 chalcedony(float d,float dust,float beam,float through){
    // The deposition rate changes over time. Suspend thin silica
    // laminae in broader, semi-transparent washes of iron oxide.
    float u=d+.039*sin(d*13.0)+.013*sin(d*29.0+1.7);
    float v=gradientNoise(vec3(u*10.0,5.3,.7));
    float f=u*108.0+1.25*sin(51.0*u)+v*2.0;
    float pale=smoothstep(-.16,.29,v+.14*dust);
    float line=pow(.5+.5*sin(f),9.0);
    float lace=pow(.5+.5*cos(f*2.23),5.0);
    float oxide=smoothstep(.33,.87,sin(d*11.0+.3)+.32*dust);
    vec3 body=mix(vec3(.003,.013,.025),vec3(.036,.225,.27),pale);
    body=mix(body,vec3(.33,.096,.027),oxide);
    body*=exp(1.7*dust+.42*sin(f));
    body+=vec3(.65,.82,.83)*(.12+.88*pale)*(line*.6+.16*lace);
    body+=vec3(1,.59,.21)*(.28+oxide)*sqrG((v-.14)*23.0);
    body=mix(body,vec3(.83,.66,.47)*exp(dust*2.0),.89*sqrG((d-.05)*16.0));
    return body*(.36+1.9*through+.38*beam);
}

struct Tip {float z; float width; vec3 n; float edge; float seed; vec2 uv;};
// Sheared hexagonal columns, each capped by six inclined planes.
// The front hit is the lowest upper bound on z. Keep the next plane
// for a narrow rounded arris, and the rear bound for optical thickness.
void cluster(inout Tip hit, vec2 p,float scale,float layer){
    vec2 q=p*scale;
    for(int i=-2;i<=2;i++)for(int j=-2;j<=2;j++){
        vec2 id=floor(q)+vec2(i,j);
        vec3 h=hash33(vec3(id,layer));
        vec2 base=(id+.12+.76*h.xy)/scale;
        vec2 v=(p-base)*scale;
        if(dot(v,v)>3.0)continue;
        vec3 b=hash33(vec3(id,layer+1.0));
        vec2 tilt=(b.xy-.5)*1.1-.49*base;
        tilt*=.70/max(.70,length(tilt));
        float radius=.24+.41*h.z;
        float rise=.62+1.0*b.z;
        float t=h.x*TURN;
        vec2 axis=vec2(cos(t),sin(t));
        float front=8.0, second=9.0, back=-1.25;
        vec3 face=vec3(0), other=vec3(0);
        for(int k=0;k<6;k++){
            float s=dot(axis,tilt);
            float c=dot(axis,v);
            // side and termination constraints
            for(int m=0;m<2;m++){
                float slope=(m==0?0.0:1.14)-s;
                float limit=(m==0?radius:rise)-c;
                float z=limit/(abs(slope)<.00001?(slope<0.0?-.00001:.00001):slope);
                if(slope<0.0)back=max(back,z);
                else if(z<second){
                    vec3 n=vec3(axis,slope);
                    if(z<front){
                        second=front; other=face;
                        front=z; face=n;
                    }else{ second=z; other=n; }
                }
            }
            axis=mat2(.5,.8660254,-.8660254,.5)*axis;
        }
        float z=front/scale+(layer==2.0?-.066:0.0);
        if(front>back && z>hit.z){
            float edge=1.0-smoothstep(.0,.036,(second-front)*other.z);
            hit=Tip(z,(front-back)/scale,normalize(mix(face,other,.48*edge)),
                    edge,h.z,v-front*tilt);
        }
    }
}
vec3 quartz(vec2 p,float d,float dust,vec3 lamp,float beam,float through){
    Tip hit=Tip(-.16,.2,vec3(0,0,1),0.0,.5,vec2(0));
    cluster(hit,p,22.0,2.0);
    cluster(hit,p,8.6,6.0);
    vec3 n=hit.n;
    float z=hit.z;
    vec3 r=reflect(vec3(0,0,-1),n);
    float high=smoothstep(-.04,.15,z);
    float wall=smoothstep(-.44,.105,d+z*.36+.08*dust);
    // Probe the same envelope towards the softbox.
    Tip occ=Tip(-.16,.2,vec3(0,0,1),0.0,.5,vec2(0));
    cluster(occ,p+lamp.xy*.075,8.6,6.0);
    float vis=smoothstep(-.036,.036,z+.075*lamp.z-occ.z);
    float lip=smoothstep(-.025,.12,-d+.042-.055*lamp.y);
    float shadow=(.21+.79*smoothstep(-.054,.11,z+.035*dust))*(.44+.56*vis)*(.31+.69*lip);
    vec3 inside=vec3(p,z)-refract(vec3(0,0,1),-n,.65)*hit.width*.35;
    float inclusion=rock(inside*24.0);
    float split=sqrG(28.0*(inclusion+.24));
    float veil=gradientNoise(inside*vec3(35.0,22.0,98.0));
    float rutile=sqrG(27.0*(dot(hit.uv,vec2(.48,1.0))+.19*veil-.1));
    float fleck=gradientNoise(inside*163.0);
    float shine=max(0.0,dot(n,lamp));
    vec3 pigment=mix(vec3(.027,.004,.063),vec3(.29,.11,.54),hit.seed);
    pigment=mix(pigment,vec3(.4,.44,.54),wall*wall*wall);
    vec3 color=pigment*(.22+1.7*shine*shine*vis+.84*through)*exp(inclusion*1.42+.55*dust);
    color+=vec3(.33,.28,.49)*(split*.62+.4)*max(.0,.3+fleck)*through;
    color+=vec3(1,.76,.58)*(.26*rutile+.092*split)*(.12+through)*high;
    color*=shadow*(.38+.62*wall);
    // Alternating fluid-rich and clear zones behind the termination.
    float zone=hit.width*133.0+3.0*veil;
    color*=.94+.14*sin(zone)+.24*pow(.5+.5*cos(2.1*zone),6.0);
    float fres=.043+.957*pow(max(0.0,1.0-n.z),5.0);
    float spec=pow(max(.0,dot(r,lamp)),46.0);
    // Cool fill reflected off the opposite wall of the light tent.
    float fill=sqrG((r.x-.61)*13.0)*smoothstep(.06,.64,-r.y);
    color+=vec3(.61,.82,1.0)*fill*shadow*fres*13.0;
    float strip=sqrG((r.x+.53)*8.0)*smoothstep(-.3,.84,r.y);
    color+=shadow*fres*(vec3(.5,.73,1.0)*strip*7.0+vec3(1.0,.87,.65)*spec*183.0*(.29+beam)*vis);
    color+=shadow*vec3(.42,.56,1.0)*.39*sqrG((r.y+.42)*12.0)*smoothstep(-.8,.34,r.x);
    color+=vec3(1,.84,.72)*hit.edge*(.004+beam*pow(shine,12.0)*.33)*high*shadow;
    return color;
}
vec3 study(vec2 p,float a){
    p=p*.93+vec2(.046,-.015);
    float d=growth(p);
    float dust=rock(vec3(p*9.0,1.7))+.43*rock(vec3(p*65.0,9.0));
    float x=LAMP_TRAVEL*cos(a);
    vec3 lamp=normalize(vec3(x-p.x,.74+.27*sin(a)-p.y,.71));
    float beam=sqrG((p.x-.45*p.y-x)*1.65);
    float through=sqrG((p.x-.45*p.y-x+.23)*1.84)*exp(.74*gradientNoise(vec3(p*4.0,2.0+sin(a))));
    vec3 c=chalcedony(d,dust,beam,through);
    if(d+.044*dust<.058){
        vec3 gem=quartz(p,d,dust,lamp,beam,through);
        c=mix(gem,c,smoothstep(-.024,.058,d+.044*dust));
    }
    // A broad reflection rides across the polished cut.
    float cut=smoothstep(-.008,.085,d+.038*dust);
    float pits=gradientNoise(vec3(p*182.0,7.4));
    float polish=p.x+.45*p.y-1.37*x-.91+.021*dust+.003*pits;
    float window=sqrG(polish*3.4)*smoothstep(-.43,.63,p.y+.21*p.x);
    float track=gradientNoise(vec3(4.0*p.x,241.0*(p.y-.32*p.x),1.6));
    c+=cut*vec3(.56,.78,.93)*(.018+.36*window)*(.86+.24*pits+.47*track);
    return c*1.58*exp(-.48*dot(p,p));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float a=TURN*fract(iTime/3.0);
    vec3 c=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 px=fragCoord+(vec2(i,j)+.5)/float(AA)-.5;
        c+=tonemapAgX(study((2.0*px-iResolution.xy)/iResolution.y,a));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1.0);
}
