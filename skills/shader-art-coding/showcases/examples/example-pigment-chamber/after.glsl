// A warm ceiling panel lights a plaster sphere in a blue and terracotta room.
// @render time=2.0
// @variant DEBUG_MODE=6
#define DEBUG_MODE 0 // 6 direct, left and right bounce contributions
const float BOUNCE=1.0;
const float PANEL_X=0.15;
const vec3 ORB=vec3(-0.23,-0.39,-0.29);
const float RADIUS=0.60;

// A shallow cylindrical cradle. The angle traversed on its lining gives
// both the centre displacement and the no-slip rotation of the cast.
const float TRACK=3.2;
const float TRACK_Y=ORB.y-RADIUS-.01+TRACK;
const float ROLL=RADIUS-.014;
const vec3 LAMP=vec3(19.0,16.8,14.9);
float clearance(vec3 p){return TRACK-length(p.xy-vec2(ORB.x,TRACK_Y));}
float swing(){return .158*sin(1.64*iTime-2.45);}
vec3 bob(){
    float a=swing();
    return vec3(ORB.x,TRACK_Y,ORB.z)+(TRACK-ROLL)*vec3(sin(a),-cos(a),0);
}
mat2 turn(float a){
    return mat2(cos(a),sin(a),-sin(a),cos(a));
}
vec3 localPoint(vec3 q){
    q.xy=turn(swing()*(TRACK-ROLL)/ROLL)*q.xy;
    q.yz=turn(-.84)*q.yz;
    q.xz=turn(-.38)*q.xz;
    return q;
}
bool clearSegment(vec3 a,vec3 b){
    vec3 delta=b-a;
    float t=clamp(dot(bob()-a,delta)/max(dot(delta,delta),1e-7),0.0,1.0);
    return length(a+t*delta-bob())>ROLL-0.002;
}
// Extend the binary segment test to a finite source. Project its two
// half-edges onto the limb normal at the point of closest approach.
float visibility(vec3 p,vec3 b,vec3 u,vec3 v){
    vec3 d=b-p;
    float t=clamp(dot(bob()-p,d)/max(dot(d,d),1e-7),0.0,1.0);
    vec3 q=p+t*d-bob();
    float r=length(q);
    vec2 width=vec2(dot(q,u),dot(q,v))/max(r,0.001);
    float w=0.002+t*length(width);
    if(abs(r-ROLL)>w+.002) return clearSegment(p,b)?1.0:0.0;
    return smoothstep(-w,w,r-ROLL);
}
vec3 panelLight(vec3 p,vec3 n){
    vec3 sum=vec3(0);
    bool self=distance(p,bob())<RADIUS+0.002 && clearance(p)>.0001;
    for(int i=0;i<4;i++){
        vec3 source=vec3(PANEL_X+0.25*(float(i%2)-0.5),1.29,0.04+0.5*(float(i/2)-0.5));
        float vis=self?1.0:visibility(p,source,vec3(.15,0,0),vec3(0,0,.30));
        sum+=vis*diffusePatchWeight(p,n,source,vec3(0,-1,0),0.125);
    }
    return LAMP*sum;
}
vec3 wallPigment(float side){
    return side<0.0 ? vec3(0.82,0.115,0.034) : vec3(0.028,0.37,0.68);
}
vec3 wallBounce(vec3 p,vec3 n,float side){
    vec3 sum=vec3(0);
    vec3 inward=vec3(-side,0,0);
    bool self=distance(p,bob())<RADIUS+0.002 && clearance(p)>.0001;
    for(int j=0;j<4;j++) for(int i=0;i<4;i++){
        vec3 s=vec3(side*1.4,-1.0+(float(i)+0.5)*2.3/4.0,-1.6+(float(j)+0.5)*3.1/4.0);
        // Reduce the visible area of the bottom strip where the tray rises.
        float visibleArea=clamp(.5+clearance(s)/.575,0.0,1.0);
        float weight=diffusePatchWeight(p,n,s,inward,visibleArea*2.3*3.1/16.0);
        float vis=self?1.0:visibility(p,s,vec3(0,.32,0),vec3(0,0,.43));
        sum+=panelLight(s,inward)*weight*vis;
    }
    return wallPigment(side)*sum;
}

// Profile returns inward displacement, cavity occlusion and mineral tint.
// Five petal fields alternate with paired files of spine bases. All
// distances in a plate are measured along the shell in world units.
vec3 profile(vec3 q){
    vec3 u=localPoint(q);
    float az=atan(u.x,u.z+1e-7);
    az+=.013*sin(3.0*az+u.y*11.0)+.008*sin(9.0*az-5.0*u.y);
    float h=max(length(u.xz),1e-7);
    float lat=atan(h,u.y);
    float arc=RADIUS*lat;
    float bell=sin(lat);
    float a=abs(fract(az*(5.0/TAU)+.5)-.5)*TAU*.2;
    float x=a*RADIUS*bell;
    float y=arc+(.009*sin(az*5.0+lat*12.0)+.006*cos(az*4.0-lat*7.0))*bell;
    float width=(.14+.18*exp(-pow(abs(lat-.72)*2.5,2.0)))*RADIUS*bell;
    float path=x-width;
    float lane=smoothstep(-.007,.007,path);
    float ridge=.5+.5*cos(az*10.0);
    float lift=.009*ridge*bell;
    float fade=smoothstep(.075,.20,arc)*smoothstep(.06,.20,PI*RADIUS-arc);
    // Main tubercles with a toroidal socket and a polished crown.
    float row=y/.078+.11*sin(az*5.0)+.24*cos(y*5.0);
    float growth=.86+.14*sin(27.0*y+az*3.0)*sin(11.0*az+9.0*y);
    float v=(fract(row+.5)-.5)*.078;
    float span=.626*RADIUS*bell-width;
    float radius=min(.033,.37*span)*growth;
    float d=length(vec2(path-.56*span,v))/max(.003,radius);
    float knob=1.0-smoothstep(.0,.79,d);
    float rim=1.0-smoothstep(.01,.21,abs(d-.88));
    float socket=1.0-smoothstep(.52,.80,d);
    float depth=radius*(.51*knob+.089*rim-.076*socket);
    float ao=.48*exp(-abs(d-.65)*8.0);
    // The twin pores follow a narrowing leaf, close to the pole.
    float py=fract(y*35.0+.5+.125*sin(az*10.0))-.5;
    float pore=length(vec2(abs(path)-.010*bell,py/35.0));
    float pit=1.0-smoothstep(.002,.008,pore);
    depth+=.0025*exp(-abs(pore-.009)*450.0)-.006*pit;
    float seam=exp(-abs(path)*150.0);
    float polar=1.0-smoothstep(.028,.056,arc);
    // The smaller secondary bosses sit between the principal rows.
    float minor=length(vec2(path-.19*span,abs(v)-.039));
    float bud=1.0-smoothstep(.001,.012,minor);
    // Finer granules grow in staggered files between the spine bases.
    vec2 grid=vec2(path*38.0,y*40.0);
    grid.x+=.5*mod(floor(grid.y),2.0);
    vec2 tile=fract(grid)-.5;
    vec2 jitter=hash22(floor(grid))-.5;
    float radial=length(tile+.25*jitter);
    float seedling=(1.0-smoothstep(.05,.42,radial))*smoothstep(1.04,1.45,d)
                *smoothstep(.021,.042,abs(path))*smoothstep(.012,.03,min(x,span-path));
    depth+=seedling*(.0038+.003*jitter.x);
    ao+=.12*seedling;
    float suture=exp(-abs(abs(v)-.039)*350.0)*lane;
    depth+=.005*bud-.0014*suture;
    float crown=exp(-abs(arc-.064)*94.0);
    float cut=.030-lift-fade*depth+.026*polar-.008*crown;
    // A narrow dressed running surface maintains tangency throughout the roll.
    float land=smoothstep(.095,.19,abs(q.z))+smoothstep(-.11,.04,u.y-.745*q.z);
    cut=mix(RADIUS-ROLL,cut,min(1.0,land));
    ao+=.2*suture;
    return vec3(cut,fade*(ao+.85*pit+.19*seam)+.98*polar,
                .06+.16*lane+.31*seam+.16*ridge+.2*suture);
}
float field(vec3 q){return length(q)-RADIUS+profile(q).x;}
vec3 normalAt(vec3 q){
    vec2 e=vec2(.0011,0);
    return normalize(vec3(field(q+e.xyy)-field(q-e.xyy),
                          field(q+e.yxy)-field(q-e.yxy),
                          field(q+e.yyx)-field(q-e.yyx)));
}
float shellHit(vec3 ro,vec3 rd,float limit){
    vec2 roots=iSphere(ro,rd,bob(),RADIUS);
    if(roots.x<0.0 || roots.x>limit) return limit;
    float t=roots.x;
    for(int i=0;i<144;i++){
        vec3 q=ro+rd*t-bob();
        float d=field(q);
        if(d<.00036) return t;
        t+=.32*d;
        if(t>min(roots.y,limit)) break;
    }
    return limit;
}
// Plaster microstructure follows each plate. Fast-changing detail is
// confined to the shading normal and never enters the intersection loop.
vec3 chalkSurface(vec3 u,inout vec3 n){
    vec3 v=localPoint(vec3(1,0,0)), w=localPoint(vec3(0,1,0));
    vec3 j=localPoint(vec3(0,0,1));
    float m=gradientNoise(u*12.0)+.5*gradientNoise(u*31.0);
    vec3 grit=vec3(gradientNoise(u*92.0),gradientNoise(u*92.0+6.0),gradientNoise(u*92.0+14.0));
    float pit=smoothstep(.32,.51,grit.z+.12*m);
    n=normalize(n+vec3(dot(v,grit),dot(w,grit),dot(j,grit))*(.107+.28*pit));
    return vec3(1.0,.977,.94)+vec3(.12,.22,.34)*m+.11*grit.x-.46*pit;
}
// A handful of broken plaster crumbs beside the running surface.
// Intersect each flattened shard in its own oriented ellipsoid frame.
// Its footprint on the tray also defines the local contact shadow.
void crumbs(vec3 ro,vec3 rd,float floorT,inout float t,out vec3 normal,out float shade){
    shade=1.0;
    normal=vec3(0,1,0);
    vec3 fp=ro+rd*floorT;
    for(int j=0;j<36;j++){
        vec3 seed=hash33(vec3(j,12,23));
        vec3 r=hash33(vec3(7,j,51));
        vec2 pos=j<15?vec2(-.82,.025):vec2(.48,-.17);
        pos+=(seed.xy-.5)*vec2(.63,.34);
        // Keep fragments clear of the entire swept contact patch.
        vec2 gap=vec2(max(0.0,abs(pos.x-ORB.x)-.42),pos.y-ORB.z);
        if(length(gap)<.23) continue;
        float y=TRACK_Y-sqrt(TRACK*TRACK-(pos.x-ORB.x)*(pos.x-ORB.x));
        float scale=.003+.021*pow(seed.z,3.0);
        vec3 size=scale*vec3(1.0,.29+.57*r.z,.54+.39*r.x);
        vec3 c=vec3(pos.x,y+size.y*.39,pos.y);
        mat2 m=turn(6.28*r.y);
        vec3 a=ro-c,b=rd;
        a.xz=m*a.xz;b.xz=m*b.xz;
        vec3 o=a/size, v=b/size;
        float mid=-dot(o,v)/dot(v,v);
        vec3 nearest=o+v*mid;
        float det=1.0-dot(nearest,nearest);
        if(det>0.0){
            float hit=mid-sqrt(det/dot(v,v));
            if(hit>0.0 && hit<t){
                t=hit;
                vec3 u=o+t*v;
                normal=normalize((u+.21*sign(u)*smoothstep(.46,.5,abs(u)))/size);
                normal.xz=transpose(m)*normal.xz;
            }
        }
        vec2 delta=m*(fp.xz-pos-.26*scale*(pos-vec2(PANEL_X,.04)))/size.xz;
        shade*=.18+.82*smoothstep(.59,1.95,length(delta));
    }
}
float tray(vec3 ro,vec3 rd){
    vec2 o=ro.xy-vec2(ORB.x,TRACK_Y);
    float b=dot(o,rd.xy),a=max(1e-8,dot(rd.xy,rd.xy));
    return (sqrt(max(0.0,b*b-a*(dot(o,o)-TRACK*TRACK)))-b)/a;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    const int SAMPLES=12;
    vec2 seed=hash22(fragCoord);
    for(int i=0;i<SAMPLES;i++){
        vec2 off=fract(vec2(5.0,1.0)/float(SAMPLES)*float(i)+seed)-.5;
        vec2 uv=(2.0*(fragCoord+off)-iResolution.xy)/iResolution.y;
        vec3 ro=vec3(-.33,.08,2.52);
        // A short, slightly delayed camera follow keeps both reversals framed.
        float follow=.06*sin(1.64*iTime-2.71);
        mat3 cam=cameraMatrix(ro,vec3(-.17+follow,-.40,-.29),0.0);
        vec3 rd=cameraRay(cam,uv,3.65);
        float phi=2.39996*float(i)+TAU*seed.x;
        vec3 lens=cam*vec3(cos(phi),sin(phi),0)*.028*sqrt((float(i)+.5)/float(SAMPLES));
        rd=normalize(rd*(2.36/dot(rd,cam[2]))-lens);
        ro+=lens;
        float t=(-1.6-ro.z)/rd.z;
        vec3 n=vec3(0,0,1), base=vec3(.093,.116,.128);
        if(abs(rd.x)>1e-6){
            float side=sign(rd.x),wall=(side*1.4-ro.x)/rd.x;
            if(wall<t){t=wall;n=vec3(-side,0,0);base=wallPigment(side);}
        }
        if(rd.y>.0001 && (1.3-ro.y)/rd.y<t){
            t=(1.3-ro.y)/rd.y;n=vec3(0,-1,0);
        }
        float floorT=tray(ro,rd);
        t=min(t,floorT);
        float roomT=t;
        t=shellHit(ro,rd,t);
        float shellT=t;
        vec3 shardN;
        float shade=1.0;
        if(roomT==floorT) crumbs(ro,rd,floorT,t,shardN,shade);
        vec3 p=ro+rd*t;
        float ao=1.0;
        bool onCast=t<roomT && t==shellT;
        vec3 q=p-bob();
        vec3 lightDir=normalize(vec3(PANEL_X,1.29,.04)-p);
        if(onCast){
            vec3 data=profile(q);
            n=normalAt(q);
            vec3 u=localPoint(q);
            vec3 chalk=chalkSurface(u,n);
            base=mix(vec3(.92,.89,.82),vec3(.59,.385,.215),data.z)*chalk;
            ao=max(.035,1.0-data.y);
            // Short-range crevice occlusion samples the actual adjacent plates.
            float recess=0.0;
            for(int k=1;k<=3;k++){
                float dist=.007*float(k);
                recess+=max(0.0,dist-field(q+n*dist))/dist;
            }
            ao*=exp(-.53*recess);
            float gap=clearance(p);
            ao*=smoothstep(-.015,.115,gap);
        }else if(t<shellT){
            n=shardN;
            base=vec3(.79,.74,.66);
            ao=.51+.49*n.y;
        }else if(t==floorT){
            n=normalize(vec3(ORB.x-p.x,TRACK_Y-p.y,0));
            vec2 uvStone=p.xz+vec2(.21*p.z,0);
            vec2 stone=uvStone*vec2(2.5,5.0);
            float warp=gradientNoise(stone)+.21*gradientNoise(stone*4.0);
            float layer=gradientNoise(uvStone*vec2(3,16)+warp);
            vec3 chip=gradientNoiseD(uvStone*vec2(17,54)+warp+layer);
            float flake=gradientNoise(uvStone*135.0);
            float vein=exp(-90.0*abs(warp+.05*chip.x-.19));
            float drift=exp(-6.0*length((p.xz-vec2(-.82,.025))*vec2(.8,1.2)))+
                        exp(-5.0*length(p.xz-vec2(.48,-.17)));
            float powder=smoothstep(.37,.57,flake+.27*chip.x+.33*drift);
            n=normalize(n+vec3(chip.y,0,chip.z)*.043);
            base=vec3(.071,.102,.116)*max(.16,.95+.62*layer+.54*chip.x+.4*flake+.56*vein)+(.047+.34*drift)*powder;
            ao=shade*(1.0-.96*exp(-max(0.0,length(q)-ROLL)*14.0));
            ao*=.16+.84*smoothstep(.0,.23,min(1.4-abs(p.x),p.z+1.6));
        }else{
            float edge=min(1.4-abs(p.x)+abs(n.x),p.z+1.6+n.z);
            ao=.26+.74*smoothstep(0.0,.38,min(edge,clearance(p)));
            float bloom=gradientNoise(p*3.0)+.51*gradientNoise(p*8.0);
            float stain=gradientNoise(p*vec3(22,2,22)+bloom);
            base*=max(.08,.45+.3*bloom+.09*stain+.07*gradientNoise(p*24.0));
        }
        vec3 direct=panelLight(p,n);
#ifdef ROOM_RADIOSITY
        vec3 indirect=gatherRoom(p,n);
#else
        vec3 left=wallBounce(p,n,-1.0),right=wallBounce(p,n,1.0);
        vec3 indirect=left+right;
#endif
        vec3 fill=vec3(.009,.011,.014);
        if(onCast){
            // Screen the lower face of each boss against the shell horizon.
            float horizon=dot(normalize(q),lightDir);
            direct*=smoothstep(-.22,.12,horizon);
            if(horizon>-.22 && horizon<.65){
                float penumbra=1.0;
                for(int k=0;k<8;k++){
                    float d=.004*pow(1.57,float(k));
                    penumbra=min(penumbra,smoothstep(-.19,.19,field(q+.00065*n+d*lightDir)/d));
                }
                direct*=mix(.12+.88*penumbra,1.0,smoothstep(.47,.65,horizon));
            }
            vec3 H=normalize(lightDir-rd);
            direct*=1.0+.3*pow(max(dot(n,H),0.0),28.0);
            fill+=BOUNCE*(1.0-n.y)*vec3(.006,.007,.008);
        }else if(t==floorT){
            fill+=BOUNCE*vec3(.082,.071,.061)*exp(-length(q.xz)*1.4);
        }
        vec3 col=base*(fill+direct+BOUNCE*indirect)*ao;
        col*=1.0-.57*smoothstep(.48,2.2,length(uv));
        if(n.y<-.99 && p.y>1.29 && abs(p.x-PANEL_X)<.25 && abs(p.z-.04)<.5)
            col=LAMP;
#if DEBUG_MODE == 6
#ifdef ROOM_RADIOSITY
        col=4.0*indirect;
#else
        col=vec3(length(direct)*.35,length(left)*2.0,length(right)*2.0);
#endif
#endif
        sum+=tonemapAgX(col*1.7);
    }
    fragColor=vec4(linearToSrgb(sum/float(SAMPLES)),1);
}
