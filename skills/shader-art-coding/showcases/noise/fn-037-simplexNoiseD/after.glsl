// Surface tension | Gerris at dusk
// @render time=0.5
const float angle=.29;
const float elevation=.68;
// Orthographic camera and nearest hit, shared by primary and mirror rays.
// A point at depth t is origin - t * ray.
vec2 aperture;
vec3 V,ray,origin,normal;
float depth,phase,bodyZ;
vec3 pigment;

float material;
vec3 local;
const vec3 sun=vec3(.12,.832,.54);
const float flow=.015;
vec2 nearest(vec2 p,vec2 a,vec2 b){
    vec2 ab=b-a;
    return p-a-ab*clamp(dot(p-a,ab)/dot(ab,ab),0.,1.);
}
void limb(vec3 a,vec3 b,float r,float endR){
    vec3 d=b-a, q=origin-a;
    vec3 e=d-ray*dot(d,ray);
    float t=clamp(dot(q,e)/max(1e-9,dot(e,e)),0.,1.);
    vec3 u=q-d*t;
    float h=dot(u,ray);
    vec3 w=u-h*ray;
    float radius=mix(r,endR,t);
    float disc=radius*radius-dot(w,w);
    if(disc>0. && h+sqrt(disc)>depth){
        depth=h+sqrt(disc);
        // Rotate the cross-section normal into the plane perpendicular to the leg.
        vec3 side=normalize(cross(d,ray)+vec3(1e-8,0,0));
        vec3 front=normalize(cross(side,d));
        normal=normalize(w+front*sqrt(disc));
        material=0.;
        local=vec3(t,radius,0.);
        pigment=mix(vec3(.022,.009,.004),vec3(.32,.12,.035),smoothstep(.55,.99,t));
    }
}
void shell(vec3 c,vec3 size,vec3 dye,float id){
    vec3 q=(origin-c)/size, d=ray/size;
    float a=dot(d,d),b=dot(q,d),k=b*b-a*(dot(q,q)-1.);
    if(k>0.){
        float t=(b+sqrt(k))/a;
        if(t>depth){
            depth=t;
            normal=normalize((q-d*t)/size);
            pigment=dye;
            local=q-d*t;
            material=id;
        }
    }
}
// Slowly sculling middle legs. Sample the same wave at each tarsus.
// Each yz multiplier includes amplitude times input frequency.
vec3 wave(vec2 p){
    vec3 a=simplexNoiseD(p*.87+3.7,phase);
    vec3 b=simplexNoiseD(p*2.28+7.,-phase);
    vec3 c=simplexNoiseD(p*5.8,2.*phase);
    return flow*(a*vec3(1.,.87,.87)+b*vec3(.18,.4104,.4104)+c*vec3(.024,.1392,.1392));
}
vec3 feet[6];
vec2 skate(int i,float s){
    return vec2(i==0?.075:-.165,s*.06);
}
void setupFeet(){
    for(int j=0;j<2;j++){
        float s=float(j)*2.-1.;
        for(int i=0;i<3;i++){
            float stroke=sin(phase+s*.2);
            vec2 f=i==0?vec2(.68,.48):i==1?vec2(.09+.109*stroke,1.12):vec2(-1.06,.76);
            f.y*=s;
            feet[3*j+i]=vec3(f,wave(f).x-.035);
        }
    }
}
void insect(){
    depth=-5.;
    vec3 z=vec3(0,0,bodyZ);
    for(int j=0;j<2;j++){
        float s=float(j)*2.-1.;
        for(int i=0;i<3;i++){
            vec3 a=z+vec3(i==0?.26:i==1?.05:-.07,s*.064,0);
            vec3 f=feet[3*j+i];
            vec3 b=mix(a,f,.43)+vec3(i==1?.18:.06,0,.19);
            vec3 h=mix(b,f,.55)+vec3(.008,0,.013);
            limb(a,b,.023,.012);
            shell(b,vec3(.016),vec3(.064,.023,.007),1.);
            limb(b,h,.012,.009);
            limb(h,f,.009,.005);
            limb(f,f+vec3(skate(i,s),.009),.007,.002);
            shell(a+vec3(0,s*.033,0),vec3(.045,.03,.037),vec3(.15,.06,.011),1.);
        }
        vec3 e=z+vec3(.57,s*.12,.075);
        limb(z+vec3(.39,s*.04,.01),e,.009,.005);
        vec3 m=e+vec3(.114,s*(.052+.028*sin(phase)),.024);
        limb(e,m,.006,.004);
        limb(m,m+vec3(.1,s*(.071+.034*sin(phase+.64)),-.043),.004,.0018);
        shell(z+vec3(.365,s*.078,.054),vec3(.055,.048,.054),vec3(.009,.012,.012),2.);
        // Paired folded forewings
        shell(z+vec3(-.234,s*.042,.049),vec3(.357,.048,.057),vec3(.06,.032,.009),3.);
    }
    for(int i=0;i<8;i++){
        float f=float(i)/7.;
        float w=.096-.05*f*f;
        shell(z+vec3(-.087-.068*float(i),0,-.013),vec3(.069,w,w*.8),vec3(.071,.033,.009),4.);
    }
    shell(z+vec3(.125,0,.016),vec3(.193,.12,.116),vec3(.033,.017,.008),5.);
    shell(z+vec3(.362,0,.023),vec3(.097,.087,.093),vec3(.021,.016,.006),6.);
}
vec3 sky(vec3 r,vec2 field){
    vec2 q=r.xy+.132*field;
    float k=length((q-sun.xy)*vec2(1.,1.4));
    float canopy=smoothstep(.18,.82,r.z+.16*field.y+.14*sin(q.x*14.+q.y*8.));
    vec3 col=mix(vec3(.014,.065,.075),vec3(.43,1.14,1.72),canopy);
    return col+vec3(10.,3.9,.72)*exp(-33.*k*k)+vec3(160,81,26)*exp(-510.*k*k);
}
// A depressed strip with a decaying capillary train around each foot.
vec3 surface(vec2 p){
    vec3 field=wave(p);
    for(int j=0;j<2;j++)for(int i=0;i<3;i++){
        vec2 f=feet[j*3+i].xy;
        vec2 axis=skate(i,float(j)*2.-1.);
        vec2 u=p-f-.42*axis;
        vec2 along=axis*dot(u,axis)/dot(axis,axis);
        vec2 g=u-.51*along;
        float r=sqrt(dot(u,u)+.00004);
        float h=-.042*exp(-86.*dot(u,g));
        float w=(49.+float(i)*3.)*r-2.*phase+float(j)+float(i)*2.1;
        float amp=.00118*exp(-3.6*r)*(i==1?1.34:.75);
        field+=vec3(h+amp*sin(w),-172.*h*g+amp*((49.+float(i)*3.)*cos(w)-3.6*sin(w))*u/r);
    }
    return field;
}
vec3 pond(vec2 base){
    // Solve for the displaced surface along the viewing ray.
    vec2 p=base;
    for(int i=0;i<5;i++) p=base+V.xy/V.z*surface(p).x;
    vec3 f=surface(p);

    vec3 n=normalize(vec3(-f.yz,1));
    vec3 reflection=reflect(-V,n);
    float fr=.022+.978*pow(1.-clamp(dot(V,n),0.,1.),5.);
    ray=normalize(vec3(reflection.xy+.029*aperture,-max(.15,reflection.z)));
    origin=vec3(p,f.x);
    insect();
    vec3 env=depth>.001?vec3(.044,.077,.09):sky(reflection,rot2(angle)*p);
    vec2 u=nearest(p+sun.xy*bodyZ/sun.z,vec2(-.48,0),vec2(.34,0));
    float shade=1.-.84*exp(-34.*dot(u,u));
    vec3 col=vec3(.002,.026,.031)*shade+fr*env*1.6;
    // Flecks of pollen floating on the surface
    vec2 q=(p+.007*vec2(cos(phase),sin(phase)))*12.;
    vec2 seed=hash22(floor(q));
    float d=length(fract(q)-.13-.74*seed);
    col+=vec3(1.,.63,.18)*smoothstep(.64,1.,seed.x)*(1.-smoothstep(.008,.052,d));
    return col;
}
vec3 cuticle(){
    vec3 pos=origin-depth*ray;
    vec3 n=normal;
    vec2 uv=vec2(pos.x,pos.y+(pos.z-bodyZ)*.53);
    float grain=hash12(floor(uv*460.));
    float silk=simplexNoise(uv*vec2(43,206));
    float rough=.051;
    float trim=0.;
    if(material==3.){
        float seam=abs(local.y+.056*silk);
        float vein=abs(sin(17.*local.y+3.*local.x+sin(local.x*6.)+.19*silk));
        trim=.43*smoothstep(.64,.94,seam)+.13*(1.-smoothstep(.0,.34,vein));
        pigment*=.68+.52*silk;
        n.y+=.083*sin(34.*local.y+6.*local.x);
    }
    if(material==4.) trim=.7*smoothstep(.45,.8,local.x);
    if(material>=5.){
        float a=abs(local.y)+.035*silk;
        trim=smoothstep(.58,.66,a)*(1.-smoothstep(.76,.84,a));
        trim+=.33*(1.-smoothstep(.02,.08,a));
        n.x+=.16*smoothstep(.86,1.,cos(local.x*7.5));
    }
    if(material==0.){
        pigment*=.42+.66*grain;
        trim=.31*smoothstep(.89,.94,local.x);
    }
    if(material==2.){
        rough=.006;
        pigment*=.45+.35*grain;
    }
    pigment=mix(pigment,vec3(.73,.41,.105)*(.78+.41*silk),trim);
    n=normalize(n+rough*vec3(silk,grain-.5,.0));
    vec3 R=reflect(-V,n);
    float edge=pow(1.-clamp(dot(n,V),0.,1.),3.);
    float key=max(0.,dot(n,sun));
    vec3 softbox=normalize(vec3(-.48,-.38,.8));
    vec3 lit=pigment*(vec3(.26,.34,.41)+vec3(3.9,2.,.7)*key+max(dot(n,softbox),0.));
    if(material==0.){
        lit*=.49;
        edge*=.62;
    }
    lit+=vec3(.35,.68,.99)*(.05+.27*edge)*smoothstep(.15,.91,R.z);
    lit+=vec3(.9,1.,1.1)*(.24+edge)*exp(22.*(dot(R,softbox)-1.));
    lit+=vec3(8.,4.2,1.5)*(.62+edge)*exp(65.*(dot(R,sun)-1.));
    lit+=vec3(1.8,.91,.34)*edge*key*(.45+grain);
    // Occlusion at leg roots and beneath the ridges of the folded wings.
    float root=length(vec2(pos.x-.08,pos.y*1.65));
    float ao=mix(.37,1.,smoothstep(-.05,.065,pos.z-bodyZ));
    if(material==0. || material==1.) ao=mix(.4,1.,smoothstep(.16,.32,root));
    if(material==4.) ao*=.46+.54*smoothstep(-.8,.32,local.x);
    return lit*ao;
}
void setupCamera(){
    phase=TAU*fract(iTime/3.);
    bodyZ=.165+.014*sin(phase);
    V=vec3(rot2(-angle)*vec2(0,-cos(elevation)),sin(elevation));
    setupFeet();
}
vec3 scene(vec2 uv){
    vec2 p=rot2(-angle)*((uv-vec2(.105,-.024))/vec2(1.,V.z));
    vec3 col=pond(p);
    origin=vec3(p,0);
    ray=-V;
    insect();
    if(depth> -4.) col=cuticle();
    return col*exp(-.22*dot(uv,uv));
}
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    setupCamera();
    vec3 sum=vec3(0);
    for(int i=0;i<9;i++){
        aperture=vec2((i*5)%3-1,(i*5)%9/3-1);
        vec2 uv=(2.*(fragCoord+vec2(i%3-1,i/3-1)/3.)-iResolution.xy)/iResolution.y;
        sum+=tonemapAgXPunchy(scene(uv)*2.);
    }
    fragColor=vec4(linearToSrgb(sum/9.)+ditherTPDF(fragCoord,0),1.);
}
