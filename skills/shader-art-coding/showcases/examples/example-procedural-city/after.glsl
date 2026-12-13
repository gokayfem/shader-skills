// Parcel -> mass -> setback -> roof -> facade. Original texture-free city at blue hour.
// 3x3 neighbor checks plus an unvisited-cell distance cap prevent taller remote blocks being skipped.
// Windows are filtered material fields; their emission is illustrative, not global illumination.
// @render time=4.0
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
#define DEBUG_MODE 0 // 0 beauty | 2 normals | 3 parcel IDs | 4 steps | 5 window mask
const float PARCEL = 3.6;
const vec3 CITY_SUN = normalize(vec3(0.122,0.122,-1.0));
const int AA = 4; // 1 for live preview, 4 for stills
const float RIVER=2.0*PARCEL;
const float TRACK=1.5*PARCEL;
const float FOCAL=1.51;

const vec2 CENTER=vec2(0,-3);
bool landmark(vec2 id){return all(equal(id,CENTER));}
vec4 cityProfile(vec2 id) {
    vec4 b=buildingProfile(id,vec2(2.2,12.5),vec2(0.69,1.29));
    // Two commercial clusters separated by the old warehouse belt.
    vec2 d=min(abs(id-vec2(-1,-4)),abs(id-vec2(6,-7)));
    float core=1.0-smoothstep(1.0,5.0,length(d));
    b.x*=mix(0.55,1.32,core);
    if(id.y>0.0 && abs(id.x-2.0)<3.5){
        b.x=1.5+b.x*0.39;
        b.yz=mix(b.yz,vec2(1.32,1.23),0.67);
    }
    if(id.x==0.0 && id.y> -3.0) b.x=min(b.x,4.0);
    if(abs(id.x-2.0)<2.0) b.x*=0.47;
    b.x=max(1.5,floor(b.x*6.0)/6.0);
    if(landmark(id)) b=vec4(18.0,1.38,1.24,2.0);
    return b;
}
float setback(vec4 b){return b.w<0.5?1.0:(b.w<1.5?0.64:0.80);}
float shoulder(vec4 b){return floor(b.x*(b.w<1.5?5.38:4.25))/6.0;}
float trainX(){return mod(iTime*1.86+21.55,60.0)-22.0;}

// Harbor launch. Coordinates across the beam, height above water, distance forward.
float phaseNow(){return iTime*0.105+1.48;}
vec2 ferryPosition(float a){return vec2(RIVER+3.38*cos(a),3.2+6.66*sin(a));}
vec2 heading(float a){return normalize(vec2(-3.38*sin(a),6.66*cos(a)));}
vec2 ferryLocal(vec2 p){
    float a=phaseNow();
    vec2 f=heading(a), v=p-ferryPosition(a);
    return vec2(dot(v,vec2(f.y,-f.x)),dot(v,f));
}
vec3 vesselFrame(vec3 p){
    vec2 b=ferryLocal(p.xz);
    return vec3(b.x,p.y-0.009*sin(iTime*2.65)-0.012*b.y*sin(iTime*1.8)-0.034*b.x*cos(iTime*2.3),b.y);
}
float stripe(float x,float w,float fp){return 1.0-smoothstep(w-fp*0.5,w+fp*0.5,abs(x));}
float sheer(float z){return 0.222+0.077*z*z+0.042*z;}
float beamAt(float z){
    float a=max(z+0.05,0.0);
    return 0.367-0.245*a*a-0.087*max(-z-0.53,0.0);
}
float launch(vec3 v){
    vec3 a=vec3(abs(v.x),v.y,v.z);
    float beam=beamAt(clamp(v.z,-1.18,1.18));
    float top=sheer(clamp(v.z,-1.18,1.18));
    float side=a.x-beam+0.27*(top-v.y);
    // Raked stem and transom, brass rubbing strake and varnished cap rail.
    float end=max(v.z-1.15-0.32*(v.y-0.37),-v.z-1.14);
    float hull=max(max(side,end),max(v.y-top,-0.18-v.y))*0.72;
    hull=min(hull,max(max(side-0.012,end),abs(v.y-top+0.038)-0.013)*0.70);
    // Teak coachroof, inward-sloping windshield, skylight and wheelhouse.
    float cabin=sdRoundBox(v-vec3(0,0.322,-0.095),vec3(0.259,0.096,0.682),0.033);
    float pane=sdBox(v-vec3(0,0.513,-0.125),vec3(0.264,0.082,0.621));
    pane=max(pane,(v.z-0.495+0.76*(v.y-0.43))*0.79);
    float hood=sdRoundBox(v-vec3(0,0.604,-0.156),vec3(0.286,0.014,0.635),0.013);
    float hatch=sdBox(v-vec3(0,0.645,-0.4),vec3(0.165,0.024,0.21));
    float d=min(min(hull,cabin),min(pane,min(hood,hatch)));
    // Radar, whip, rail stanchions and fenders hung from the gunwale.
    d=min(d,sdCapsule(v,vec3(0,0.62,0.143),vec3(0,0.915,0.028),0.014));
    d=min(d,sdBox(v-vec3(0,0.798,0.066),vec3(0.145,0.014,0.018)));
    d=min(d,sdBox(v-vec3(0,0.718,0.096),vec3(0.079,0.032,0.052)));
    d=min(d,sdBox(a-vec3(0.275,0.651,0.29),vec3(0.019,0.021,0.051)));
    float along=v.z-clamp(floor(4.0*v.z+0.5),-4.0,4.0)*0.25;
    float railX=a.x-beam+0.032;
    float railY=v.y-top;
    float post=sdBox(vec3(railX,railY-0.061,along),vec3(0.007,0.069,0.006));
    float rail=max(length(vec2(railX,railY-0.127))-0.009,abs(v.z)-1.01);
    d=min(d,min(rail,post)*0.71);
    float fender=v.z-clamp(floor((v.z+0.14)/0.49+0.5),-1.0,1.0)*0.49+0.14;
    d=min(d,sdCapsule(vec3(a.x-beam,v.y,fender),vec3(0.016,0.115,0),vec3(0.016,0.252,0),0.033)*0.77);
    // Cabin rescue ring, mounts and the two short lashings above each fender.
    float hoop=length(vec2(v.z+0.53,v.y-0.377))-0.078;
    d=min(d,length(vec2(hoop,a.x-0.307))-0.019);
    d=min(d,sdBox(vec3(a.x-0.297,v.y-0.422,v.z+0.53),vec3(0.015,0.012,0.059)));
    d=min(d,sdBox(vec3(a.x-beam+0.031,v.y-top-0.063,fender),vec3(0.006,0.064,0.005))*0.72);
    return d*0.96;
}

// Project each patch onto the route traversed by the stern. Crests expand with age.
vec2 ferryWake(vec2 p,float width){
    float phase=phaseNow();
    vec2 a=ferryPosition(phase)-1.05*heading(phase);
    float nearest=1e4, ageAtPoint=0.0;
    for(int j=0;j<13;j++){
        float age=float(j);
        float past=phase-0.072*(age+1.0);
        vec2 b=ferryPosition(past)-1.05*heading(past);
        vec2 e=b-a;
        float f=clamp(dot(p-a,e)/max(0.00001,dot(e,e)),0.0,1.0);
        float t=age+f;
        float d=length(p-a-f*e);
        if(d<nearest){nearest=d;ageAtPoint=t;}
        a=b;
    }
    float trail=ageAtPoint;
    float swell=nearest-0.262-0.119*trail;
    float falloff=exp(-0.165*trail)*(1.0-smoothstep(9.0,13.0,trail));
    float crest=stripe(swell,0.043+0.012*trail,0.071+width);
    float wash=stripe(nearest,0.092+0.02*trail,width+0.106);
    float foam=(crest+wash*0.65)*falloff;
    float ripple=falloff*exp(-3.6*abs(swell))*max(0.0,sin(32.0*swell));
    vec2 q=ferryLocal(p);
    float aft=1.0-smoothstep(-1.11,-0.89,q.y);
    foam*=aft;
    ripple*=aft;
    float margin=abs(q.x)-beamAt(clamp(q.y,-1.14,1.14))+0.062;
    float bow=stripe(margin-0.07,0.06,width+0.065)*stripe(q.y,1.08,width+0.12);
    float spray=stripe(abs(q.x)-0.398+q.y*0.31,0.042,width+0.081)*stripe(q.y-0.25,0.85,0.24);
    return vec2(max(foam,bow*(0.17+0.81*smoothstep(0.1,0.96,q.y)))+0.76*spray,ripple+0.6*bow);
}

// Wharf parcels. Two narrow, independently seeded merchant houses on the east
// bank face the sawtooth sheds and twin boiler stacks of the old power station.
vec2 houseProfile(vec2 cell,float lot){
    vec2 seed=hash22(cell+vec2(lot*29.0,32.0));
    return vec2(1.46+floor(seed.x*6.0)*0.263,1.02+0.27*seed.y);
}
vec2 wharf(vec3 q,vec2 cell){
    vec2 best=vec2(1e3,8.0);
    if(cell.x>2.0){
        for(int j=0;j<2;j++){
            float lot=float(j)-0.5;
            vec2 plan=houseProfile(cell,lot);
            float h=plan.x,w=plan.y;
            vec3 a=q-vec3(0,0,lot*1.39);
            float edge=abs(a.z);
            float wall=sdBox(a-vec3(0,0.5*h,0),vec3(w,0.5*h,0.673));
            float gable=(a.y-h-0.59+0.88*edge)*0.75;
            float attic=max(gable,sdBox(a-vec3(0,h,0),vec3(w,0.61,0.673)));
            float tiles=max(abs(gable)-0.032,sdBox(a-vec3(0,h,0),vec3(w+0.057,0.65,0.693)));
            float chimney=sdBox(a-vec3(0.43,h+0.47,0.31),vec3(0.098,0.41,0.084));
            chimney=min(chimney,sdBox(a-vec3(0.43,h+0.83,0.31),vec3(0.118,0.03,0.102)));
            float d=min(min(wall,attic),chimney);
            float column=abs(mod(a.z+0.167,0.334)-0.167);
            d=min(d,max(edge-0.676,sdBox(vec3(a.x+w,a.y-h*0.5,column),vec3(0.032,h*0.5,0.024))));
            float ledge=sdBox(a-vec3(-w,h-0.04,0),vec3(0.064,0.041,0.69));
            d=min(d,ledge);
            float canopy=max(abs(a.y-0.732-0.31*(a.x+w))-0.022,sdBox(a-vec3(-w-0.077,0.70,0),vec3(0.106,0.09,0.573)))*0.93;
            if(d<best.x)best=vec2(d,8.0);
            if(tiles<best.x)best=vec2(tiles,9.0);
            if(canopy<best.x)best=vec2(canopy,10.0);
        }
    }else{
        float h=1.42+0.32*hash12(cell+13.0);
        float bay=mod(q.z+0.44,0.88)-0.44;
        float shed=sdBox(q-vec3(0,h*0.5,0),vec3(1.145,h*0.5,1.32));
        // Equal eave heights across the cell boundary keep the repeated slope continuous.
        float ramp=bay-0.44*(2.6-0.39)/(2.6+0.39);
        float ridge=0.374+min(0.39*ramp,-2.6*ramp);
        float roof=max(sdBox(q-vec3(0,h,0),vec3(1.21,0.48,1.32)),(q.y-h-ridge)*0.355);
        float fin=max(abs(q.z)-1.34,sdBox(vec3(q.x-1.15,q.y-h*0.5,bay),vec3(0.087,h*0.5,0.055)));
        float lintel=sdBox(q-vec3(0,h-0.014,0),vec3(1.225,0.035,1.349));
        float ledge=sdBox(q-vec3(0,0.742,0),vec3(1.205,0.033,1.349));
        best=vec2(min(min(lintel,ledge),min(shed,min(roof,fin))),11.0);
        if(cell.y==1.0){
            float stack=max(length(vec2(q.x+0.43,abs(q.z)-0.68))-0.169+q.y*0.014,q.y-4.68);
            float rim=length(vec2(q.x+0.43,abs(q.z)-0.68))-0.193+q.y*0.014;
            stack=min(stack,max(rim,abs(q.y-4.61)-0.041));
            stack=min(stack,max(rim+0.011,abs(mod(q.y+0.214,0.48)-0.24)-0.015));
            stack=max(stack,q.y-4.68);
            if(stack<best.x)best=vec2(stack*0.99,12.0);
        }
    }
    return best;
}
vec2 map(vec3 p) {
    vec2 id=domRepeatId(p.xz,vec2(PARCEL));
    vec2 local=p.xz-id*PARCEL;
    vec2 res=vec2(p.y,0.0);
    // Continuous embankments, viaduct and commuter service span parcel boundaries.
    float bank=min(1.5*PARCEL-abs(p.x-RIVER),p.z+13.5*PARCEL);
    float quay=max(bank,p.y-0.28);
    if(quay<res.x) res=vec2(quay,2.0);
    // A steel through arch on twin abutments. Both ribs sit outside the loading gauge.
    vec2 rail=p.yz-vec2(1.42,TRACK);
    float viaduct=sdBox(rail,vec2(0.117,0.354));
    float span=abs(p.x-RIVER);
    float pier=sdRoundBox(vec3(span-5.02,p.y-0.66,rail.y),vec3(0.28,0.64,0.36),0.04);
    float plinth=sdBox(vec3(span-5.02,p.y-0.19,rail.y),vec3(0.38,0.19,0.45));
    float capstone=sdBox(vec3(span-5.02,p.y-1.23,rail.y),vec3(0.39,0.08,0.46));
    float bridge=min(min(viaduct,pier),min(plinth,capstone));
    float lip=sdBox(vec2(abs(rail.x)-0.095,rail.y),vec2(0.022,0.389));
    float flange=sdBox(vec3(mod(p.x-RIVER+0.24,0.48)-0.24,rail.x,rail.y),vec3(0.026,0.116,0.387));
    bridge=min(bridge,min(lip,flange));
    // Cutwater and weathered masonry courses below the rail bearings.
    float nose=sdRoundBox(vec3(span-5.02,p.y-0.351,abs(rail.y)-0.317),vec3(0.212,0.32,0.117),0.063);
    bridge=min(bridge,nose);
    float stringer=sdBox(vec3(span-5.02,p.y-0.774,rail.y),vec3(0.349,0.026,0.43));
    bridge=min(bridge,stringer);
    // Lamps along the towpath, with a recessed stone coping.
    float quayX=span-5.52;
    float lampZ=mod(p.z+0.75,1.5)-0.75;
    if(max(abs(quayX)-0.14,p.y-0.97)<res.x){
        float post=sdBox(vec3(quayX,p.y-0.57,lampZ),vec3(0.011,0.29,0.011));
        post=min(post,sdBox(vec3(quayX,p.y-0.346,lampZ),vec3(0.026,0.071,0.026)));
        post=min(post,sdBox(vec3(quayX,p.y-0.916,lampZ),vec3(0.058,0.014,0.058)));
        post=min(post,sdBox(vec3(quayX,p.y-0.94,lampZ),vec3(0.029,0.02,0.029)));
        post=min(post,sdBox(vec3(quayX,p.y-0.866,lampZ),vec3(0.047,0.054,0.047)));
        float fence=sdBox(vec2(quayX+0.087,abs(p.y-0.407)-0.046),vec2(0.009,0.008));
        fence=min(fence,sdBox(vec3(quayX+0.087,p.y-0.364,mod(lampZ+0.125,0.25)-0.125),vec3(0.011,0.097,0.011)));
        post=max(min(post,fence),-45.75-p.z);
        if(post<res.x)res=vec2(post,7.0);
    }
    // Separate walkers follow the towpaths with a small vertical stride.
    if(max(abs(span-5.65)-0.084,p.y-0.586)<res.x){
        float laneSign=sign(p.x-RIVER);
        float run=p.z-laneSign*0.198*iTime;
        float stepId=floor(run/3.72+0.5);
        float walk=run-stepId*3.72;
        float phase=10.0*iTime+stepId*12.0;
        vec3 w=vec3(span-5.65,p.y-0.28,walk);
        w.y-=0.004*cos(2.0*phase);
        float person=sdCapsule(w,vec3(0,0.112,0),vec3(0,0.195,0),0.039);
        person=min(person,length(w-vec3(0,0.252,0.01*laneSign))-0.029);
        float stride=0.051*sin(phase);
        person=min(person,sdCapsule(w,vec3(0.016,0.106,0),vec3(0.016,0.011,stride),0.014));
        person=min(person,sdCapsule(w,vec3(-0.016,0.106,0),vec3(-0.016,0.011,-stride),0.014));
        person=max(person,-44.0-p.z);
        if(person<res.x)res=vec2(person,13.0);
    }
    if(bridge<res.x) res=vec2(bridge,3.0);
    if(max(span-5.3,abs(rail.y)-0.41)<res.x){
        float rib=abs(rail.y)-0.312;
        float crown=3.44-0.078*span*span;
        float arch=max(span-5.03,sdBox(vec2(rib,(p.y-crown)*0.78),vec2(0.05,0.056)));
        float u=span-0.48*floor(span/0.48+0.5);
        float hanger=max(max(p.y-crown,1.49-p.y)*0.78,sdBox(vec2(u,rib),vec2(0.014)));
        // A Warren web between the compression chords, with plates at the panel points.
        float chord=max(span-4.98,sdBox(vec2(rib,(p.y-crown-0.245)*0.77),vec2(0.046,0.027)));
        float diagonal=abs((p.y-crown)-abs(u)*1.02)*0.48-0.014;
        float web=max(max(span-4.98,abs(rib)-0.021),diagonal);
        float plate=max(span-4.98,sdBox(vec3(u,p.y-crown,rib),vec3(0.059,0.097,0.057)))*0.66;
        float steel=min(min(arch,max(span-4.88,hanger)),min(chord,min(plate,web)));
        float shoe=sdBox(vec3(span-4.934,p.y-1.627,rib),vec3(0.155,0.118,0.079));
        steel=min(steel,shoe);
        // Crossheads transfer load between ribs, high enough for the rolling stock.
        float beam=sdBox(vec3(u,p.y-crown,rail.y),vec3(0.025,0.038,0.311))*0.68;
        steel=min(steel,max(beam,span-3.85));
        float tie=sdBox(vec3(u,p.y-1.48,rib),vec3(0.041,0.092,0.072));
        steel=min(steel,max(tie,span-4.85));
        if(steel<res.x) res=vec2(steel,6.0);
    }
    // Older, lower stone crossing upriver.
    vec2 farRail=p.yz-vec2(1.14,TRACK-8.0*PARCEL);
    float tunnel=length(vec2(mod(p.x+1.8,3.6)-1.8,p.y)*vec2(0.6,1.0));
    float old=max(max(0.87-tunnel,farRail.x-0.12),abs(farRail.y)-0.32);
    if(old<res.x)res=vec2(old,3.0);
    vec3 car=p-vec3(trainX(),1.76,TRACK);
    car.x-=clamp(floor(car.x/1.34+0.5),-2.0,2.0)*1.34;
    float train=sdRoundBox(car,vec3(0.59,0.119,0.142),0.065);
    train=min(train,sdBox(car+vec3(0,0.19,0),vec3(0.52,0.038,0.143)));
    train=min(train,sdBox(car-vec3(0,0.185,0),vec3(0.36,0.031,0.132)));
    if(train<res.x) res=vec2(train,4.0);
    vec3 v=vesselFrame(p);
    if(max(max(abs(v.x)-0.45,abs(v.z)-1.24),p.y-1.03)<res.x){
        float boat=launch(v);
        if(boat<res.x) res=vec2(boat,5.0);
    }
    for(int z=-1;z<=1;z++) for(int x=-1;x<=1;x++) {
        vec2 cell=id+vec2(float(x),float(z));
        if(cell.y> -13.5 && abs(cell.x-2.0)<1.5) continue;
        vec3 q=p-vec3(cell.x*PARCEL,0.0,cell.y*PARCEL);
        if(max(abs(q.x),abs(q.z))-1.49>res.x) continue;
        if((cell.x==4.0 || cell.x==0.0) && cell.y>=0.0){
            vec2 dock=wharf(q,cell);
            if(dock.x<res.x)res=dock;
            continue;
        }
        vec4 b=cityProfile(cell);
        float h=shoulder(b);
        float s=setback(b);
        // Rounded curtain walls, square brick stacks and offset service cores.
        float radius=b.w<0.5?0.26:0.026;
        float body=sdRoundBox(q-vec3(0,h*0.5,0),vec3(b.y,h*0.5,b.z)-radius,radius);
        float footprint=sdBox(q.xz,b.yz*s-radius)-radius;
        float upper=max(footprint,max(q.y-b.x,h-0.23-q.y));
        float podium=sdBox(q-vec3(0,0.52,0),vec3(b.y+0.1,0.52,b.z+0.1));
        float d=min(podium,min(body,upper));
        if(b.w>0.5) d=min(d,sdBox(q-vec3(0,b.x+0.17,0),vec3(b.y*0.45,0.17,b.z*0.5)));
        if(b.w>0.5 && b.w<1.5){
            d=min(d,sdBox(q-vec3(-0.54*b.y,0.5*b.x,0.23*b.z),vec3(0.27*b.y,0.5*b.x+0.43,0.36*b.z)));
        }
        if(b.w<0.5) d=min(d,sdBox(q-vec3(0.17,b.x,0.1),vec3(b.y*0.45,0.12,b.z*0.52)));
        if(landmark(cell)){
            // Limestone wings, tapering lantern and needle.
            d=min(d,sdBox(q-vec3(0,14,0),vec3(0.86,2.05,1.14)));
            d=min(d,sdBox(q-vec3(0,16,0),vec3(0.64,1.12,1.06)));
            d=min(d,sdBox(q-vec3(0,18.42,0),vec3(0.41,0.63,0.41)));
            d=min(d,sdBox(q-vec3(0,19,0),vec3(0.22,0.42,0.22)));
        }
        if(b.x>3.2 && !landmark(cell)){
            vec3 plant=q-vec3(-0.26*b.y,b.x+0.093,0.0);
            plant.z=abs(plant.z)-0.41*b.z;
            d=min(d,sdBox(plant,vec3(0.218,0.112,0.154)));
            if(b.w<0.5){
                float floorY=mod(q.y+0.25,0.5)-0.25;
                float slab=max(sdBox(q.xz,b.yz-0.26)-0.296,abs(floorY)-0.019);
                d=min(d,max(slab,max(q.y-b.x,1.1-q.y)));
            }
        }
        if(b.w>1.5 && b.x>5.0) d=min(d,sdCapsule(q,vec3(0,b.x,0),vec3(0,b.x+(landmark(cell)?2.64:1.1),0),0.035));
        if(d<res.x)res=vec2(d,1.0);
    }
    res.x=min(res.x,1.5*PARCEL-max(abs(local.x),abs(local.y)));
    return res;
}

vec3 citySky(vec3 rd) {
    float h=max(rd.y,0.0);
    float r=length(rd-CITY_SUN);
    vec3 c=mix(vec3(1.48,0.46,0.16),vec3(0.004,0.049,0.114),smoothstep(-0.086,0.37,h));
    c+=vec3(6.1,1.84,0.35)*exp(-6.6*r);
    vec2 plane=rd.xz/(0.09+h);
    // High streaks and a lower broken cloud deck with backlit edges.
    vec2 drift=plane*vec2(1.47,3.1)+vec2(0.009*iTime,0.0);
    float cirrus=fbm(drift*vec2(1.3,3.9)+vec2(0.016*iTime,3.6),5);
    drift+=vec2(cirrus*0.175,fbm(drift*0.73,4)*0.66);
    float cloud=fbm(drift,6)+0.22*fbm(drift*vec2(3.0,5.0),4);
    float veil=smoothstep(-0.146,0.156,cloud)*smoothstep(0.025,0.22,h);
    float rim=exp(-abs(cloud+0.058)*13.0);
    vec3 shade=mix(vec3(0.013,0.029,0.062),vec3(0.16,0.097,0.098),exp(-max(0.0,cloud)*8.0));
    shade+=vec3(0.87,0.14,0.033)*exp(-4.0*r);
    shade+=vec3(2.32,0.71,0.185)*rim*exp(-3.87*r);
    c+=max(0.0,cirrus+0.027)*vec3(0.69,0.29,0.17)*smoothstep(0.11,0.3,h);
    c=mix(c,shade,veil);
    c+=vec3(27,11,2.3)*(1.0-smoothstep(0.022,0.025,r))*(1.0-veil);
    return c;
}



// Same material evaluation for direct and water-reflected rays.
vec3 district(vec3 ro,vec3 rd,vec3 hit,float blur,out float windows){
    windows=0.0;
#if DEBUG_MODE == 5
    if(hit.x<0.0)return vec3(0.0);
#else
    if(hit.x<0.0)return citySky(rd);
#endif
    vec3 p=ro+rd*hit.x;
    vec3 n=calcNormal(p,max(0.001,hit.x*0.00015));
    vec2 id=domRepeatId(p.xz,vec2(PARCEL));
    vec4 b=cityProfile(id);
    vec2 q=p.xz-id*PARCEL;
    float variation=hash12(id+31.0);
    float px=2.0*(hit.x+blur)/(iResolution.y*FOCAL);
    float fp=px/max(abs(dot(n,rd)),0.12);
    vec3 albedo=mix(vec3(0.055,0.10,0.16),vec3(0.26,0.23,0.21),variation);
    vec3 emission=vec3(0);
    vec3 gold=vec3(1.0,0.39,0.09);
    float rough=0.48;
    if(hit.y==1.0 && n.y<0.6) {
        bool hero=landmark(id);
        float u=abs(n.x)>abs(n.z)?q.y:q.x;
        float y=p.y;
        bool office=b.w<0.5 && b.x>4.0;
        float pitch=hero?0.148:mix(0.093,0.165,variation);
        float floors=b.x<4.0?4.8:6.0;
        vec2 grid=vec2(u/pitch,y*floors-0.5);
        vec2 foot=vec2(fp/pitch,px*floors);
        vec2 fill=office?vec2(0.92,0.82):vec2(0.56,0.62);
        if(hero)fill=vec2(0.64,0.75);
        windows=facadeWindowMask(grid,fill,foot);
        float fascia=facadeWindowMask(grid,vec2(1.0,0.88),foot);
        vec2 room=floor(grid+0.5);
        float floorId=hash13(vec3(id+51.0,room.y));
        float suite=hash13(vec3(floor(room.x/3.0),room.y,variation*89.0));
        float blind=hash13(vec3(room,variation*131.0));
        float keep=1.0-smoothstep(0.4,1.55,max(foot.x,foot.y));
        float lit=smoothstep(0.61,0.85,suite*0.43+floorId*0.22+blind*0.35+0.13*variation);
        float lamp=mix(0.118,lit*(0.12+1.35*suite*suite),keep);
        vec3 light=mix(gold,vec3(0.59,0.83,1.0),smoothstep(0.61,0.85,floorId+variation*0.14));
        float shade=smoothstep(-0.36,0.09,grid.y-room.y+blind*0.48);
        float activeFloor=smoothstep(-0.051,0.14,sin(iTime*0.19+suite*48.0)+0.91);
        emission=light*lamp*windows*mix(0.71,0.28+shade*activeFloor,keep);
        emission+=light*windows*0.09*step(0.84,floorId)*activeFloor;
        // Recess, spandrel panel, bronze mullions and slightly bowed insulated glass.
        float reveal=facadeWindowMask(grid,fill+0.17,foot);
        albedo*=0.31+0.69*fascia;
        albedo*=0.84+0.24*valueNoise(vec2(u*4.0,y*0.56)+id*76.0);
        albedo=mix(albedo,vec3(0.008,0.02,0.033),reveal);
        float grazing=1.0-clamp(dot(-rd,n),0.0,1.0);
        vec3 reflected=reflect(rd,n);
        reflected.y+=(blind-0.5)*0.018*keep;
        float viewSky=smoothstep(0.4,10.0,y+reflected.y*9.0);
        vec3 env=citySky(reflected);
        float skyline=4.0+3.0*valueNoise(floor(vec2(u*4.0,id.x+id.y*11.0)));
        float visible=smoothstep(-0.5,0.6,y+reflected.y*12.0-skyline);
        emission+=windows*viewSky*(0.034+0.43*pow(grazing,3.0))*env*(0.09+0.91*visible);
        rough=mix(rough,0.19,windows);
        float ledge=stripe(y-b.x+0.06,0.034,px)+stripe(y-shoulder(b)+0.06,0.034,px);
        if(hero){
            float flutes=facadeWindowMask(grid+vec2(0.5,0),vec2(0.24,1),foot);
            albedo+=vec3(0.42,0.31,0.18)*flutes;
            emission+=gold*(flutes*0.74*smoothstep(11.0,17.0,y)+ledge*1.45);
            if(y>18.0) {
                windows=0.0;
                emission=gold*(0.36+3.8*flutes)*stripe(y-18.67,0.74,px);
            } else {
                float fins=stripe(abs(u)-0.94,0.034,fp)+stripe(abs(u)-0.56,0.026,fp);
                emission+=gold*fins*(0.22+1.1*smoothstep(12.0,17.5,y));
            }
        } else {
            if(y>b.x-0.08){
                windows=0.0;
                emission=vec3(1.8,0.012,0.004)*smoothstep(0.98,1.08,y-b.x);
            }
            if(variation>0.76)emission+=ledge*gold*0.35;
        }
        float shop=stripe(y-0.66,0.17,px);
        float tenant=hash13(vec3(id,floor(3.2*u+0.5)));
        vec3 signColor=mix(gold,vec3(0.28,0.75,0.98),step(0.78,variation));
        emission=mix(emission,signColor*(0.016+tenant*tenant*0.68)*facadeWindowMask(grid*vec2(0.45,1),vec2(0.88,1),foot*vec2(0.45,1)),shop);
        emission+=signColor*stripe(y-0.91,0.025,px)*0.47*step(0.43,tenant);
    } else if(hit.y==1.0){
        float edge=max(abs(q.x)/b.y,abs(q.y)/b.z);
        albedo*=0.46+0.48*stripe(edge-0.95,0.032,fp);
        albedo*=0.76+0.24*filteredStripes(p.x*5.0,fp*5.0);
    } else if(hit.y==2.0){
        albedo=vec3(0.045,0.05,0.06);
        vec2 streets=abs(domRepeat(p.xz,vec2(PARCEL)));
        float marking=stripe(streets.x-PARCEL*0.5,0.025,fp)*filteredStripes(p.z*1.3,fp*1.3);
        albedo=mix(albedo,vec3(0.42,0.32,0.13),marking);
        float lane=abs(p.x-RIVER)-5.52;
        float station=mod(p.z+0.75,1.5)-0.75;
        float pool=exp(-6.3*length(vec2(lane,station)))*smoothstep(-46.0,-45.0,p.z);
        pool*=mix(0.21,1.0,smoothstep(0.01,0.31,p.y));
        float foot=abs(mod(p.z-sign(p.x-RIVER)*0.198*iTime+1.86,3.72)-1.86);
        pool*=0.15+0.85*smoothstep(0.0,0.126,length(vec2(lane-0.13,foot)));
        emission=gold*pool*0.74;
        float seam=facadeWindowMask(vec2(p.z*2.4,p.y*11.0),vec2(0.96,0.85),vec2(fp*2.4,px*11.0));
        albedo*=0.44+0.56*seam;
        albedo*=0.7+0.45*valueNoise(vec2(5.0*p.z,2.0*p.y));
        albedo*=0.52+0.48*smoothstep(0.03,0.17,p.y);
    } else if(hit.y==7.0){
        albedo=vec3(0.055);
        emission=gold*stripe(p.y-0.86,0.039,px)*9.0;
    } else if(hit.y==3.0){
        albedo=vec3(0.075,0.09,0.115);
        float girder=stripe(p.y-1.42,0.113,px);
        float panel=facadeWindowMask(vec2(p.x/0.48,0),vec2(0.86,1),vec2(fp/0.48,px));
        albedo*=1.0-0.78*panel*girder;
        float joint=mod(p.x-RIVER+0.24,0.48)-0.24;
        emission=gold*stripe(p.y-1.35,0.012,px)*0.43;
        emission+=vec3(4.3,1.62,0.21)*exp(-55.0*length(vec2(joint,p.y-1.42)));
        albedo*=0.8+0.26*fbm(vec2(p.x*9.0,p.y*2.0),4);
        albedo*=0.35+0.65*smoothstep(0.0,0.4,p.y);
        float course=facadeWindowMask(vec2(p.x*3.4,p.y*9.0),vec2(0.93,0.84),vec2(px*3.4,px*9.0));
        albedo*=0.5+0.5*course;
        emission+=gold*0.13*exp(-5.8*abs(p.y-1.14))*stripe(abs(p.x-RIVER)-5.03,0.31,px);
        emission+=gold*0.051*(0.45+0.43*sin(42.0*p.y+2.0*iTime+fbm(p.xz*14.0,3)*6.0))*exp(-3.6*p.y);
    } else if(hit.y==6.0){
        albedo=vec3(0.24,0.071,0.025);
        rough=0.31;
        float cap=p.y-(3.44-0.078*(p.x-RIVER)*(p.x-RIVER));
        float flange=stripe(abs(cap)-0.055,0.016,px);
        albedo*=0.45+0.87*flange;
        float ox=fbm(vec2(p.x*6.0,p.y*21.0),3);
        albedo*=0.91+0.56*ox;
        emission=gold*(stripe(cap-0.052,0.01,px)*0.28+stripe(cap-0.264,0.011,px)*0.31);
        emission+=gold*exp(-9.0*abs(cap))*0.029;
    } else if(hit.y==4.0){
        albedo=vec3(0.62,0.54,0.42);
        float x=p.x-trainX();
        windows=facadeWindowMask(vec2(x/0.1675,0),vec2(0.77,1),vec2(fp/0.1675,px))*stripe(p.y-1.79,0.076,px);
        float coach=mod(x+0.67,1.34)-0.67;
        float doors=stripe(abs(coach)-0.435,0.095,fp);
        float band=stripe(p.y-1.785,0.096,px);
        albedo*=1.0-0.85*max(band,doors);
        albedo=mix(albedo,vec3(0.72,0.06,0.018),stripe(p.y-1.64,0.031,px));
        float curtain=hash12(vec2(floor(x/0.1675+0.5),6.0));
        windows*=1.0-0.83*doors;
        emission=vec3(2.9,1.68,0.71)*windows*(0.25+curtain)*stripe(n.y,0.5,0.15);
        emission+=vec3(6,4.2,2)*stripe(x-3.313,0.025,fp)*stripe(p.y-1.72,0.028,px);
    }
    else if(hit.y==5.0){
        vec3 v=vesselFrame(p);
        float x=abs(v.x), y=v.y, z=v.z;
        float cap=sheer(z);
        float side=x-beamAt(z);
        float line=stripe(y-cap+0.037,0.012,px);
        vec3 ivory=vec3(0.86,0.743,0.571);
        vec3 teak=vec3(0.24,0.069,0.021);
        albedo=mix(vec3(0.008,0.021,0.03),ivory,line);
        rough=0.21;
        if(y>cap-0.012){
            albedo=teak*(0.66+0.34*filteredStripes(v.x*21.0,fp*21.0));
            if(y>0.30 && abs(z)<0.808 && x<0.30)albedo=ivory;
            if(y>0.431 && y<0.586 && x<0.27 && abs(z)<0.76){
                float u=abs(z+0.127)<0.606 && x>0.256?z:v.x;
                windows=facadeWindowMask(vec2(u*5.6,0),vec2(0.86,1),vec2(fp*5.6,px));
                float seat=stripe(y-0.45,0.042,px)*stripe(abs(u)-0.25,0.085,px);
                float light=0.11+0.81*hash12(vec2(floor(u*5.6+0.5),18.0));
                float head=length(vec2(u-0.225,y-0.534));
                float profile=1.0-smoothstep(0.021,0.021+px,head);
                profile=max(profile,stripe(u-0.213,0.033,px)*stripe(y-0.474,0.04,px));
                seat=max(seat,profile);
                albedo=mix(teak,vec3(0.007,0.012,0.019),windows);
                emission=windows*(gold*light*(1.0-seat)*smoothstep(0.43,0.61,y)+0.011*citySky(reflect(rd,n)));
            }
            if(y>0.63)albedo=mix(teak,ivory,step(0.681,y));
            if(y>0.636 && x>0.245){
                vec3 nav=v.x>0.0?vec3(0.004,1.46,0.08):vec3(2.41,0.006,0.0);
                emission=nav*stripe(y-0.65,0.009,px);
                albedo=vec3(0.054);
            }
            if(y>0.905)emission=vec3(6.0,4.3,2.8);
            if(side> -0.05 && y>cap+0.014 && y<cap+0.15) albedo=ivory;
        }
        if(side> -0.016 && y<0.282 && abs(z)<0.73)albedo=vec3(0.025);
        if(y<cap-0.022 && side<0.01){
            float ripple=fbm(vec2(4.0*z,37.0*y)+iTime*0.53,3);
            emission+=vec3(0.17,0.089,0.038)*exp(-abs(y-0.086+ripple*0.033)*59.0);
        }
        if(y>0.271 && y<0.434 && abs(z)<0.78 && x<0.294){
            float porthole=length(vec2(mod(z+0.101,0.202)-0.101,y-0.349));
            albedo*=smoothstep(0.026,0.04,porthole);
            emission+=gold*stripe(porthole-0.031,0.005,px)*0.31;
        }
        if(x>0.285 && length(vec2(z+0.53,y-0.377))<0.101 && x<0.33){
            albedo=min(abs(y-0.377),abs(z+0.53))<0.017?ivory:vec3(0.94,0.048,0.004);
            emission=0.18*albedo;
        }
        float brightwork=stripe(y-cap,0.009,px)+stripe(y-cap-0.127,0.009,px);
        if(abs(z)>0.8 || side> -0.057)emission+=vec3(0.42,0.23,0.087)*brightwork;
        if(y>0.61 && y<0.68 && z<0.0)albedo*=0.64+0.36*filteredStripes(v.x*22.0,fp*22.0);
        emission+=vec3(0.003,0.007,0.013)*smoothstep(0.0,0.17,y);
    }
    if(hit.y==8.0 || hit.y==11.0){
        bool mill=hit.y==11.0;
        float lot=q.y>0.0?0.5:-0.5;
        float h=mill?1.42+0.32*hash12(id+13.0):houseProfile(id,lot).x;
        float seed=hash12(id+vec2(lot*61.0,17.0));
        float u=abs(n.x)>abs(n.z)?q.y-(mill?0.0:lot*1.39):q.x;
        float y=p.y;
        // Offset brick courses, runoff beneath the coping and dressed stone sills.
        vec2 course=vec2(u*9.0,y*18.0);
        course.x+=0.5*mod(floor(course.y),2.0);
        float brick=facadeWindowMask(course-0.5,vec2(0.92,0.84),vec2(fp*9.0,px*18.0));
        float stain=fbm(vec2(u*6.0,y*0.87)+id*12.6,4);
        vec3 clay=mix(vec3(0.18,0.049,0.026),vec3(0.52,0.29,0.13),seed);
        if(seed>0.73 && !mill)clay=vec3(0.54,0.48,0.37);
        albedo=mix(vec3(0.23,0.17,0.128),clay*(0.68+0.44*hash12(floor(course))),brick);
        albedo*=clamp(0.87+stain*0.45,0.42,1.2);
        float bay=mill?0.88:0.334;
        vec2 grid=vec2(u/bay-0.5,(y-0.78)/(mill?0.64:0.263)-0.5);
        vec2 cell=floor(grid+0.5);
        vec2 ft=vec2(fp/bay,px/(mill?0.64:0.263));
        vec2 xy=grid-cell;
        float arch=mill?length(vec2(xy.x,max(xy.y,0.0)*1.32)):length(vec2(xy.x,max(xy.y-0.14,0.0)*1.66));
        float gate=(1.0-smoothstep(h-0.07,h,y))*smoothstep(0.76,0.8,y);
        float rim=facadeWindowMask(grid,mill?vec2(0.78,0.84):vec2(0.67,0.76),ft)*gate;
        rim*=1.0-smoothstep(0.32,0.39+ft.x,arch);
        float bar=facadeWindowMask(grid*(mill?vec2(7,5):vec2(2,2))+0.5,vec2(0.87,0.88),ft*(mill?vec2(7,5):vec2(2,2)));
        windows=rim*bar;
        if(mill){
            float grime=hash12(floor(vec2(7,5)*grid)+id*11.0);
            windows*=0.24+0.76*grime;
        }
        float suite=hash12(cell+id*19.0+floor(seed*41.0));
        float shade=smoothstep(-0.25,0.1,xy.y+suite*0.61);
        float sconces=exp(-10.0*length(xy-vec2(0.15,0.19)));
        vec3 lamp=mill?vec3(0.44,0.81,0.89):vec3(1.0,0.43,0.12);
        emission=lamp*windows*(0.002+smoothstep(0.57,0.86,suite)*(0.33*shade+5.4*sconces));
        albedo=mix(albedo,vec3(0.015,0.02,0.019),rim);
        albedo+=stripe(xy.y+0.4,0.043,ft.y)*gate*vec3(0.16,0.12,0.081);
        if(mill){
            float bulb=exp(-21.0*length(xy-vec2(0.03,0.166)));
            emission+=gold*windows*(6.1*bulb+0.21*exp(-3.0*abs(xy.x)));
            float frame=stripe(xy.x,0.014,ft.x)+stripe(xy.y,0.014,ft.y);
            emission*=1.0-0.82*min(frame,1.0);
        }
        if(y<0.746){
            vec2 store=vec2(u*4.0,(y-0.5)*2.44);
            float shop=facadeWindowMask(store,vec2(0.87,0.81),vec2(fp*4.0,px*2.44));
            float shelf=facadeWindowMask(vec2(store.x*2.0,store.y*3.0),vec2(0.84,0.77),vec2(fp*8.0,px*7.32));
            float goods=hash12(floor(store*vec2(2,3)+0.5)+id*31.0);
            windows=shop;
            emission=mix(gold,lamp,seed)*shop*(0.016+goods*goods*shelf*(0.27+seed)+1.7*stripe(y-0.627,0.012,px))*smoothstep(0.09,0.8,hash12(id*17.0+floor(u*2.0)));
            albedo*=0.11+0.29*(1.0-shop);
        }
        if(y>h && !mill){
            windows=stripe(abs(u),0.107,fp)*stripe(y-h-0.179,0.113,px)*step(abs(q.x),1.32);
            emission=lamp*windows*seed*facadeWindowMask(vec2(u*7.1,y*7.1)+0.5,vec2(0.86,0.89),vec2(fp,px)*7.1);
            if(abs(u)>0.131)emission=vec3(0.0);
        }
        if(mill && y>h){
            windows=0.0;
            albedo=vec3(0.049,0.105,0.109);
            float skylight=facadeWindowMask(vec2(q.x*5.0,0),vec2(0.86,1),vec2(fp*5.0,px));
            emission=vec3(0.12,0.185,0.19)*smoothstep(0.67,0.89,n.z)*skylight*(0.23+0.77*hash12(vec2(floor(q.x*5.0+0.5),id.y)));
            albedo*=0.42+0.58*skylight;
        }
        emission+=windows*vec3(0.046,0.067,0.097)*(1.0-abs(dot(n,rd)));
        rough=0.78-0.51*windows;
    }else if(hit.y==9.0){
        float rib=facadeWindowMask(vec2(q.x*9.0,0),vec2(0.93,1),vec2(9.0*fp,1));
        albedo=vec3(0.071,0.106,0.13)*(1.0-0.54*rib);
        rough=0.35;
    }else if(hit.y==10.0){
        albedo=mix(vec3(0.31,0.023,0.009),vec3(0.61,0.52,0.36),filteredStripes(q.y*9.0,fp*9.0));
        emission=gold*0.05;
    }else if(hit.y==12.0){
        albedo=vec3(0.32,0.083,0.042)*(0.4+0.6*facadeWindowMask(vec2(0,p.y*3.1),vec2(1,0.91),vec2(fp,px*3.1)));
        albedo*=1.0-0.92*smoothstep(4.2,4.68,p.y);
        emission=vec3(1.2,0.07,0.01)*smoothstep(4.63,4.68,p.y);
    }
    if(hit.y==13.0){
        albedo=p.y>0.508?vec3(0.33,0.16,0.081):vec3(0.023,0.039,0.049);
        emission=gold*0.061*exp(-5.0*abs(mod(p.z+0.75,1.5)-0.75));
    }
    float ao=calcAO(p,n,0.18);
    float shadow=softShadow(p+n*0.015,CITY_SUN,0.02,20.0,10.0);
    vec3 col=shadePBR(n,-rd,CITY_SUN,albedo,rough,0.15)*vec3(3.7,1.21,0.31)*shadow;
    col+=albedo*hemisphereLight(n,vec3(0.33,0.47,0.68),vec3(0.027,0.049,0.078))*ao;
    col+=emission;
#if DEBUG_MODE == 2
    return n*0.5+0.5;
#elif DEBUG_MODE == 3
    return hash33(vec3(id,0.0));
#elif DEBUG_MODE == 5
    return vec3(windows);
#endif
    float haze=heightFog(ro,rd,hit.x,0.037,0.044);
    vec3 fog=mix(vec3(0.039,0.089,0.162)+vec3(0.48,0.107,0.021)*exp(-9.0*length(rd-CITY_SUN)),citySky(normalize(vec3(rd.x,0.053,rd.z))),smoothstep(25.0,115.0,hit.x));
    return mix(col,fog,haze*haze*0.98);
}

vec3 renderCity(vec2 coord){
    vec2 uv=(2.0*coord-iResolution.xy)/iResolution.y;
    float glide=sin(0.115*(iTime-4.0));
    vec3 ro=vec3(4.43+0.68*glide,1.32,14.36-0.31*glide);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(6.91,3.58,0),0.0),uv,FOCAL);
    vec3 hit=raymarch(ro,rd,0.05,110.0,0.95);
#if DEBUG_MODE == 4
    return debugHeat(hit.z/256.0);
#endif
    float windows;
#if DEBUG_MODE == 0
    if(hit.y==0.0){
        vec3 p=ro-rd*ro.y/rd.y;
        vec2 wave=p.xz*vec2(1.0,4.1);
        float width=2.0*hit.x/(iResolution.y*FOCAL*max(-rd.y,0.05));
        float ripples=fbm(wave-vec2(0.24,0.68)*iTime,3)/(1.0+width*1.5);
        vec2 wake=ferryWake(p.xz,width);
        float crossWave=fbm(p.xz*vec2(3.4,1.6)+vec2(iTime*0.56,0.0),3);
        float capillary=fbm(p.xz*vec2(3.2,15.9)-vec2(0.29,1.3)*iTime,3)/(1.0+width*11.0);
        float chop=1.0/(1.0+width*2.7);
        float slope=0.16*ripples+(0.052*crossWave+0.055*capillary)*chop+0.107*wake.y;
        vec3 r=reflect(rd,normalize(vec3(0.04*crossWave*chop+0.04*wake.y,1.0,slope)));
        p.y=0.015;
        vec3 mirror=raymarch(p,r,0.025,90.0,0.95);
        float fresnel=0.035+0.88*pow(1.0-abs(rd.y),5.0);
        vec3 water=district(p,r,mirror,hit.x,windows)*vec3(0.84,0.93,1.0)*fresnel;
        // Limit very narrow reflected highlights when the footprint spans many ripples.
        float variance=smoothstep(0.05,0.65,width);
        water/=1.0+variance*water*0.42;
        float bankDistance=5.4-abs(p.x-RIVER);
        water*=1.0-0.39*stripe(p.z-TRACK-0.48,0.46,1.04);
        water*=0.38+0.62*smoothstep(0.0,0.51,bankDistance);
        float mist=smoothstep(20.0,76.0,hit.x);
        // Dark displacement shadow beneath the counter. Transverse waves break the sky reflection.
        vec2 hullUV=ferryLocal(p.xz);
        float shadowDistance=sdBox(hullUV,vec2(0.245,1.025))-0.07;
        water*=0.29+0.71*smoothstep(0.0,0.28,shadowDistance);
        float froth=fbm(p.xz*21.0+vec2(0.0,iTime),4);
        vec3 facet=normalize(vec3(0.059*crossWave,1.0,slope));
        float shine=exp(-58.0*length(reflect(rd,facet)-CITY_SUN))*chop;
        water+=vec3(4.0,1.57,0.28)*shine*smoothstep(0.21,0.89,bankDistance);
        water=mix(water,vec3(0.49,0.62,0.66),clamp(wake.x*(0.35+1.23*froth),0.0,0.92));
        return mix(vec3(0.004,0.018,0.036)+water,vec3(0.71,0.32,0.11),mist*0.76);
    }
#endif
    vec3 col=district(ro,rd,hit,0.0,windows);
#if DEBUG_MODE == 0
    // Each stack emits a wind-sheared steam column. Integrate only in front
    // of the first opaque hit, preserving occlusion by the near skyline.
    if(rd.z< -0.05 && rd.y>0.12){
        for(int k=0;k<2;k++){
            float t=(PARCEL+(float(k)*2.0-1.0)*0.68-ro.z)/rd.z;
            vec3 plume=ro+t*rd;
            float rise=plume.y-4.675;
            if(rise>0.0 && rise<4.5 && (hit.x<0.0 || t<hit.x)){
                float drift=plume.x+0.43+0.43*rise+0.17*rise*rise;
                float spread=0.12+0.33*rise;
                vec2 v=vec2(drift,rise-iTime*0.62+float(k)*3.6);
                float density=fbm(v*vec2(1.8,1.37),4);
                float u=drift/spread+0.86*density;
                float steam=exp(-1.37*u*u-0.69*rise)*smoothstep(0.0,0.22,rise);
                col=mix(col,vec3(0.27,0.21,0.213),steam*clamp(0.33+density,0.0,0.76));
            }
        }
    }
    vec3 beacon=vec3(0,20.64,CENTER.y*PARCEL)-ro;
    float d=length(rd-normalize(beacon));
    col+=vec3(6,0.035,0.006)*exp(-d*245.0)*pow(max(0.0,cos(iTime*4.6)),6.0);
    // Forward scatter and veiling flare around the solar disk.
    col+=vec3(0.83,0.223,0.033)*exp(-10.1*length(rd-CITY_SUN));
    // Lens scatter from near quay fixtures, clipped when an opaque object intervenes.
    for(int j=0;j<2;j++){
        float bankX=RIVER+(j==0?-5.52:5.52);
        float t=(bankX-ro.x)/(abs(rd.x)<0.001?0.001:rd.x);
        vec3 delta=vec3(bankX,0.862,1.5*floor((ro.z+t*rd.z)/1.5+0.5))-ro;
        float along=dot(delta,rd);
        float offset=length(delta-rd*along);
        if(t>0.0 && along>0.0 && (hit.x<0.0 || hit.x>along-0.13))
            col+=vec3(0.49,0.17,0.039)*exp(-offset*13.5)/(1.0+along*0.12);
    }
    col*=max(0.0,1.0-0.113*dot(uv,uv));
#endif
    return col;
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec3 col=vec3(0.0);
    for(int i=0;i<AA;i++) {
        vec3 sampleColor=renderCity(fragCoord+(AA>1?aaOffset(i):vec2(0.0)));
#if DEBUG_MODE == 0
        sampleColor=tonemapAgX(sampleColor*0.94);
#endif
        col+=sampleColor/float(AA);
    }
#if DEBUG_MODE == 0
    col=linearToSrgb(pow(max(col,vec3(0.0)),vec3(1.25,1.19,1.16)))+ditherTPDF(fragCoord,iFrame);
#endif
    fragColor=vec4(col,1.0);
}
