// Last light | soap film in a hand-bent copper loop
// @render time=1.2
#define DEBUG_MODE 0 // 1 thickness | 2 curl
const vec2 AXES = vec2(1.29,.725);
const float WIRE = .038;
const float FLOW = .085;
const float TAU_W = 6.283185307;

float gaussW(float x){return exp(-x*x);}
float spot(vec2 v){return exp(-dot(v,v));}

// Defocused light through leaves, raking in from the upper left.
vec3 garden(vec2 p){
    float light=spot((p+vec2(1.28,-.74))*vec2(1.1,1.4));
    float leaves=.55+.24*simplexNoiseD(p*1.4).x+.18*simplexNoiseD(p*3.7).x;
    vec3 c=vec3(.0015,.004,.006)+vec3(.029,.097,.124)*leaves*
            (light+spot((p-vec2(1.3,.4))*1.6)+.35);
    for(int i=0;i<44;i++){
        vec2 h=hash22(vec2(float(i),4.4));
        vec2 v=p-(h-.5)*vec2(4.,2.4);
        float r=.04+.16*hash12(h*64.);
        float d=length(v)/r;
        c+=mix(vec3(.09,.36,.52),vec3(1.,.54,.16),h.x)*
           (.013+1.6*light)*pow(h.y,5.)*(1.-smoothstep(.77,1.13,d))*(.65+.35*d);
    }
    return c;
}

// Inverse stream tracing. A rotated analytic gradient is tangent
// to every level line of the field and has zero divergence.
vec2 currents(vec2 p,float t){
    vec2 q=p;
    for(int i=0;i<12;i++){
        float s=float(i)/12.;
        vec2 x=q*1.24+vec2(.16*cos(t-s),.106*sin(t+s));
        vec3 a=simplexNoiseD(x);
        vec3 b=simplexNoiseD(2.7*x+vec2(.3*sin(t),1.3));
        vec2 v=a.zy+.23*b.zy;
        q+=FLOW/12.*vec2(v.x,-v.y);
    }
    return q;
}
vec2 roll(vec2 v,float a,float radius){
    return rot2(a*exp(-dot(v,v)/(radius*radius)))*v;
}
vec3 membrane(vec2 p,vec2 u,float gap,float t,vec3 bg){
    vec2 q=currents(p,t);
    vec2 a=vec2(-.43,.19+.045*sin(t));
    vec2 b=vec2(.48,-.14+.04*cos(t));
    q=a+roll(q-a,5.8+1.1*cos(t),.31);
    q=b+roll(q-b,-6.8+sin(t),.24);
    float grain=simplexNoiseD(q*3.8).x;
    // Stretched drainage striae in the same advected coordinates.
    float striae=simplexNoiseD(vec2(q.x*7.,q.y*37.+grain)).x;
    float height=q.y+.009*striae+.083*grain+.018*simplexNoiseD(q*11.).x;
    float nm=max(18.,414.-555.*height+70.*sin(q.x*3.));
    float border=exp(-max(gap,0.)*56.);
    nm+=310.*border;
    // Double optical path in a water sheet, one reflection changes sign.
    vec3 phase=16.35*nm/vec3(612.,543.,451.);
    vec3 fringe=.5-.5*cos(phase)*exp(-vec3(.00175,.00137,.00087)*phase*phase);
    vec3 rgb=max(vec3(0.),1.32*fringe-.32*dot(fringe,vec3(.29,.57,.14)));
    vec3 warp=simplexNoiseD(1.5*p+vec2(.11*cos(t),.09*sin(t)));
    vec2 ray=u*(.86+.09*cos(t))+.011*warp.yz;
    float window=ray.x-.39*ray.y+.29*ray.y*ray.y;
    float key=.036+1.12*gaussW((window+.38)*2.4)+.59*gaussW((window-.77)*4.);
    // Sky interrupted by the dark outline of a distant canopy.
    float skyline=ray.y+.4+.26*ray.x+.097*simplexNoiseD(ray*4.).x+.028*simplexNoiseD(ray*16.).x;
    key*=.19+.81*smoothstep(-.16,.12,skyline);
    key+=.86*gaussW((ray.y-.31+.22*ray.x)*9.)*smoothstep(.42,.75,ray.x);
    key+=3.*gaussW((window+.76)*28.)+.7*gaussW((window+.69)*45.);
    vec3 col=bg*.51+key*rgb*vec3(.94,1.08,1.22);
    col*=1.-.74*border;
    col+=vec3(.62,.84,1.)*(.1+1.7*max(0.,-u.y))*gaussW((gap-.011)*390.);
#if DEBUG_MODE == 1
    col=vec3(nm/900.);
#elif DEBUG_MODE == 2
    col=vec3(.5+2.*(currents(p,t)-p),.25);
#endif
    return col;
}

// A cylindrical section lit by two long sources and a warm horizon.
vec3 metal(float s,vec2 radial,vec2 uv,float wear){
    vec3 pit=simplexNoiseD(uv*vec2(52.,68.));
    vec3 score=simplexNoiseD(uv*vec2(9.,270.));
    float stain=simplexNoiseD(uv*12.).x;
    vec2 tangent=vec2(-radial.y,radial.x);
    float z=sqrt(max(0.,1.-s*s));
    vec3 N=normalize(vec3(radial*s,z)+wear*(.015*pit.y*vec3(tangent,0.)+
             (.013*pit.z+.024*score.z)*vec3(radial*z,-s)));
    vec3 R=reflect(vec3(0,0,-1),N);
    float h=dot(R,normalize(vec3(-.49,.85,.22)));
    vec3 bronze=mix(vec3(.76,.29,.094),vec3(.09,.067,.043),smoothstep(.35,.94,stain+pit.x*.32));
    vec3 f=mix(bronze,vec3(1.),pow(1.-max(N.z,0.),5.));
    vec3 env=vec3(.045,.034,.032)+vec3(.64,.8,1.)*(.37*smoothstep(.03,.86,h)
       +5.*gaussW((h-.69)*8.)+11.*gaussW((h-.87)*26.));
    env+=vec3(1.,.62,.26)*(.4+2.*max(0.,R.x))*gaussW((h+.68)*9.);
    env+=vec3(.35,.71,1.)*2.*gaussW((R.z+.82)*8.);
    return f*env*(.8+.22*score.x+.21*pit.x);
}

// Entrained bubbles cling to the inside of the wet edge.
vec3 froth(vec3 c,float angle,float gap,float t,float count,float scale,float offset){
    float k=angle*count/TAU_W+offset;
    vec2 seed=hash22(vec2(mod(floor(k),count),scale*60.));
    float r=scale*(.24+.76*seed.x*seed.x);
    float arc=(fract(k)-.5)*TAU_W/count*mix(.69,1.24,abs(sin(angle)));
    vec2 v=vec2(arc,gap-r*(.87+.09*sin(t+seed.y*6.))-offset*.006)/r;
    float l=length(v);
    if(l<1. && seed.y<.52-.46*sin(angle)){
        vec3 glass=c*(.46+.56*gaussW(l*2.));
        glass+=vec3(.53,.81,1.)*(.64*gaussW((l-.85)*16.)+5.*spot((v+vec2(.31,.48))*6.));
        glass+=vec3(1.,.59,.23)*spot((v-vec2(.26,.67))*vec2(3.,11.));
        c=glass;
    }
    return c;
}
// Pin the neck to the wire while the pendant mass sways below it.
vec3 bead(vec3 c,vec2 q,float d,float angle,float r,float t){
    vec2 axis=vec2(cos(angle),sin(angle));
    vec2 foot=AXES*axis+normalize(axis/AXES)*(WIRE-.006*sin(5.*angle)-.003*cos(9.*angle));
    vec2 v=rot2(-.325)*(q-foot)/r;
    if(abs(v.x)>1.8 || v.y>0.6 || v.y< -2.6 || d<WIRE*.76) return c;
    float neck=exp(-max(0.,-v.y)*4.);
    v.x+=.082*sin(t)*v.y;
    v.y/=1.15+.047*cos(t*2.);
    v.y+=.84;
    v.x/=1.+.64*neck;
    float l=length(v);
    if(l>1.)return c;
    float z=sqrt(max(0.,1.-l*l));
    vec3 R=reflect(vec3(0,0,-1),vec3(v,z));
    vec3 drop=vec3(.009,.023,.028)+vec3(.074,.21,.32)*smoothstep(.07,.78,-v.y);
    float band=v.y-.27-.28*v.x*v.x+.066*v.x;
    drop+=vec3(.98,.48,.12)*(.45*gaussW(band*6.)+1.8*gaussW((band-.06)*31.));
    drop+=vec3(.62,.91,1.)*spot((v-vec2(.13,-.71))*vec2(4.,13.))*3.;
    drop+=vec3(.1,.25,.28)*smoothstep(.35,.82,v.y);
    drop+=vec3(1.4,2.,2.4)*(gaussW((l-.91)*16.)*max(.0,-v.y)+
         6.*spot((R.xy-vec2(-.59,.54))*vec2(6.,12.))*smoothstep(-.2,.2,R.z));
    drop+=vec3(.57,.83,1.)*gaussW((R.x-.86)*20.)*.47*smoothstep(-.2,.68,R.z);
    drop*=.26+.74*smoothstep(0.,.36,d/r-WIRE*.76/r);
    return mix(drop,c,smoothstep(.966,1.,l));
}
vec3 sceneW(vec2 p,float t){
    vec3 c=garden(p);
    vec2 q=rot2(.325)*(p+vec2(.135,-.015));
    vec2 u=q/AXES;
    float angle=atan(u.y,u.x+1e-7);
    vec2 g=u/AXES;
    vec2 n=g/max(length(g),.00001);
    float d=(length(u)-1.)*max(.725,length(u)/max(length(g),.00001));
    d+=.006*sin(5.*angle)+.003*cos(9.*angle);
    float gap=-d-WIRE;
    if(gap>0.){
        c=membrane(p,u,gap,t,c);
        if(gap<.1){
            c=froth(c,angle,gap,t,62.,.033,0.);
            c=froth(c,angle,gap,t,159.,.012,.66);
        }
    }else if(abs(d)<WIRE){
        c=metal(d/WIRE,rot2(-.325)*n,vec2(angle,d),.39);
        c*=1.-.79*spot((q-vec2(1.314,0.))*vec2(24.,13.));
    }
    // Wire returns behind the rim and is bound with a close-wound sleeve.
    float x=q.x-1.29;
    if(x>0. && abs(q.y)<.11){
        // Test the front depth of each helical strand along the viewing ray.
        float front=-1.;
        float coord=0.;
        vec3 normal=vec3(0.);
        const float pitch=24.;
        const float radiusH=.033;
        for(int i=0;i<2;i++){
            float side=i==0 ? -1. : 1.;
            float h=x;
            for(int j=0;j<7;j++){
                float a=pitch*h;
                float y=side*radiusH*sin(a);
                float z=side*radiusH*cos(a);
                float e=q.y-y;
                float dz=sqrt(max(.000001,radiusH*radiusH-(x-h)*(x-h)-e*e));
                h+=.49*(x-h+pitch*(z*e-y*dz));
            }
            float y=side*radiusH*sin(pitch*h);
            float z=side*radiusH*cos(pitch*h);
            vec2 v=vec2(x-h,q.y-y)/radiusH;
            float dz=sqrt(max(0.,1.-dot(v,v)));
            if(dz>0. && z+radiusH*dz>front){
                front=z+radiusH*dz;
                coord=h;
                normal=vec3(v,dz);
            }
        }
        if(front>-.1 && d>WIRE){
            c=metal(length(normal.xy),rot2(-.325)*normal.xy/max(.0001,length(normal.xy)),
                    vec2(coord,q.y),.39)*smoothstep(-.052,.048,front);
            c*=.34+.66*smoothstep(.186,.235,x);
        }
        float rib=fract((x-.019)/.034)*2.-1.;
        float radius=.068+.009*sqrt(max(0.,1.-rib*rib));
        if(x>.019 && x<.189 && abs(q.y)<radius){
            vec2 radial=normalize(vec2(.64*rib,q.y/radius+.001));
            c=metal(min(.999,length(vec2(.62*rib,q.y/radius))),rot2(-.325)*radial,vec2(q.y,x),.45)
              *(.95-.64*pow(abs(rib),5.));
        }
    }
    if(d>0. && q.y<0.){
        c=bead(c,q,d,-1.23,.061,t);
        c=bead(c,q,d,-1.39,.024,t+.83);
        c=bead(c,q,d,-1.8,.032,t+1.8);
    }
    return c*(1.-.55*smoothstep(1.,2.1,length(p)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=TAU_W*fract(iTime/3.);
    vec3 col=vec3(0.);
    for(int i=0;i<8;i++){
        vec2 jitter=fract(vec2(.0625)+float(i)*vec2(.375,.125))-.5;
        vec2 p=(2.*(fragCoord+jitter)-iResolution.xy)/iResolution.y;
        col+=.125*pow(tonemapAgX(1.28*sceneW(p,t)),vec3(1.19));
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
