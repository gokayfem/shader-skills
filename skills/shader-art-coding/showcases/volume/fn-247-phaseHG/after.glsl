// Cinderfall — backlit ash over the caldera
// @render time=1.2
const float G = .825;
const vec2 VENT = vec2(-.36,-.21);
const vec2 SUN = vec2(.42,.38);
const float FOCUS = 3.5;
const vec3 GOLD = vec3(1.,.43,.14);
const vec3 FIRE = vec3(1.,.084,.003);
float cycle;
float terrain(vec2 p){
    return fbmLod(p,7,.002);
}

// Two overlapping parcels advect along the bent column.
float billow(vec3 p,int bands){
    float n=0., a=.38;
    for(int i=0;i<7;i++){
        if(i>=bands)break;
        n+=a*(valueNoise(p)-.5);
        p=2.06*mat3(0.,.8,.6,-.8,.36,-.48,-.6,-.48,.64)*p+2.;
        a*=.56;
    }
    return n;
}
float ash(vec3 p,int bands){
    p.xy-=VENT;
    float h=p.y;
    float w=.065+.31*h;
    p.x-=.82*h*h;
    float d=w-length(p.xz);
    // Staggered lobes entraining air along either side.
    for(int j=0;j<10;j++){
        float k=float(j);
        float y=.18+k*.115+.026*sin(cycle-k);
        float side=mod(k,2.)*2.-1.;
        vec3 center=vec3(side*(.052+.24*y),y,.19*(hash12(vec2(k,1))-.5));
        float radius=(.092+.19*y)*(.68+.5*hash12(vec2(k,4)));
        d=max(d,radius-length(p-center));
    }
    if(d<-.32 || h<-.06)return 0.;
    float f=cycle/TAU;
    vec3 q=p*5.1+7.;
    q.x+=3.4*h*h;
    float a=billow(q-vec3(1.16*h*f,f,0),bands);
    float b=billow(q-vec3(1.16*h,1,0)*fract(f+.5),bands);
    float erosion=mix(b,a,.5-.5*cos(cycle));
    return smoothstep(-.058,.079,d+erosion*.88+.018)*smoothstep(-.06,.02,h);
}
vec3 sky(vec2 uv,float ph){
    float r=length(uv-SUN);
    float veil=terrain(uv*vec2(1.6,8.)+.3*terrain(uv*3.));
    vec3 c=mix(vec3(.55,.16,.065),vec3(.006,.023,.06),smoothstep(-.6,.53,uv.y+.25*veil));
    c+=GOLD*(.15*ph*(1.+veil)+18.*(1.-smoothstep(.075,.08,r))+.009/(.002+r*r));
    for(int i=0;i<4;i++){
        float k=float(i);
        float y=-.24-.17*k+.34*terrain(vec2(uv.x*1.6,k*8.))+.13*sin(2.*uv.x+k);
        float mist=terrain(uv*vec2(2.,17.)+.3*terrain(uv*7.)+k);
        float fog=1.-exp(-4.*max(.42*y-.58*(.22+.17*k)-uv.y+.12*mist,0.));
        float crag=terrain(uv*vec2(10.,5.)+k+.55*terrain(uv*5.))*.61;
        vec3 haze=vec3(.205,.106,.072)+GOLD*ph*.15;
        vec3 peak=mix(vec3(.136,.071,.053)*(.85+crag),vec3(.003,.006,.014),sqrt(k/3.));
        c=mix(c,mix(peak,haze,.94*fog),smoothstep(-.004,.004,y-uv.y));
    }
    return c;
}
float channel(vec2 q,float r){
    float u=q.x-.21*r-.058*sin(7.*r)-.057*terrain(q*6.)-.028*terrain(q*20.);
    float v=min(abs(u),abs(u+.22*r+.076*sin(10.*r))+.006);
    return v;
}
// Projected height including the downward view angle.
float cone(vec2 p){
    float r=length(p);
    vec2 q=p/(r+.045);
    float rocks=terrain(p*6.+2.);
    float flutes=abs(terrain(q*6.+r*1.6+rocks*.45));
    return .19*p.y-.55*max(r-.105,0.)-.045*(1.-smoothstep(.04,.105,r))
        +(.058+.17*r)*flutes+.084*rocks+.009*terrain(p*26.)-.013*exp(-channel(p,r)*58.);
}
vec3 volcano(vec2 p,vec3 c){
    if(p.y>.15-.34*abs(p.x))return c;
    float z=-2.65, dz=.0;
    for(int i=0;i<145;i++){
        dz=p.y-cone(vec2(p.x,z));
        if(dz<.001 || z>.7)break;
        z+=max(.003,.46*dz);
    }
    if(z>.7 || dz>.003)return c;
    vec2 q=vec2(p.x,z);
    vec2 e=vec2(.004,0);
    vec3 N=normalize(vec3(cone(q-e)-cone(q+e),.008,cone(q-e.yx)-cone(q+e.yx)+.00152));
    vec3 sun=normalize(vec3(SUN-VENT,1.35));
    float shadow=1.;
    float t=.014;
    for(int j=0;j<12;j++){
        shadow=min(shadow,clamp(8.*(p.y+sun.y*t-cone(q+t*sun.xz))/t,0.,1.));
        t*=1.52;
    }
    float light=max(dot(sun,N),0.)*shadow;
    float r=length(q);
    float grit=terrain(q*66.);
    vec3 rock=vec3(.019,.026,.044)*(.3+.7*N.y)+GOLD*.38*light;
    rock*=.84+grit*.8;
    float v=channel(q,r);
    float hot=1.-smoothstep(.003,.017,v+.008*grit);
    vec2 flow=vec2(q.x*68.,r*19.);
    float f=cycle/TAU;
    float crust=mix(terrain(flow-vec2(0,fract(f+.5)*1.5)),terrain(flow-vec2(0,f*1.5)),.5-.5*cos(cycle));
    rock+=FIRE*(.21*exp(-v*41.)+hot*exp(4.*crust)*3.);
    rock+=FIRE*1.6*exp(-17.*r);
    return rock;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    cycle=TAU*fract(iTime/3.);
    vec3 L=normalize(vec3(SUN,FOCUS));
    vec3 ray=vec3(uv/FOCUS,1.);
    // Both directions point away from the camera. Looking into sunlight gives mu = 1.
    float mu=clamp(dot(normalize(ray),L),-1.,1.);
    float ph=phaseHG(mu,G);
    vec3 c=sky(uv,ph);
    vec3 sum=vec3(0);
    float tr=1.;
    for(int i=0;i<96;i++){
        float z=(float(i)+.5)*.01875-.9;
        vec3 p=vec3(uv,0)+z*ray;
        float s=ash(p,7);
        if(s>0.){
            float tau=0.;
            float ds=.034;
            float t=0.;
            for(int j=0;j<6;j++){
                tau+=ds*ash(p+L*(t+.5*ds),4);
                t+=ds;
                ds*=1.65;
            }
            vec3 direct=GOLD*ph*1.45*exp(-21.*tau);
            vec3 bounce=vec3(.018,.021,.034)*(.6+p.y)*(.4+.6*exp(-4.*tau));
            vec3 glow=FIRE*5.*exp(-9.*length(p-vec3(VENT,0)))*(1.+.36*sin(cycle));
            float a=1.-exp(-s*.46);
            sum+=tr*a*(direct+bounce+glow);
            tr*=1.-a;
        }
        if(tr<.00005){tr=0.;break;}
    }
    c=sum+tr*c;
    vec2 p=uv-VENT;
    if(abs(p.x)<.42 && p.y<.43 && p.y>-.1){
        // Incandescent fragments cool along ballistic paths.
        for(int i=0;i<96;i++){
            vec2 seed=hash22(vec2(float(i),13.));
            float age=fract(cycle/TAU*2.+seed.x);
            float speed=.24+.98*pow(seed.y,3.);
            float vx=(hash12(seed*61.)-.5)*.74;
            vec2 pos=vec2(vx*age+.042*(seed.x-.5),age*(speed-1.4*age));
            vec2 delta=p-pos;
            vec2 vel=vec2(vx,speed-2.8*age);
            delta-=vel*clamp(dot(delta,vel)/max(.0001,dot(vel,vel)),-.004,.004);
            float d=length(delta);
            c+=FIRE*smoothstep(0.,.025,age)*smoothstep(-.09,-.01,pos.y)*exp(-3.*age)*(9.*exp(-d*d*170000.)+.15*exp(-d*110.));
        }
    }
    vec2 aa=vec2(.56,.24)/iResolution.y;
    c=.25*(volcano(p+aa,c)+volcano(p-aa,c)+volcano(p+vec2(-aa.y,aa.x),c)+volcano(p+vec2(aa.y,-aa.x),c));
    c*=max(.24,1.1-.15*dot(uv,uv));
    fragColor=vec4(linearToSrgb(tonemapAgX(c))+ditherTPDF(fragCoord,0),1);
}
