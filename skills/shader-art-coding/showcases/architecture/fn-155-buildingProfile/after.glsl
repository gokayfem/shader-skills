// L'ultima luce — a boat's-eye view under the last light on the lagoon.
// @render time=1.2
const float span=4.15;
const vec3 flame=vec3(1.0,0.32,0.054);
const vec3 stone=vec3(0.94,0.78,0.61);
const vec3 mist=vec3(0.86,0.348,0.165);
const float bridgeZ=22.0;
float below(float x,float w){return 1.0-smoothstep(-w,w,x);}
float stripe(float x){return abs(fract(x+0.5)-0.5);}
float rect(vec2 p,vec2 s){vec2 q=abs(p)-s;return max(q.x,q.y);}
float grain(vec2 p){
    return 0.48*valueNoise(p)+0.29*valueNoise(2.17*p)+0.15*valueNoise(5.43*p)+0.08*valueNoise(13.3*p);
}
float masonry(vec2 p,float w){
    p*=vec2(3.5,7);
    p.x+=0.5*mod(floor(p.y),2.0);
    vec2 e=abs(fract(p)-0.5);
    return 0.7+0.4*hash12(p)-0.33*below(min(0.49-e.x,0.48-e.y),w*6.0);
}

vec3 elevation(vec2 p,float width,float H,vec2 id,bool side,float w,float grazing){
    vec2 st=p+id*12.5;
    float r=hash12(id+37.0);
    vec3 paint=mix(vec3(0.95,0.52,0.18),vec3(0.62,0.103,0.042),r);
    if(r<0.29)paint=vec3(0.86,0.76,0.58);
    float patina=grain(st*4.0);
    float runoff=grain(st*vec2(20.0,1.3));
    float weather=0.42+0.72*patina+0.32*runoff;
    vec3 brick=vec3(0.48,0.21,0.12)*masonry(p*1.8,w);
    vec3 wall=mix(brick,paint,smoothstep(0.28,0.34,patina+0.22*min(0.0,p.y-1.28)));
    float edge=width-abs(p.x);
    float crown=H-p.y;
    float rows=floor(H-0.1);
    float cols=floor(width*2.48);
    if(r>0.65)cols+=1.0;
    vec2 count=vec2(cols,rows);
    vec2 grid=vec2((p.x/width*0.5+0.5)*cols,(p.y-0.25)/(H-0.38)*rows);
    vec2 cell=floor(grid);
    vec2 q=fract(grid)-0.5;
    vec2 key=cell+id*17.0+float(side)*84.0;
    float win=hash12(key);
    float a=w*1.15;
    float portal=float(cell.y==0.0 && mod(cols,2.0)>0.5 && cell.x==floor(cols*0.5));
    q.y+=portal*0.08;
    float radius=0.19+0.16*portal;
    float d=max(length(vec2(q.x,max(0.0,q.y-0.127)*1.31))-radius,-q.y-0.285-portal*0.33);
    if(r<0.36 && portal<0.5)d=rect(q,vec2(radius,0.28));
    float dx=abs(q.x);
    float belt=stripe(grid.y);
    if(p.y<0.25 || crown<0.13)d=1.0;
    vec3 trim=stone*(0.78+0.22*masonry(p,w));
    wall*=1.0-0.55*below(belt-0.064,a);
    wall=mix(wall,trim,below(belt-0.022,a));
    wall=mix(wall,trim,below(edge-0.106,w));
    wall*=1.0-0.58*below(d-0.08,a);
    wall=mix(wall,trim*(0.84+0.25*below(d-0.05,a)),below(d-0.066,a));
    // Pair of louvred shutters and their cast shadows
    if(r>0.36 && portal==0.0 && cell.y>=0.0 && cell.y<rows){
        float sh=rect(vec2(dx-0.35,q.y+0.04),vec2(0.085,0.266));
        wall*=1.0-0.6*below(sh-0.034,a);
        vec3 slat=vec3(0.023,0.093,0.079)*(0.72+0.42*win+0.32*sin(q.y*142.0)*below(a-0.018,0.012));
        wall=mix(wall,slat,below(sh,a));
    }
    float inner=max(d+0.034+grazing*0.029,q.y-0.29);
    float bars=min(dx,stripe((q.y+0.075)*5.0)*0.2);
    float openPane=smoothstep(0.009-a,0.019+a,bars);
    vec3 pane=mix(vec3(0.009,0.017,0.021),vec3(0.108,0.17,0.22),openPane*(0.5+q.y)*win);
    wall=mix(wall,vec3(0.026,0.018,0.015),below(d,a));
    wall=mix(wall,pane,below(inner,a));
    float lit=smoothstep(0.57,0.62,win);
    float curtain=0.55+0.45*smoothstep(-0.55,0.1,-q.y)+0.12*cos(38.0*q.x+win*5.0);
    vec3 lamp=flame*lit*(0.7+4.0*hash12(key+7.0))*curtain;
    vec3 glow=lamp*(below(inner,a)*(0.07+0.93*openPane)+0.045*exp(-7.0*max(d,0.0)));
    // Wrought-iron Juliet balconies on the piano nobile
    if(cell.y==1.0 && r>0.22){
        float rail=max(dx-0.36,abs(q.y+0.21)-0.11);
        float fret=min(stripe(q.x*11.0)*0.091,abs(abs(q.y+0.21)-0.103));
        float iron=below(max(rail,fret-0.012),a);
        wall=mix(wall,vec3(0.018,0.027,0.025),iron);
        glow*=1.0-iron;
    }
    float sill=rect(q+vec2(0,0.321),vec2(0.308,0.035));
    wall*=1.0-0.67*below(sill-0.045,a);
    wall=mix(wall,trim,below(sill,a)*(1.0-portal));
    // Damp courses at the tide line and dentils below the eaves
    if(p.y<0.28){
        wall=vec3(0.42,0.35,0.26)*masonry(p,w);
        glow=vec3(0);
    }
    if(crown<0.14){
        wall=trim*(0.37+0.31*below(stripe(p.x*7.0)-0.24,w*7.0)+0.38*below(crown-0.05,w));
        glow=vec3(0);
    }
    float ao=(0.08+0.92*smoothstep(0.0,0.65,p.y+0.2*runoff-0.12))*(0.44+0.56*smoothstep(0.1,0.34,crown));
    vec3 irradiance=vec3(0.112,0.17,0.258)*(0.24+0.65*p.y/H);
    if(side)irradiance*=0.36+0.6*smoothstep(0.0,1.18,edge);
    if(id.x>0.0 && !side)irradiance+=vec3(1.47,0.47,0.134)*smoothstep(2.4,2.51,p.y+0.36*p.x+2.8*(r-0.5));
    return wall*weather*ao*irradiance+glow;
}

vec3 heavens(vec3 rd){
    vec2 uv=rd.xy/rd.z;
    float h=max(0.0,uv.y);
    float cloud=grain(uv*vec2(5,12)+vec2(13,6)+grain(uv*4.0)*0.52);
    vec3 sky=mix(mist*1.7,vec3(0.013,0.046,0.136),smoothstep(0.015,0.365,h));
    sky=mix(sky,sky*0.54+mist*0.13*below(cloud-0.57,0.08),smoothstep(0.32,0.73,cloud));
    float sun=length(uv-vec2(-0.065,0.146));
    return sky+mist*(0.015/(0.007+sun*sun)+12.0*below(sun-0.031,0.001));
}

// The arch is cut through a deep stone slab. Solve its underside separately.
float arch(float x){return 2.03-0.117*x*x;}
vec3 canal(vec3 ro,vec3 rd,float path){
    float nearT=125.0;
    vec4 profile=vec4(0);
    vec2 parcel=vec2(0);
    vec3 local=vec3(0);
    float bank=rd.x>0.0?1.0:-1.0;
    vec3 inv=1.0/vec3(bank*max(abs(rd.x),0.00001),max(abs(rd.y),0.00001),rd.z);
    int kind=0;
    bool side=false;
    for(int i=0;i<23;i++){
        vec2 id=vec2(bank,float(i));
        vec4 b=buildingProfile(id,vec2(3.3,6.5),vec2(1.65,2.01));
        vec3 center=vec3(bank*7.0,0.0,span*float(i)+3.0);
        vec3 delta=center-ro;
        vec3 extent=vec3(b.y,b.x,b.z);
        vec3 t=delta*inv-extent*abs(inv);
        vec3 f=delta*inv+extent*abs(inv);
        float tn=max(t.x,t.z);
        if(tn>0.0 && tn<nearT && tn<min(f.x,f.z) && ro.y+tn*rd.y<b.x && ro.y+tn*rd.y>=0.0){
            side=t.z>t.x;
            local=rd*tn-delta;
            nearT=tn; profile=b; parcel=id; kind=1;
        }
        // Gable silhouette, extended eave and paired chimney stacks.
        if(t.z>nearT+0.3)break;
        vec2 tr=t.xz-abs(inv.xz)*0.11;
        float top=max(tr.x,tr.y);
        vec3 point=rd*top-delta;
        float pitch=0.055+0.117*b.w;
        if(top<nearT && top>0.0 && top<min(f.x+abs(inv.x)*0.11,f.z+inv.z*0.11)
           && point.y>b.x-0.083 && point.y<b.x+0.05+pitch*(b.z-abs(point.z)+0.11)){
            nearT=top; local=point; profile=b; parcel=id; kind=2;
        }
        float stack=(delta.x-bank*(b.y-0.35))*inv.x;
        vec3 cp=rd*stack-delta;
        float ch=cp.y-b.x;
        if(stack>0.0 && stack<nearT && abs(abs(cp.z)-1.08)<(ch>0.74?0.15:0.088) && ch>0.0 && ch<0.86 && b.w>0.5){
            nearT=stack; local=cp; profile=b; parcel=id; kind=3;
        }
    }
    vec3 c=heavens(rd);
    float w=max(0.0008,nearT/iResolution.y);
    if(kind==1)c=elevation(side?local.xy:local.zy,side?profile.y:profile.z,profile.x,parcel,side,w,side?abs(rd.x):rd.z);
    if(kind==2){
        float h=local.y-profile.x;
        c=vec3(0.055,0.016,0.009)*(0.7+0.5*grain(local.zy*16.0)+0.18*cos(local.z*52.0));
        if(h<0.0)c=vec3(0.026,0.013,0.009);
    }
    if(kind==3)c=vec3(0.14,0.061,0.032)*masonry(local.zy,w);
    // The canal bends behind a distant row of warehouses.
    float endT=(64.0-ro.z)*inv.z;
    vec2 farP=ro.xy+rd.xy*endT;
    vec2 farId=vec2(floor(farP.x/3.8+0.5),28.0);
    vec4 farB=buildingProfile(farId,vec2(2.6,5.1),vec2(1.74,1.92));
    if(endT>0.0 && endT<nearT && farP.y>=0.0 && farP.y<farB.x){
        nearT=endT;
        c=vec3(0.12,0.081,0.064)+flame*0.25*below(stripe(farP.x*1.3)-0.16,0.07)*below(stripe(farP.y)-0.23,0.09);
    }
    // A distant brick campanile
    float bell=(46.0-ro.z)*inv.z;
    vec2 b=ro.xy+rd.xy*bell-vec2(3.85,0);
    if(bell>0.0 && bell<nearT && b.y>=0.0){
        float x=abs(b.x);
        if(x<1.05 && b.y<9.2){
            c=mix(vec3(0.35,0.091,0.048),stone*0.45,float(b.y>7.23));
            if(b.y>7.45 && b.y<8.7 && stripe(b.x*1.67)<0.31)c*=0.09;
            c*=0.33+0.33*smoothstep(0.7,0.8,b.x);
            nearT=bell;
        }
        if((x<1.26 && abs(b.y-9.2)<0.16)||(b.y>9.2 && x<(12.7-b.y)*0.34)){
            c=vec3(0.025,0.066,0.062);nearT=bell;
        }
    }
    if(bell>0.0 && bell<nearT && abs(b.x)<0.042 && abs(b.y-12.8)<0.46){
        nearT=bell;
        c=vec3(0.106,0.073,0.051);
    }
    float front=(bridgeZ-ro.z)*inv.z;
    float back=front+2.25*inv.z;
    vec2 q=ro.xy+rd.xy*front;
    vec2 endQ=ro.xy+rd.xy*back;
    float deck=2.56-0.055*q.x*q.x;
    float under=q.y-arch(q.x);
    if(front>0.0 && front<nearT && q.y>0.0){
        float h=q.y-deck;
        float col=stripe(q.x*3.7);
        if(under>=0.0 && (h<0.0 || (h<0.42 && (col<0.15 || h>0.325)))){
            nearT=front;
            float r=under/sqrt(1.0+0.055*q.x*q.x);
            c=vec3(0.132,0.108,0.088)*masonry(q,front/iResolution.y);
            if(r<0.29)c=stone*(0.16+0.06*hash12(vec2(floor(q.x*4.0),0)))*smoothstep(0.0,0.055,r);
            if(h> -0.07)c=stone*(h>0.38?0.64:0.22);
        }else if(under<0.0 && endQ.y>arch(endQ.x)){
            nearT=front;
            c=vec3(0.028,0.015,0.011)*(0.4+0.55*grain(q*6.0));
        }
    }
    // Twin cast-iron bridge lanterns. The light pools stay attached to the arch.
    if(front>0.0 && front<=nearT && rd.y>=0.0){
        vec2 lamp=vec2(abs(q.x)-2.84,q.y-3.19);
        float shade=abs(lamp.x)-(0.124+0.18*lamp.y);
        if((abs(lamp.x)<0.026 && lamp.y> -0.85 && lamp.y<0.26)
           ||(shade<0.0 && abs(lamp.y)<0.151)
           ||(abs(lamp.x)<0.168 && lamp.y>0.14 && lamp.y<0.23-abs(lamp.x)*0.48)){
            nearT=front;
            c=vec3(0.019,0.012,0.009);
            if(shade< -0.021 && abs(lamp.y)<0.123)c=flame*12.0;
        }
        c+=flame*(0.21*exp(-3.6*length(lamp))+1.5*exp(-12.0*length(lamp)));
    }
    // Continuous stone landing under the discontinuous house fronts
    float landing=(bank*4.94-ro.x)*inv.x;
    vec3 foot=ro+rd*landing;
    if(landing>0.0 && landing<nearT && foot.y>=0.0 && foot.y<0.29){
        nearT=landing;
        c=vec3(0.072,0.073,0.065)*masonry(foot.zy*vec2(0.55,1),0.008);
        c*=0.18+0.82*smoothstep(0.0,0.21,foot.y+0.07*grain(foot.zy*17.0));
        if(foot.y>0.228)c*=2.3;
        c*=0.36+0.64*smoothstep(0.0,2.5,abs(foot.z-bridgeZ-1.1));
    }
    if(rd.y<0.0){
        float topT=(0.29-ro.y)/rd.y;
        vec3 slab=ro+rd*topT;
        if(topT>0.0 && topT<nearT && abs(slab.x)>4.94 && abs(slab.x)<6.0){
            nearT=topT;
            c=vec3(0.117,0.093,0.074)*masonry(slab.xz,0.008);
        }
    }
    float contact=1.0;
    // Mooring piles, cut on the ray-facing meridian of each cylinder
    for(int i=0;i<10;i++){
        float n=float(i/2);
        float s=i%2==0?1.0:-1.0;
        vec2 center=vec2(s*(3.67+0.51*mod(n,2.0)+0.19*cos(3.8*n+s)),5.23+3.21*n+(s<0.0?4.4:0.0)+0.49*sin(4.36*n+s));
        if(path>0.0)contact=min(contact,0.23+0.77*smoothstep(0.11,0.48,length((center-ro.xz)*vec2(1,0.65))));
        vec2 dir=normalize(rd.xz);
        vec2 offset=center-ro.xz;
        float x=dot(offset,vec2(-dir.y,dir.x));
        float z=dot(offset,dir);
        float shaft=(z-sqrt(max(0.0,0.135*0.135-x*x)))/length(rd.xz);
        if(abs(x)>0.161 || shaft<0.0 || shaft>nearT)continue;
        float y=ro.y+shaft*rd.y;
        float H=2.12-0.62*mod(n,2.0)+0.25*sin(n*4.0);
        float h=y-H;
        float rad=0.128;
        if(h> -0.17)rad=0.147+0.012*cos(h*92.0);
        if(h>0.0)rad=0.05+0.09*exp(-250.0*(h-0.115)*(h-0.115))-0.16*h;
        if(y<0.0 || h>0.284 || abs(x)>rad)continue;
        nearT=shaft;
        float u=x/rad;
        float nz=sqrt(max(0.0,1.0-u*u));
        float theta=asin(clamp(u,-1.0,1.0));
        vec2 wood=vec2(theta,y);
        float age=grain(wood*vec2(15,2));
        float helix=below(stripe(y*1.41-theta*0.16)-0.228,0.012);
        vec3 woodCol=mix(vec3(0.69,0.56,0.39),vec3(0.43,0.023,0.013),helix);
        if(mod(n,2.0)>0.5)woodCol=vec3(0.164,0.093,0.048);
        woodCol=mix(vec3(0.064,0.041,0.028),woodCol,smoothstep(0.17,0.42,y+0.18*age));
        float rim=pow(max(0.0,s*u),5.0);
        c=woodCol*(0.4+age)*(vec3(0.08,0.138,0.2)*(0.62+nz)+mist*rim*2.4);
        if(h> -0.17 || abs(y-0.47)<0.034){
            float curve=0.75+0.23*cos(92.0*h);
            c=vec3(0.53,0.232,0.041)*curve*(0.19+rim*3.0+2.4*exp(-90.0*(u-0.57*s)*(u-0.57*s)));
        }
        // Tide stains, gilded edge and light reflected up from the canal
        c*=smoothstep(-0.03,0.22,y);
        c+=flame*(0.018*pow(nz,4.0)+0.28*pow(max(0.0,s*u),17.0))*smoothstep(0.0,0.36,y);
    }

    if(nearT>124.0 && rd.y<0.0)return vec3(-1);
    float distanceFog=nearT+path;
    if(nearT<124.0)c=mix(c,mist,1.0-exp(-0.00019*distanceFog*distanceFog));
    return c*contact;
}

vec2 ripples(vec2 p,float t,float footprint){
    vec2 slope=vec2(0);
    vec2 k=vec2(1.8,5.9);
    float amp=0.029;
    for(int i=0;i<8;i++){
        float f=float(i);
        slope+=amp*(1.0-smoothstep(1.55,5.4,footprint*length(k)))*normalize(k)*sin(dot(p,k)+t*(1.0+floor(f*0.57))+4.0*grain(p*0.87+f));
        k=mat2(-0.91,0.415,0.415,0.91)*k*1.49;
        k.x+=2.38;
        amp*=0.86;
    }
    return slope;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float t=6.2831853*fract(iTime/3.0);
    vec3 sum=vec3(0);
    for(int j=0;j<9;j++){
        vec2 uv=(2.0*(fragCoord+(vec2(j%3,j/3)-1.0)/3.0)-iResolution.xy)/iResolution.y;
        vec3 ro=vec3(-0.48+0.06*cos(t),1.12+0.034*sin(t),0);
        vec3 rd=normalize(vec3(uv.x+0.37,uv.y+0.238,1.88-uv.x*0.197-uv.y*0.126));
        float dist=ro.y/max(-rd.y,0.0001);
        vec3 water=ro+rd*min(dist,110.0);
        water.y=0.0;
        vec3 c=canal(ro,rd,0.0);
        if(c.r<0.0){
            vec2 slope=ripples(water.xz,t,dist*dist/(iResolution.y*ro.y))*smoothstep(0.0,0.11,-rd.y);
            vec3 N=normalize(vec3(slope.x,1,slope.y));
            vec3 ref=reflect(rd,N);
            ref.y=max(0.003,ref.y);
            float F=0.055+0.945*pow(1.0-clamp(-dot(N,rd),0.0,1.0),5.0);
            c=canal(water,ref,dist)*F+vec3(0.002,0.016,0.019)*(1.0-F);
            c*=0.5+0.5*smoothstep(0.0,0.84,4.95-abs(water.x));
        }
        sum+=tonemapAgX(c*1.32*max(0.62,1.0-0.086*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(sum/9.0),1);
}
