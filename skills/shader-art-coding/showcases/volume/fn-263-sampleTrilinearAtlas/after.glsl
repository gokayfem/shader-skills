// Virtual 64x64 R8 atlas, 4x4 tiles of 16x16 nodes. No texture binding needed.
#define MIXKEY(P) (uint((P).x)*1597334677u ^ uint((P).y)*3812015801u)
#define BYTEAT(P) (((MIXKEY(P) ^ (MIXKEY(P)>>16u))*2246822519u)>>24u)
// Repeat the low face at node 13 inside each tile. Define the read before bundling.
// Remove the texelFetch define to use an equivalent baked iChannel0.
#define ADDRESS(P) ivec2((P).x,(P).y-(((P).y%16==13)?12:0))
#define texelFetch(A,P,L) vec4(float(BYTEAT(ADDRESS(P)))/255.0)
// @render time=0.75
// Cinderfall | telephoto across the caldera
const vec2 VENT=vec2(-.21,-.196);
const int STEPS=106;
const vec3 SUN=vec3(-.84,.25,-.48);
float phase, clockAngle, blast;

// Clamp wind-displaced x/z samples to this brick. Its last valid node is (13,13,13).
float lattice(vec3 q){
    q.y=1.0+mod(q.y,12.0);
    return sampleTrilinearAtlas(iChannel0,q,vec3(0),vec3(15),ivec3(15),4,
                                ivec3(2,1,2),ivec3(12))-.5;
}
float lobe(vec3 p, vec3 center,float size){return size-length(p-center);}
float smoke(vec3 p,bool detail){
    float y=p.y;
    p.x-=.32*smoothstep(.08,.83,y);
    p.x+=.023*sin(6.0*y-clockAngle);
    p.y-=.015*sin(8.0*y-clockAngle+.5);
    float shape=max(lobe(p,vec3(.0,.72,.0),.336),
                    lobe(p,vec3(.152,.9,-.04),.235));
    shape=max(shape,lobe(p,vec3(-.225,.85,.04),.198));
    shape=max(shape,lobe(p,vec3(.373,.77,.08),.181));
    shape=max(shape,lobe(p,vec3(-.155,.58,.14),.17));
    shape=max(shape,lobe(p,vec3(.115,.48,.045),.211));
    shape=max(shape,lobe(p,vec3(.025,.255,.0),.165));
    shape=max(shape,.11-length(vec2(length(p.xz),max(0.,abs(p.y-.09)-.08))));
    shape=max(shape,lobe(p,vec3(.086,.86,.22),.169));
    shape=max(shape,lobe(p,vec3(-.181,.691,.205),.147));
    shape=max(shape,lobe(p,vec3(.294,.642,.172),.138));
    if(shape<-.32)return 0.;
    vec3 q=vec3(p.x*.84+.22*y,p.y,p.z)*9.6+vec3(7.,1.,7.);
    q.x+=.48*sin(q.y*.75-clockAngle+q.z*.4);
    q.y-=.45*sin(q.x+clockAngle);
    float scale=.52+.48*smoothstep(.0,.63,y);
    float n=.245*lattice(q);
    q=q*2.0-vec3(7.,12.*phase,7.);
    q.xz=7.+.78*(q.xz-7.);
    n+=.149*lattice(q);
    if(detail){
        // Fine eddies follow periodic displacement, independent of the wrapped row index.
        q.y+=12.*phase-.84*sin(8.*y-clockAngle+q.x*.25);
        q.yz=mat2(.6,.8,-.8,.6)*q.yz;
        q.xz=mat2(.8,.6,-.6,.8)*q.xz;
        n+=.086*(valueNoise(q*1.97)-.5)+.047*(valueNoise(q*4.12)-.5)
          +.023*(valueNoise(q*8.3)-.5);
    }
    return smoothstep(-.028,.067,shape+scale*n);
}
vec3 plume(vec2 u,vec3 bg,float seed){
    if(u.y<-.1||abs(u.x-.39*u.y)>.83)return bg;
    // Front-to-back extinction and four progressively wider light-path intervals.
    float tr=1.;
    vec3 c=vec3(0);
    float ds=1.15/float(STEPS);
    for(int i=0;i<STEPS;i++){
        vec3 p=vec3(u,.59-(float(i)+seed)*ds);
        float den=smoke(p,true);
        if(den<.001)continue;
        float shade=.04*smoke(p+.035*SUN,true)+.08*smoke(p+.093*SUN,true)
                   +.14*smoke(p+.196*SUN,false)+.21*smoke(p+.365*SUN,false);
        float sky=exp(-3.7*max(0.,.97-p.y)-den);
        vec3 light=vec3(.029,.048,.079)*(.24+sky)
                  +vec3(.56,.298,.162)*exp(-29.*shade-1.4*den);
        float d=length(p*vec3(1.35,1.,1.3)-vec3(.0,.13,0.));
        light+=vec3(24.,2.07,.065)*blast*exp(-6.6*d-1.85*den);
        float alpha=1.-exp(-ds*35.*den);
        c+=alpha*tr*light;
        tr*=1.-alpha;
        if(tr<.003)break;
    }
    return c+tr*bg;
}
vec3 skyPlate(vec2 uv){
    vec2 v=uv-vec2(-1.62,-.035);
    float dist=length(v);
    float haze=exp(-2.15*max(0.,uv.y+.23));
    vec3 sky=mix(vec3(.002,.009,.029),vec3(.19,.12,.13),haze);
    sky+=vec3(.96,.28,.092)*exp(-1.86*dist);
    vec2 s=uv*vec2(2.1,9.)+vec2(.035*sin(clockAngle),0.);
    float clouds=fbm(s+fbm(s*.5,4),7);
    sky=mix(sky,vec3(.006,.014,.032)+sky*.29,smoothstep(-.13,.45,clouds)*.92);
    sky+=vec3(1.1,.38,.11)*exp(-5.*dist);
    for(int i=0;i<5;i++){
        float k=float(i);
        float h=-.075-.104*k+.29*fbm(vec2(1.7*uv.x,k+2.),8);
        vec3 layer=vec3(.035,.049,.083)*exp(-.46*k)+sky*.33*exp(-.65*k-5.*max(0.,h-uv.y));
        layer+=vec3(.035,.034,.044)*exp(-6.*abs(uv.y+.33+.06*k));
        float ridge=abs(fbm(vec2(uv.x*16.+uv.y*5.+fbm(uv*8.,4),uv.y*7.+k*11.),6));
        layer*=1.+(ridge-.2)*.56*smoothstep(0.,.14,h-uv.y);
        sky=mix(sky,layer,smoothstep(-.004,.004,h-uv.y));
    }
    return sky;
}
// Rise and fall under constant acceleration. Integrate a short shutter along velocity.
vec3 rain(vec2 u){
    vec3 c=vec3(0);
    if(abs(u.x)>1.15||u.y<-.56||u.y>.94)return c;
    for(int i=0;i<865;i++){
        vec3 h=hash33(vec3(i,17,3));
        float t=fract(phase+h.x);
        float vel=1.15+3.3*pow(h.y,3.);
        float vx=2.9*(h.z-.5)*(1.3-.55*h.y);
        vec2 pos=vec2(vx,vel-5.65*t)*t;
        vec2 d=u-pos;
        if(abs(d.x)>.065||abs(d.y)>.12)continue;
        vec2 trail=.009*vec2(vx,vel-11.3*t);
        float f=clamp(dot(d,trail)/max(.000001,dot(trail,trail)),-1.,0.);
        float r=length(d-trail*f);
        float size=.00175+.0024*pow(hash12(vec2(i,3)),5.);
        float footprint=1.16/iResolution.y;
        float filtered=sqrt(size*size+footprint*footprint);
        float heat=smoothstep(0.,.012,t)*exp(-3.1*t)*(1.-smoothstep(.84,.98,t));
        c+=vec3(10.,.48+1.84*heat,.035)*heat*
           ((size/filtered)*exp(-r*r/(filtered*filtered))+.16*exp(-r*96.));
    }
    return c;
}
// Three diverging channels cut into the talus.
float channel(vec2 p){
    float z=p.y;
    float a=p.x+.59*z+.066*sin(z*7.)+.035;
    float b=p.x-.85*z-.049*sin(z*14.)-.037;
    float d=p.x-.04*z+.105*sin(z*5.)+.07;
    return min(abs(a),min(abs(b)*1.6,abs(d)*2.4+.014));
}
float cone(vec2 p){
    float r=length(p);
    vec2 a=p/(.12+r);
    float folds=fbm(a*10.+p*1.7,5);
    return -.021*exp(-45.*channel(p))-.392*max(0.,r-.105)+.125*folds*smoothstep(0.,.55,r)+
            .068*fbm(p*8.,6)-.068*(1.-smoothstep(.05,.136,r));
}
vec3 ground(vec2 u,vec3 bg){
    if(u.y>.11)return bg;
    float z=max(.36,-u.y*3.85+.42);
    float b=z;
    vec2 p=vec2(u.x,z);
    bool hit=false;
    for(int i=0;i<155;i++){
        p.y=z;
        float gap=u.y+.062*z-cone(p);
        if(gap<0.){hit=true;break;}
        b=z;
        z-=max(.005,gap*.42);
        if(z<-.32)break;
    }
    if(!hit)return bg;

    for(int j=0;j<5;j++){
        float m=.5*(z+b);
        if(cone(vec2(u.x,m))>u.y+.062*m)z=m;else b=m;
    }
    p.y=z;
    vec2 e=vec2(.003,0);
    vec3 n=normalize(vec3(cone(p-e)-cone(p+e),.006,cone(p-e.yx)-cone(p+e.yx)));
    float r=length(p);
    float grain=fbm(p*84.,4);
    // Horizon toward the setting sun, with a finite penumbra.
    float visibility=1.;
    for(int j=1;j<=9;j++){
        float t=.007*float(j*j);
        float clearance=u.y+.062*z+SUN.y*t-cone(p+t*SUN.xz);
        visibility=min(visibility,smoothstep(-.016,.16,clearance/t));
    }
    float sun=visibility*max(0.,dot(n,SUN))*smoothstep(-.05,.42,-p.x);
    vec3 rock=(vec3(.012,.019,.034)*(.45+n.y)+vec3(.14,.072,.041)*sun)*(.44+grain*.55);
    float heat=exp(-5.*max(0.,r-.13))*max(.08,dot(n,normalize(vec3(-p.x,.28+r*.37,-p.y))));
    rock+=vec3(1.3,.103,.013)*heat*blast*(.6+grain);
    float meander=fbm(p*vec2(9.,13.),5);
    float flow=channel(p+vec2(.076*meander+.009*grain,0.));
    float width=.038+.013*sin(z*17.+1.3)-.022*r;
    float hot=width-flow+.016*grain;
    float route=smoothstep(.045,.145,z)*(1.-smoothstep(.66,1.64,r));
    float crust=fbm(vec2(p.x*36.,z*40.-phase*4.),4);
    float crust2=fbm(vec2(p.x*36.,z*40.-(phase-1.)*4.),4);
    crust=mix(crust,crust2,smoothstep(.0,1.,phase));
    float melt=smoothstep(-.005,.005,hot)*smoothstep(-.23,.17,crust+grain*.48);
    rock+=route*vec3(1.,.092,.008)*(exp(-32.*flow)*.65+12.*melt);
    rock+=route*vec3(3.,.84,.034)*melt*smoothstep(.0,.28,crust);
    return max(rock,vec3(0));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    phase=fract(iTime/3.);
    clockAngle=phase*6.2831853;
    blast=1.+.29*sin(clockAngle)+.12*sin(3.*clockAngle+.7);
    vec2 u=(uv-VENT)*1.16;
    vec3 c=plume(u,skyPlate(uv),hash12(fragCoord));
    c+=vec3(2.05,.134,.01)*blast*exp(-6.*length(u*vec2(1.,.82)));
    c+=rain(u);
    c=ground(u,c);
    c+=vec3(1.95,.136,.009)*blast*exp(-11.*length(u));
    c*=1.-.105*dot(uv,uv);
    fragColor=vec4(linearToSrgb(tonemapAgX(max(vec3(0),c)))+ditherTPDF(fragCoord,0),1);
}
