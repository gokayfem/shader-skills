// Cinder / three seconds after the flame
// @render time=0.55
// All radiance is linear until the final encode.
const float EXPOSURE = 1.18;
const float DRAFT = 0.52;
const float HEAT = 1.0;
const float TURN = 6.283185307;
float sqM(float a){return a*a;}
float rough(vec3 p){return valueNoise(p)-0.5;}
float coal(vec3 p){
    vec3 b = p*vec3(.73,1.,1.);
    b.y-=.034*sin(7.*p.x);
    float d=length(b)-.337-.028*sin(p.x*6.);
    vec2 v=abs(p.yz)-.132;
    float stem=length(max(v,0.))+min(max(v.x,v.y),0.)-.016;
    stem=max(p.x,stem+.036*smoothstep(-1.18,-.52,p.x));
    float charred=smoothstep(-1.23,-.53,p.x);
    float h=max(.0,.085-abs(d-stem));
    float base=min(d,stem)-h*h/.34;
    if(base>.11)return base-.053;
    vec3 r=p*mix(vec3(.17,1.,1.),vec3(1.),smoothstep(-.58,-.26,p.x));
    return base+mix(.004,.053,charred)*(rough(r*10.)+.45*rough(r*24.)+.21*rough(r*58.));
}
vec3 normalM(vec3 p){
    vec2 e=vec2(.003,0.);
    return normalize(vec3(coal(p+e.xyy)-coal(p-e.xyy),coal(p+e.yxy)-coal(p-e.yxy),coal(p+e.yyx)-coal(p-e.yyx)));
}
float smoke(vec2 p,float t){
    float h=max(.0,p.y);
    float phase=t-5.*h;
    float spread=.024+.17*h;
    float x=p.x-h*(DRAFT+.24*sin(phase)+.092*sin(2.*phase+2.));
    if(p.y<=0. || abs(x)>3.0*spread) return 0.;
    float sum=0.;
    // Integrate a deformed sheet along the optical axis. Folds collect more light.
    for(int i=0;i<152;i++){
        float z=(float(i)+.5)*(2./152.)-1.;
        float a=phase+z*2.;
        float u=.75*z+.53*sin(4.*z+phase)+.27*sin(7.*z+2.*phase);
        u+=.21*sin(11.*z+2.*sin(a)+phase);
        float dx=x/spread-u;
        dx+=.15*sin(6.*u+3.*z+phase+sin(phase+u*3.))+.065*cos(11.*u-2.*phase+z);
        sum+=exp(-sqM(dx/.095)-3.6*z*z)*(.66+.34*cos(a+z*3.));
    }
    return sum*.081*exp(-1.05*h)*smoothstep(0.,.11,p.y);
}
vec3 room(vec2 uv){
    vec3 c=vec3(.006,.03,.044)*exp(-1.6*length(uv-vec2(.54,.51)));
    for(int i=0;i<22;i++){
        vec3 r=hash33(vec3(i,74,17));
        vec2 pos=(r.xy-.5)*vec2(4.1,2.35);
        float d=length(uv-pos)/(.12+.31*r.z);
        vec3 hue=mix(vec3(.04,.15,.21),vec3(.5,.19,.042),step(.69,r.x));
        c+=hue*sqM(r.z)*(.09*exp(-.71*d*d)+.22*(1.-smoothstep(.62,1.26,d)));
    }
    return c*vec3(.83,.91,1.)*.68;
}
vec3 surface(vec3 p,vec3 rd,float t){
    vec3 n=normalM(p);
    vec3 key=normalize(vec3(-.36,.92,-.23));
    float occ=clamp(.5+.5*coal(p+n*.042)/.042,.12,1.);
    float shade=1.;
    for(int j=1;j<=7;j++){
        float s=.006*float(j*j);
        shade=min(shade,clamp(4.*coal(p+n*.003+key*s)/s,0.,1.));
    }

    vec3 g=p*vec3(3.,118.,118.);
    float thread=valueNoise(g+rough(p*6.)*.85);
    float seam=abs(rough(p*vec3(2.,53.,51.))+.09*rough(g));
    thread*=1.-.84*exp(-seam*39.);
    float charred=smoothstep(-1.22,-.91,p.x+.19*rough(p*9.)+.11*thread);
    float grit=valueNoise(p*171.);
    vec3 wood=mix(vec3(.21,.085,.03),vec3(.94,.56,.22),thread)*(.68+.53*grit);
    vec3 f=p*vec3(mix(.24,1.,smoothstep(-.57,-.32,p.x)),1.,1.);
    float flake=rough(f*13.)+.58*rough(f*38.)+.42*rough(f*87.)+.35*(grit-.5);
    float dust=smoothstep(-.19,.45,flake+.22*p.y+.26*p.x);
    vec3 carbon=mix(vec3(.014,.011,.009),vec3(.54,.57,.62),dust*dust)*(.28+1.31*grit);
    vec3 base=mix(wood,carbon,charred);
    float edge=pow(1.-clamp(dot(-rd,n),0.,1.),3.);
    float diffuse=max(dot(n,key),0.)*shade;
    vec3 col=base*(vec3(.105,.123,.16)*(.75+.52*n.y)+vec3(1.38,1.66,2.)*diffuse);
    col+=vec3(.36,.61,.87)*(.024+edge)*(.08+diffuse)*(.24+grit);
    col+=base*vec3(.78,.37,.15)*max(0.,dot(n,normalize(vec3(.7,-.65,.1))));
    col*=occ;
    // Uneven oxidation front under a thin, insulating skin of ash.
    float front=p.x+.13+.13*sin(p.y*9.+p.z*6.)+.18*rough(p*6.);
    float breath=.5+.5*sin(t-6.*p.x+3.*p.y+.38*sin(2.*t));
    float temp=exp(-sqM(front/.255))*(.62+.55*breath);
    float line=abs(rough(f*10.+.47*rough(f*26.))+.22*rough(p*65.));
    float split=exp(-25.*line);
    float openM=smoothstep(.02,.44,-flake+.23*split);
    temp*=.82+.31*sin(14.*p.y+11.*p.x-t+.8*rough(p*7.));
    float power=HEAT*temp*(.022+openM*openM*1.76+split*.83);
    col+=vec3(4.1*power,.51*power*power,.038*power*power*power);
    col+=vec3(.31,.026,.001)*exp(-sqM(front/.39))*(.28+breath)*(.3+dust);
    return col;
}
vec3 shot(vec2 uv,float t){
    vec2 p=uv-vec2(-.225,-.276);
    vec2 q=mat2(.91,-.4146,.4146,.91)*p;
    vec3 ro=vec3(q,.57),rd=vec3(0.,0.,-1.);
    mat2 twist=mat2(.891,.454,-.454,.891);
    ro.yz=twist*ro.yz;
    rd.yz=twist*rd.yz;
    float s=0.;
    vec3 col=room(uv);
    if(abs(q.y)<.47 && q.x<.61){
        for(int i=0;i<76;i++){
            vec3 pt=ro+s*rd;
            float d=coal(pt);
            if(d<.0008){col=surface(pt,rd,t);break;}
            s+=.63*d;
            if(s>.83)break;
        }
    }
    float pulse=.76+.22*sin(t+.64)+.1*sin(2.*t);
    vec2 vent=p-vec2(-.19,.235);
    float density=smoke(vent,t);
    density+=.32*smoke(vent*vec2(1.35,1.02)-vec2(.062,.028),t+.87);
    col+=density*(vec3(.38,.61,.8)+vec3(2.,.41,.046)*exp(-5.*max(0.,vent.y))*pulse);
    col+=HEAT*vec3(.13,.014,.001)*pulse*exp(-4.*length(p+vec2(.14,.045)));
    return col*exp(-.29*dot(uv,uv));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 mapped=vec3(0.);
    for(int i=0;i<4;i++){
        vec2 off=vec2(i%2,i/2)*.5-.25;
        vec2 uv=(2.*(fragCoord+off)-iResolution.xy)/iResolution.y;
        vec3 c=shot(uv,TURN*fract(iTime/3.));
        mapped+=.25*(1.-exp(-EXPOSURE*c));
    }
    fragColor=vec4(linearToSrgb(mapped)+ditherTPDF(fragCoord,0),1.);
}
