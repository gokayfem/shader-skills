// Night mail — the aerodrome light above a fogbound financial district
// @render time=2.46
#define AA 3
#define DEBUG_MODE 0
const float lens=3.85;
const vec3 amber=vec3(1.,.393,.093), blue=vec3(.075,.223,.41);
const vec3 lamp=vec3(0,5.24,0);
float phase,hitT,roofShade;
vec3 paint;
float sqrN(float x){return x*x;}

// Analytic intersections with architecture contained in one parcel.
// kind 0 offices, 1 limestone fins, 2 gilded lantern, 3 flashing, 4 light
void block(vec3 eye,vec3 ray,vec3 c,vec3 size,float id,int kind){
    vec3 a=(c-eye)/ray, h=size/abs(ray), nearT=a-h;
    float t=max(nearT.x,max(nearT.y,nearT.z));
    float exitT=min(a.x+h.x,min(a.y+h.y,a.z+h.z));
    if(t>=hitT||t>exitT)return;
    // Intersect a second pair of slabs rotated 45 degrees about vertical.
    float flatT=t;
    if(kind==0 || kind==1 || kind==2){
        float cut=min(size.x,size.z)*(kind==1?.29:.085);
        vec2 o=eye.xz-c.xz;
        vec2 v=vec2(ray.x+ray.z,ray.x-ray.z);
        v=mix(vec2(1e-7),v,greaterThan(abs(v),vec2(1e-7)));
        vec2 mid=-vec2(o.x+o.y,o.x-o.y)/v;
        vec2 rad=(size.x+size.z-cut)/abs(v);
        t=max(t,max(mid.x-rad.x,mid.y-rad.y));
        if(t>=hitT||t>min(exitT,min(mid.x+rad.x,mid.y+rad.y)))return;
    }
    hitT=t;
    vec3 q=eye+ray*t-c;
    bool side=nearT.x==t;
    vec2 face=side?q.zy:q.xy;
    float wide=side?size.z:size.x;
    float y=q.y+c.y;
    float u=face.x+wide;
    float px=t*2./(lens*iResolution.y);
    float edge=min(wide-abs(face.x),size.y-abs(q.y));
    float rim=1.-smoothstep(0.,.003+px,edge);
    float lit=side?.055:1.;
    float refl=exp(-abs(ray.x+.38)*7.);
    float sunEdge=exp(-max(0.,u)*34.);
    float topLight=smoothstep(.1,3.8,y);
    vec3 sky=blue*(.13+.54*lit)+vec3(.72,.27,.12)*lit*refl;
    vec3 rock=mix(blue,vec3(.55,.47,.43),lit*.68);
    paint=sky*(.024+.17*id)*(.17+topLight);
    if(kind==0){
        vec2 grid=vec2(u*floor(15.+id*18.),y*floor(17.+id*9.));
        vec2 cell=floor(grid), st=fract(grid);
        vec3 m=hash32(cell+floor(id*512.));
        float suite=hash12(floor(cell/vec2(4,1))+floor(id*213.));
        float glass=step(abs(st.x-.5),.42)*step(abs(st.y-.54),.32);
        float shade=step(m.x*.68,st.y);
        float light=step(.79,suite*.74+.26*m.y);
        float lampRow=smoothstep(.62,.84,st.y);
        vec3 interior=mix(amber,vec3(.57,.88,1.),smoothstep(.42,.79,hash12(vec2(cell.y,id*600.))));
        vec3 rooms=interior*light*(.3+2.*m.z)*(.15+shade)*(.34+lampRow*2.);
        float blur=smoothstep(.23,1.15,px*24.);
        paint+=mix(glass*rooms,interior*.078,blur);
        paint*=.62+.38*glass;
        paint+=rim*sky*.08;
        // Warm reflections stretch down bays of curtain wall.
        float panel=hash12(vec2(cell.x,id*731.));
        paint+=vec3(1.,.43,.17)*lit*glass*panel*panel*(.04+.24*sunEdge)*topLight;
        paint*=.58+.42*smoothstep(.0,.053,size.y-q.y);
    }
    if(kind==1){
        float uplight=exp(-8.*(q.y+size.y));
        paint=rock*(.11+.35*lit)+amber*(.17+.9*lit)*uplight*3.;
        paint*=.78+.18*valueNoise(vec2(face.x*520.,y*44.));
        paint+=rim*sky*.45;
        float groove=1.-smoothstep(.001,.004+px,abs(face.x));
        paint*=1.-groove*.48;
        paint+=amber*lit*.36*sunEdge;
        paint*=.53+.47*smoothstep(.0,.04,size.y-q.y);
    }
    if(kind==2){
        float flutes=fract(u*36.);
        paint=amber*(.25+lit*.65)*(1.+4.*smoothstep(.23,.28,abs(flutes-.5)))*exp(-3.*(q.y+size.y));
        paint+=rim*amber*1.8;
    }
    if(kind==3)paint=sky*.055+rim*amber*.56;
    if(nearT.y==t){
        vec2 border=size.xz-abs(q.xz);
        float d=min(border.x,border.y);
        float seam=step(.9,fract(q.x*14.));
        paint=sky*(.16+.16*valueNoise(q.xz*27.+c.xz)-.04*seam);
        paint*=.4+.6*smoothstep(.015,.075,d);
        paint+=sky*.35*(1.-smoothstep(.005,.012+px,d));
        if(kind>0)paint+=amber*.26;
        if(kind==0)paint*=roofShade;
    }
    if(t>flatT){
        // Corner piers catch a thin strip of light from the west.
        paint=kind==0?sky*(.18+.12*id)*topLight:mix(rock,amber,.64)*.65;
        if(kind==2)paint+=amber*1.14;
    }
    if(kind==5)paint=vec3(7.,.045,.009)*(.1+.9*pow(.5+.5*cos(phase*2.+id*28.),8.));
    if(kind==4)paint=vec3(18.,9.,2.);
}

void summit(vec3 eye,vec3 ray){
    block(eye,ray,vec3(0,1.94,0),vec3(.386,1.94,.386),.81,0);
    for(int j=0;j<5;j++){
        float i=float(j), w=.345-.055*i, y=3.88+.184*i;
        block(eye,ray,vec3(0,y+.092,0),vec3(w,.092,w),.84,j<2?0:2);
        block(eye,ray,vec3(0,y+.174,0),vec3(w+.011,.011,w+.011),.5,3);
        for(int k=-2;k<=2;k++){
            float x=float(k)*(w-.02)*.5;
            block(eye,ray,vec3(x,y+.09,-w),vec3(.014,.09,.018),.8,1);
            block(eye,ray,vec3(w,y+.09,x),vec3(.018,.09,.014),.8,1);
        }
    }
    for(int j=0;j<3;j++){
        float y=3.808+.027*float(j);
        block(eye,ray,vec3(0,y,0),vec3(.403,.008,.403),.8,3);
    }
    for(int j=-4;j<=4;j++){
        float x=float(j)*.09;
        float h=3.88-.009*abs(float(j));
        block(eye,ray,vec3(x,h*.5,-.388),vec3(.014,h*.5,.019),.8,1);
        block(eye,ray,vec3(.388,h*.5,x),vec3(.019,h*.5,.014),.8,1);
    }
    block(eye,ray,vec3(0,4.88,0),vec3(.06,.08,.06),.8,2);
    for(int j=0;j<4;j++){
        float y=4.974+.063*float(j);
        block(eye,ray,vec3(0,y,0),vec3(.035,.006,.035),.5,3);
    }
    block(eye,ray,vec3(0,5.08,0),vec3(.023,.12,.023),.8,3);
    block(eye,ray,vec3(0,5.19,0),vec3(.069,.013,.069),.8,3);
    block(eye,ray,lamp,vec3(.038),.8,4);
    block(eye,ray,vec3(0,5.284,0),vec3(.051,.008,.051),.8,3);
}

// Gaussian approximation to single scattering along the rotating beam.
vec3 beacon(vec3 eye,vec3 ray){
    vec3 v=lamp-eye;
    vec3 axis=normalize(vec3(cos(phase-.95),.08,sin(phase-.95)));
    float t=dot(v,ray), c=dot(ray,axis);
    float u=clamp((t*c-dot(v,axis))/max(.001,1.-c*c),0.,11.);
    float z=clamp(t+c*u,0.,hitT);
    float w=.034+u*.063;
    vec3 d=(ray*z-v-axis*u)/w;
    float beam=exp(-dot(d,d)*1.5)*exp(-u*.32)*smoothstep(0.,.12,u);
    float dist=length(ray*t-v);
    float glow=.004/(.001+sqrN(dist))*exp(-dist*2.)*smoothstep(t-.14,t,hitT);
    float vapor=.65+.65*valueNoise((eye+ray*z)*2.2+vec3(sin(phase),0,cos(phase))*.21);
    return vec3(1,.72,.42)*(vapor*beam*(1.1-.57*c)+glow*(1.+5.*pow(max(0.,-c),28.)));
}

vec3 traceCity(vec3 eye,vec3 ray){
    vec3 lo=vec3(-60.5,0,-12.5), hi=vec3(60.5,7,100.5);
    ivec3 dims=ivec3(121,7,113), b,s;
    vec3 nt,dt;
    vec2 span=volumeBoxBounds(eye,ray,lo,hi,130.);
    float t=span.x;
    brickDdaInit(eye,ray,t,lo,hi,dims,b,s,nt,dt);
    hitT=130.;
    paint=blue;
    float cost=0.;
    for(int k=0;k<190;k++){
        if(t>=span.y||!brickInBounds(b,dims))break;
        cost+=1.;
        vec2 lot=vec2(b.xz)-vec2(60,12);
        vec3 r=hash32(lot+32.);
        bool hero=length(lot)<.1;
        float height=hero?5.3:.65+3.45*pow(r.x,3.)*smoothstep(0.,5.,length(lot));
        vec3 base=vec3(lot.x,0,lot.y);
        // Conservative vertical bound includes the penthouse and radio masts.
        if(float(b.y)<(hero?height:height+1.18)){
            roofShade=1.;
            if(hero)summit(eye,ray);
            else{
                vec3 size=vec3(.21+.18*r.y,height*.5,.19+.21*r.z);
                vec3 spec=hash32(lot-83.);
                vec3 shift=vec3(spec.x-.5,0,spec.z-.5)*.12;
                float rise=.04+height*.127*spec.y;
                vec3 mech=vec3(.42+.39*r.y,1.,.38+.43*r.x)*vec3(size.x,rise*.5,size.z);
                vec2 local=(eye+ray*((height-eye.y)/ray.y)-base-shift).xz;
                vec2 delta=abs(local-vec2(.35,.13)*rise)-mech.xz-vec2(.35,.13)*rise;
                roofShade=.26+.74*smoothstep(-.01,.025+.08*rise,max(delta.x,delta.y));
                block(eye,ray,base+vec3(0,size.y,0),size,r.z,0);
                roofShade=1.;
                block(eye,ray,base+shift+vec3(0,height+mech.y,0),mech,r.y,spec.y>.45?0:3);
                base+=shift+vec3(0,height+rise,0);
                if(spec.x>.65){
                    float mast=.15+.36*r.z;
                    block(eye,ray,base+vec3(0,mast*.5,0),vec3(.009,mast*.5,.009),r.y,3);
                    block(eye,ray,base+vec3(0,mast,0),vec3(.014,.016,.014),spec.z,5);
                }else if(spec.z>.46){
                    for(int j=-1;j<=1;j++){
                        block(eye,ray,base+vec3(min(.067,mech.x-.023)*float(j),.028,0),vec3(.021,.028,.052),r.z,3);
                    }
                }
            }
            if(hitT<=brickDdaNextT(nt))break;
        }
        t=brickDdaNextT(nt);
        brickDdaStep(b,s,nt,dt);
    }
    #if DEBUG_MODE == 4
    return vec3(cost*.025,.09,.3);
    #endif
    vec3 p=eye+hitT*ray;
    float sun=exp(-abs(ray.x+.77)*5.);
    vec3 haze=mix(blue*.31,vec3(1.65,.55,.21),sun*sun);
    vec2 wind=.13*vec2(sin(phase),cos(phase));
    vec2 f=(eye+ray*min(hitT,3.45/max(.01,-ray.y))).xz;
    float cloud=valueNoise(f*.53+wind)+.44*valueNoise(f*1.7+wind)+.21*valueNoise(f*4.+wind)+.09*valueNoise(f*11.+wind);
    float bank=1.-smoothstep(.3,2.1,p.y-(cloud-.8)*2.5);
    float air=max(0.,hitT-6.)*.069+bank*2.15;
    vec3 col=mix(paint,haze*(.23+.85*cloud),1.-exp(-air));
    // Forward scattering softens the lamps and the illuminated lantern.
    vec3 off=vec3(0,4.57,0)-eye;
    float halo=length(off-ray*dot(off,ray));
    col+=amber*.18*exp(-halo*4.5);
    return col+beacon(eye,ray);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    vec3 eye=vec3(3.3,5.95,-5.7);
    vec3 f=normalize(vec3(-.84,3.93,-.46)-eye),r=normalize(cross(vec3(0,1,0),f));
    vec2 uv=(2.*fragCoord-iResolution.xy)/iResolution.y;
    vec3 sum=vec3(0);
    for(int x=0;x<AA;x++)for(int y=0;y<AA;y++){
        vec2 p=uv+((vec2(x,y)+.5)*2./float(AA)-1.)/iResolution.y;
        vec3 col=traceCity(eye,normalize(f*lens+r*p.x+cross(f,r)*p.y));
        sum+=tonemapAgXPunchy(col*1.4/(1.+.15*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(sum/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
