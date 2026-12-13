// Winter crossing | Lofoten, blue hour
// @render time=1.2
const int STEPS=144;
const float ACTIVITY=1.0;
const float EXPOSURE=1.;
float phase;
bool waterRay;
float bell(float x){ return exp(-x*x); }

// A bent sheet of field-aligned filaments. Emission is optically thin.
// Integrate only the part of the ray in the upper atmosphere tile.
vec3 lights(vec3 ro,vec3 rd){
    vec2 span=volumeBoxBounds(ro,rd,vec3(-10,.84,2.3),vec3(10,6,8.2),20.);
    if(span.x<0.)return vec3(0);
    float ds=(span.y-span.x)/float(STEPS);
    vec3 sum=vec3(0);
    for(int i=0;i<STEPS;i++){
        vec3 p=ro+rd*(span.x+(float(i)+.5)*ds);
        float x=p.x+.12*p.y;
        float drift=.21*sin(phase+x*.77);
        float fold=sin(1.16*x+.6+drift);
        float z=4.95+1.48*fold+.38*sin(2.8*x+drift*2.)+.15*sin(5.1*x+.4*cos(phase));
        float d=p.z-z;
        float h=p.y-1.29-.19*sin(x*1.37-1.4)-.055*cos(phase-2.*x);
        float ray=valueNoise(vec2(26.*x+.8*sin(phase),p.z*1.3));
        float streak=valueNoise(vec2(7.*x+drift,p.z*.85));
        float pulse=.69+.40*cos(phase-2.3*x+streak);
        float energy=(.22+ray*ray+.84*streak*streak)*pulse;
        float band=(bell(d*6.)+.22*bell(d*2.2))*energy;
        vec3 c=mix(vec3(.025,1.,.48),vec3(.21,.22,1.),smoothstep(.18,1.25,h));
        c=mix(c,vec3(.94,.12,.58),smoothstep(.9,2.4,h));
        sum+=c*band*exp(-1.48*max(h,0.))*smoothstep(-.11,.14,h)*ds;
    }
    return sum*ACTIVITY*3.1;
}
vec3 stars(vec2 uv,float scale){
    vec2 q=uv*scale;
    vec2 id=floor(q);
    float a=hash12(id+43.);
    vec2 r=(fract(q)-.16-.68*hash22(id))/scale;
    float b=pow(a,53.);
    return mix(vec3(.45,.71,1.),vec3(1.,.72,.48),hash12(id))*
        b*(1.11*bell(length(r)*410.)+.06*b*bell(length(r)*123.));
}
// Slanted ribs break up the snowline on the valley walls.
float relief(vec2 p){
    float x=p.x+.32*p.y;
    float peak=max(.62-.91*abs(x+1.04),.42-.87*abs(x-1.26));
    peak=max(peak,max(.39-abs(x+.54),.31-.7*abs(x-.71)));
    peak=max(peak,.115+.1*sin(7.*x));
    float v=peak-.82*abs(p.y);
    vec2 q=p*4.8;
    float amp=.155;
    for(int i=0;i<8;i++){
        v-=amp*(abs(2.*valueNoise(q)-1.)-.36);
        q=mat2(1.82,1.04,-1.04,1.82)*q+1.2;
        amp*=.53;
    }
    return v;
}
vec3 mountain(vec2 uv,vec3 sky){
    if(uv.y>.85)return sky;
    float z=.94;
    for(int i=0;i<100;i++){
        float gap=uv.y-relief(vec2(uv.x,z));
        if(gap<.001){
            vec2 p=vec2(uv.x,z);
            float radius=waterRay?.012:.003;
            vec2 e=vec2(radius,0);
            vec3 n=normalize(vec3(relief(p-e)-relief(p+e),2.*radius,relief(p-e.yx)-relief(p+e.yx)));
            float snow=smoothstep(.33,.67,n.y+.24*fbm(p*75.,4)+.47*uv.y);
            vec3 l=normalize(vec3(.91,.53,-.28));
            float shade=1.;
            for(int j=1;j<10;j++){
                float t=.009*pow(1.57,float(j));
                shade=min(shade,smoothstep(-.18,.13,(uv.y+t*l.y-relief(p+t*l.xz))/t));
            }
            float key=max(0.,dot(n,l))*shade;
            vec3 stone=mix(vec3(.008,.014,.025),vec3(.11,.19,.29),snow);
            vec3 c=stone*(vec3(.15,.22,.34)+vec3(1.1,1.03,.97)*key);
            c+=vec3(.035,.067,.103)*exp(-3.4*max(z,0.));
            return c;
        }
        z-=max(.003,gap*.32);
        if(z<-.36)break;
    }
    return sky;
}
// The boathouse stands above the tide on piles. Coordinates here are
// angular offsets in the long lens image, y = 0 at the waterline.
vec3 building(vec2 p,vec3 c,float occupied){
    float gable=abs(p.x+.046);
    float ridge=.135-.18*(p.x+.046);
    float roof=min(.145-.82*gable,ridge);
    if(p.x>-.046)roof=max(roof,min(ridge,.133-.82*abs(p.x-.019)));
    float panel=.58+.42*valueNoise(vec2(floor(p.x*141.),2.));
    if(p.y>.022 && p.y<.094 && p.x>-.104 && p.x<.085){
        c=vec3(.123,.016,.006)*panel;
        if(p.x>.011)c*=.34;
        if(abs(p.x-.011)<.003 || p.x<-.099 || p.x>.081)c=vec3(.14,.14,.12);
        vec2 w=vec2(abs(p.x+.046)-.027,p.y-.061);
        if(abs(w.x)<.014 && abs(w.y)<.019){
            c=vec3(.24,.117,.051);
            if(abs(w.x)<.011 && abs(w.y)<.016){
                float sash=abs(w.x)<.0013 || abs(w.y)<.0016 ? .08:1.;
                c=vec3(6.,2.1,.39)*occupied*sash*(.76+.24*sin(w.x*460.));
            }
        }
        if(abs(p.x-.044)<.016 && p.y<.071)c=vec3(.007,.009,.012);
        if(abs(p.x-.067)<.006 && abs(p.y-.061)<.011)c=vec3(1.6,.49,.1)*occupied;
    }
    if(abs(p.x-.025)<.008 && p.y<.152 && p.y>.11)c=vec3(.016,.017,.023);
    if(p.x>-.115 && p.x<.095 && p.y>.086 && p.y<roof){
        c=vec3(.085,.014,.006)*panel;
        if(p.y>.092-.15*p.x && p.x>-.046 && p.y>.141-.82*gable)
            c=vec3(.125,.21,.28)*(.72+.28*valueNoise(p*115.));
        if(p.y>roof-.006 || abs(p.y-.145+.82*gable)<.005)c=vec3(.36,.44,.53);
        if(gable<.009 && abs(p.y-.109)<.009)c=vec3(1.7,.41,.07)*occupied;
    }
    return c+vec3(.24,.054,.006)*occupied*bell(length(p-vec2(-.046,.066))*17.);
}
vec3 coast(vec2 uv,vec3 c){
    if(uv.y>.35)return c;
    float x=uv.x;
    float rock=.026+.075*fbm(vec2(x*4.,1.7),7)+.13*smoothstep(.96,1.76,abs(x));
    rock*=smoothstep(.01,.48,abs(x-.65));
    if(x>.83 || x<-.65){
        for(int i=0;i<3;i++){
            float k=float(i);
            float id=floor(x*17.+k*.37);
            float dx=x-(id+.28+.44*hash12(vec2(id,k))-k*.37)/17.;
            float h=.043+.117*hash12(vec2(id,6.+k));
            float y=(uv.y-rock+.021)/h;
            // Drooping boughs, each tier offset about a leaning trunk.
            dx+=.007*y*(hash11(id)-.5);
            float tier=y*11.+abs(dx)*96.+hash11(id);
            float branch=fract(tier)*(.43+.57*valueNoise(vec2(dx*320.,y*35.)));
            branch+=.22*valueNoise(vec2(id+dx*95.,floor(tier)));
            if(y<1. && y>0. && abs(dx)<h*(1.-y)*(.08+.34*branch))
                c=vec3(.004,.011,.018)*(.59+k*.24+branch*.52);
        }
    }
    if(uv.y<rock)c=vec3(.007,.013,.02)*(.5+valueNoise(uv*116.))+
        vec3(.043,.067,.091)*smoothstep(rock-.018,rock,uv.y)*valueNoise(uv*54.);
    if(x>.22 && x<1.13){
        if(x>.305 && x<.98){
            if(uv.y<.024 && abs(fract(14.*x)-.5)<.069)c=vec3(.003,.004,.006);
            if(abs(uv.y-.022)<.006)c=vec3(.021,.014,.014);
            if(abs(uv.y-.028)<.002)c=vec3(.084,.094,.12);
            if(uv.y>.018 && uv.y<.031)c+=vec3(.57,.19,.038)*
                (bell((x-.58)*18.)+.75*bell((x-.377)*17.))*valueNoise(uv*121.);
        }
        c=building((uv-vec2(.881,.01))/.63,c,.063);
        c=building(uv-vec2(.626,.003),c,1.);
        if(abs(x-.377)<.003 && uv.y<.104)c=vec3(.011,.01,.008);
        float d=length(uv-vec2(.377,.102));
        c+=vec3(1.,.41,.1)*(8.*bell(d*188.)+.32*bell(d*31.)+.058*bell(d*11.));
    }
    return c;
}
vec3 fjord(vec2 uv,bool reflection){
    waterRay=reflection;
    vec3 rd=normalize(vec3(uv,1.86));
    vec3 col=vec3(.003,.006,.024)+vec3(.12,.19,.26)*exp(-4.*uv.y);
    col+=vec3(.32,.11,.047)*bell((uv.x-.72)*1.5)*bell(uv.y*3.6);
    if(!reflection)col+=stars(uv,36.)+stars(uv+3.,68.)*.3;
    float haze=fbm(uv*vec2(2.,15.)+vec2(.03*sin(phase),0.),6);
    col+=vec3(.09,.052,.04)*smoothstep(-.25,.46,haze)*bell((uv.y-.24)*6.);
    col+=lights(vec3(0),rd);
    return coast(uv,mountain(uv,col));
}
vec3 photograph(vec2 uv){
    uv.y+=.38;
    if(uv.y>0.)return fjord(uv,false);
    float depth=-uv.y;
    vec2 p=vec2(uv.x,4.)/(depth+.32);
    float ripple=fbm(p*vec2(4.,11.)+vec2(.42*sin(phase),.42*cos(phase)),4);
    float wave=sin(p.y*23.+phase+2.*ripple);
    uv.y=depth+smoothstep(0.,.035,depth)*(.013+.145*depth)*(ripple+.18*wave);
    uv.x+=ripple*.033;
    return fjord(uv,true)*(.64-.52*depth)+vec3(.003,.008,.014);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*mod(iTime,3.)/3.;
    vec3 sum=vec3(0);
    for(int i=0;i<4;i++){
        vec2 jitter=(vec2(i%2,i/2)-.5)*.5;
        vec2 uv=(2.*(fragCoord+jitter)-iResolution.xy)/iResolution.y;
        sum+=tonemapACES(photograph(uv)*EXPOSURE/(1.+.19*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(sum*.25)+ditherTPDF(fragCoord,0),1);
}
