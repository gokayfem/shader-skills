// Last ferry • single-pass study of a working canvas lifering
// @render time=0.4
#define DEBUG_MODE 0 // 2 normals, 3 materials
#define AA 3
#define GOLDEN 1
const vec2 RING=vec2(1.0,0.303);
#if GOLDEN
const vec3 SUN=normalize(vec3(-0.32,0.35,-0.96));
const vec3 LIGHT=vec3(5.8,3.38,1.59);
const float ELEV=0.49;
#else
const vec3 SUN=normalize(vec3(-0.79,0.71,-0.24));
const vec3 LIGHT=vec3(2.32,2.25,2.09);
const float ELEV=0.79;
#endif
float phase;
mat3 pose;
vec3 center;
vec2 drift;
vec3 localPoint(vec3 p){return pose*(p-center);}
float az(vec3 p){return atan(p.z,p.x+1e-7);}
// Three long wave trains. The same heights drive the water and float equilibrium.
float sea(vec2 x){
    return 0.087*sin(dot(x,vec2(1.24,1.76))-phase)
          +0.044*sin(dot(x,vec2(-2.48,1.37))-phase+1.7)
          +0.021*sin(dot(x,vec2(3.74,4.92))-2.0*phase+1.3);
}
void floatRing(){
    center=vec3(0.064*cos(phase),0.0,0.074*cos(phase-0.35));
    // Least-squares tangent plane at eight buoyancy stations.
    vec3 moment=vec3(0);
    for(int i=0;i<8;i++){
        float a=float(i)*TAU/8.0;
        vec2 s=vec2(cos(a),sin(a));
        moment+=vec3(1.0,2.0*s)*sea(center.xz+RING.x*s)/8.0;
    }
    // Quasi-static buoyancy. Correct the plane for the circular segment area
    // submerged at each station. Fit mean displacement and both roll moments.
    const float loadFraction=0.32;
    moment.x+=0.087;
    for(int j=0;j<3;j++){
        vec3 residual=vec3(0);
        for(int i=0;i<8;i++){
            float a=float(i)*TAU/8.0;
            vec2 s=vec2(cos(a),sin(a));
            float y=sea(center.xz+RING.x*s)-dot(moment,vec3(1.0,s));
            float u=clamp(y/RING.y,-1.0,1.0);
            float immersed=0.5+2.0*(asin(u)+u*sqrt(max(0.0,1.0-u*u)))/TAU;
            residual+=vec3(1.0,2.0*s)*(immersed-loadFraction)/8.0;
        }
        moment+=residual*(TAU*RING.y/4.0);
    }
    center.y=moment.x;
    vec3 y=normalize(vec3(-moment.y/RING.x,1,-moment.z/RING.x));
    float yaw=0.32+0.047*sin(phase+0.44);
    vec3 z=normalize(cross(vec3(cos(yaw),0,-sin(yaw)),y));
    pose=transpose(mat3(cross(y,z),y,z));
}
float band(float a){return abs(mod(a+TAU/8.0,TAU/4.0)-TAU/8.0);}
vec2 lineCenter(float a){
    float bow=0.5-0.5*cos(4.0*a);
    float lag=sin(phase-2.0*a);
    return vec2(RING.x+RING.y+0.05+bow*(0.173+0.029*lag),
                0.034-bow*(0.164+0.047*sin(phase+3.0*a)));
}
float hem(float a){return 0.004*sin(13.0*a)+0.002*sin(37.0*a);}
float seamAngle(float a,float h){
    return band(a+0.006*sin(3.0*h+4.0*a)+0.0023*sin(11.0*h-5.0*a));
}
float bevel(vec2 d,float r){
    return length(max(d,0.0))+min(max(d.x,d.y),0.0)-r;
}
vec2 map(vec3 p){
    vec3 q=localPoint(p);
    float d=sdTorus(q,RING);
    if(d>0.45) return vec2(d-0.31,1);
    float a=az(q);
    vec2 sec=vec2(length(q.xz),q.y);
    vec2 c=sec-vec2(RING.x,0);
    float h=atan(c.y,c.x+1e-7);
    float b=seamAngle(a,h);
    float piping=length(vec2(d,q.y-hem(a)-0.075))-0.009;
    vec2 hit=piping<d?vec2(piping,5):vec2(d,1);
    // Turned-over edges on the broad canvas patches.
    float strip=bevel(vec2(d-0.011,(b-0.18)*sec.x),0.006);
    if(strip<hit.x) hit=vec2(strip,2);
    vec2 r=sec-lineCenter(a);
    float radius=length(r);
    if(radius<0.13){
        // Three helically laid yarn bundles. max with envelope bounds marching cost.
        float twist=3.0*atan(r.y,r.x+1e-7)+159.0*a;
        float cord=max(radius-0.043,0.61*(radius-0.038-0.0048*cos(twist)));
        if(cord<hit.x) hit=vec2(cord,3);
    }else if(radius-0.043<hit.x) hit=vec2(radius-0.043,3);
    // A webbing sling wraps both shell and cord. Fillet the saddle.
    float strap=d-0.019;
    float lug=radius-0.046;
    float k=max(0.078-abs(strap-lug),0.0);
    strap=min(strap,lug)-k*k/0.312;
    float edge=band(a+0.003*sin(h*4.0+a)) - 0.057;
    float loop=bevel(vec2(strap,edge*sec.x),0.006);
    if(loop<hit.x) hit=vec2(loop,4);
    // Domed fastener and washer pressed into each sling.
    vec2 pin=vec2((h-0.72)*RING.y,band(a)*sec.x);
    float stud=min(bevel(vec2(length(pin)-0.032,d-0.029),0.003),
                   length(vec2(length(pin),d-0.022))-0.025);
    if(stud<hit.x) hit=vec2(stud,6);
    return hit;
}
vec3 normalAt(vec3 p) {
    vec2 e=vec2(0.00045,0.0);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,
        map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
}
float sunlight(vec3 p) {
    float t=0.006, s=1.0;
    for(int i=0;i<36;i++){
        float d=map(p+t*SUN).x;
        s=min(s,8.0*d/t);
        t+=max(0.004,0.47*d);
        if(s<0.001||t>2.65) break;
    }
    return smoothstep(0.0,1.0,s);
}
vec2 traceRing(vec3 ro,vec3 rd,float limit) {
    float t=0.0;
    for(int i=0;i<110;i++){
        vec2 h=map(ro+t*rd);
        if(h.x<0.00032) return vec2(t,h.y);
        t+=0.86*h.x;
        if(t>limit) break;
    }
    return vec2(limit,0);
}
// Choppy ripples. Cross modulate phase to break straight wave fronts.
float waterHeight(vec2 x){
    float base=sea(x);
    float w=base;
    vec2 k=vec2(6.5,8.5);
    float amp=0.012;
    vec2 warped=x+vec2(0.62,-0.32)*base;
    for(int i=0;i<6;i++){
        float f=float(i);
        float a=dot(k,warped)-phase*(2.0+floor(f*0.75))+f*f;
        w+=amp*(sin(a)+0.52*cos(dot(k.yx*vec2(-0.88,1.23),warped)-phase*(3.0+f)));
        k=mat2(1.26,0.76,-0.76,1.26)*k;
        amp*=0.47;
    }
    // Signed distance to the moving hull drives a lifted meniscus and decaying wake.
    vec3 q=localPoint(vec3(x.x,w,x.y));
    float d=max(0.0,sdTorus(q,RING));
    float pressure=clamp((q.y+0.087)*6.0,-0.8,0.8);
    float wake=sin(d*33.0-3.0*phase+sin(az(q)*5.0));
    return w+0.014*exp(-48.0*d)+(0.006+0.005*pressure)*wake*exp(-3.6*d);
}
float waterHit(vec3 ro,vec3 rd){
    float lo=(ro.y-0.24)/(-rd.y),hi=(ro.y+0.24)/(-rd.y);
    // Front-to-back bracket, then bisect the first crossing.
    for(int i=1;i<=9;i++){
        float t=(ro.y-0.24+0.48*float(i)/9.0)/(-rd.y);
        vec3 p=ro+t*rd;
        if(p.y<waterHeight(p.xz)){hi=t;break;}
        lo=t;
    }
    for(int i=0;i<8;i++){
        float t=(lo+hi)*0.5;
        vec3 p=ro+t*rd;
        if(p.y>waterHeight(p.xz))lo=t;else hi=t;
    }
    return (lo+hi)*0.5;
}
vec3 waterNormal(vec2 x){
    vec2 e=vec2(0.004,0);
    vec2 slope=vec2(waterHeight(x+e)-waterHeight(x-e),waterHeight(x+e.yx)-waterHeight(x-e.yx))/0.008;
    mat2 m=rot2(0.43);
    slope+=0.051*transpose(m)*valueNoiseD(m*x*21.0+0.49*drift).yz;
    slope+=0.024*m*valueNoiseD(transpose(m)*x*42.0-0.83*drift).yz;
    return normalize(vec3(-slope.x,1,-slope.y));
}
vec3 skyLight(vec3 r){
    float cloud=smoothstep(0.05,0.36,r.y+0.11*sin(8.0*r.x)+0.045*sin(18.0*r.z));
    float warmth=pow(max(dot(r,SUN),0.0),13.0);
#if GOLDEN
    return mix(vec3(0.72,0.84,0.89),vec3(0.125,0.29,0.51),cloud)+LIGHT*warmth*0.72;
#else
    return mix(vec3(0.21,0.37,0.41),vec3(0.85,1.16,1.36),cloud)+LIGHT*warmth;
#endif
}
vec3 surface(vec3 p,vec3 rd,float id,vec3 n){
    vec3 geom=n;
    vec3 q=localPoint(p);
    float a=az(q);
    vec2 sec=vec2(length(q.xz),q.y);
    vec2 r=sec-vec2(RING.x,0);
    float h=atan(r.y,r.x);
    float b=seamAngle(a,h);
    vec3 tangent=transpose(pose)*vec3(-sin(a),0,cos(a));
    vec3 across=cross(n,tangent);
    float grain=valueNoise(q*170.0);
    float patina=valueNoise(6.5*q)+0.46*valueNoise(q*28.0);
    float wet=1.0-smoothstep(-0.01,0.16,p.y-sea(p.xz)-patina*0.038);
    float shine=0.68,bead=0.0;
    float ao=0.57+0.43*smoothstep(0.68,1.12,sec.x);
    vec3 paint=vec3(0);
    if(id==1.0||id==5.0){
        float fold=abs(q.y-0.075-hem(a));
        float abrasion=exp(-31.0*fold)+exp(-26.0*abs(b-0.19));
        // Elongated worn areas follow the circumference of the fabric.

        vec3 warp=vec3(valueNoise(q*28.0),valueNoise(q*17.0),valueNoise(q*45.0));
        float fibre=valueNoise(47.0*q+vec3(0,0,48.0)*sin(h)+warp*0.94);
        float wear=smoothstep(1.034,1.41,patina*0.63+0.46*fibre+0.28*grain+0.32*abrasion);
        paint=mix(vec3(0.81,0.052,0.006),vec3(0.96,0.38,0.17),wear);
        paint*=0.69+0.26*patina+0.17*fibre;
        ao*=0.52+0.48*smoothstep(0.181,0.213,b);
        if(id==5.0)paint*=0.61;
        else ao*=0.64+0.36*smoothstep(0.006,0.02,fold);
        n=normalize(n+across*(fibre-0.5)*0.103);
        vec2 grid=vec2(a*83.0,h*26.0)/TAU;
        vec2 seed=hash22(mod(floor(grid),vec2(83,26)));
        vec2 cap=(fract(grid)-0.5-0.44*(seed-0.5))/(0.049+0.198*seed.x*seed.x);
        bead=(1.0-smoothstep(0.64,1.1,length(cap)))*step(0.82-0.19*patina,seed.y);
        n=normalize(n+bead*(cap.x*tangent-cap.y*across));
        shine+=3.2*bead;
    }else if(id==2.0||id==4.0){
        bool belt=id==4.0;
        float e=belt?band(a+0.003*sin(h*4.0+a)):b;
        float offset=e-(belt?0.047:0.169)+0.0016*(grain-0.5);
        float edge=abs(offset);
        float threadPhase=86.0*h+patina;
        float thread=length(vec2(edge*260.0,max(0.0,0.43-cos(threadPhase))));
        float stitch=1.0-smoothstep(0.46,1.13,thread);
        float twill=cos(191.0*h+patina)*cos(493.0*a-43.0*h);
        paint=belt?vec3(0.008,0.027,0.049):vec3(0.83,0.77,0.61);
        paint*=0.62+0.16*twill+0.31*patina+0.12*grain;
        paint=mix(paint,belt?vec3(0.72,0.47,0.23):vec3(0.19,0.11,0.058),stitch);
        if(!belt)ao*=0.45+0.55*smoothstep(0.059,0.086,band(a));
        n=normalize(n+tangent*0.12*twill+stitch*(across*0.28*sin(threadPhase)+tangent*(105.0*offset)));
        shine=0.27;
    }else if(id==3.0){
        vec2 d=sec-lineCenter(a);
        float twist=3.0*atan(d.y,d.x)+159.0*a;
        float strand=0.5+0.5*cos(twist);
        paint=mix(vec3(0.15,0.069,0.027),vec3(0.83,0.69,0.45),sqrt(strand));
        float yarn=cos(5.0*twist-62.0*a+1.7*grain);
        paint*=0.66+0.43*grain+0.13*yarn;
        n=normalize(n+(0.12*yarn+0.21*(grain-0.5))*across);
        ao*=0.44+0.56*smoothstep(0.061,0.105,b);
        shine=0.22;
    }else{
        vec2 pin=vec2((h-0.72)*RING.y,band(a)*sec.x);
        float oxidized=1.0-smoothstep(0.001,0.005,abs(length(pin)-0.024));
        vec3 brass=mix(vec3(0.82,0.44,0.14),vec3(0.06,0.032,0.01),oxidized);
        vec3 refl=reflect(rd,n);
        return brass*(skyLight(refl)*smoothstep(-0.35,0.42,refl.y)+0.09+
                      LIGHT*pow(max(0.0,dot(refl,SUN)),50.0));
    }

    n=normalize(n+0.073*(vec3(grain,valueNoise(q*194.0),valueNoise(q*212.0))-0.5));
    float sh=sunlight(p+geom*0.002);
    vec3 ref=reflect(rd,n);
    float fres=pow(clamp(1.0+dot(rd,n),0.0,1.0),4.0);
    vec3 fill=mix(vec3(0.04,0.105,0.12),vec3(0.45,0.55,0.7),0.5+0.5*n.y);
    vec3 col=paint*(0.86+0.25*grain)*(fill*ao+LIGHT*max(dot(n,SUN),0.0)*sh);
    col*=1.0-0.42*wet;
    float glint=max(dot(ref,SUN),0.0);
    col+=(shine+wet*0.45)*(0.061+0.53*fres)*skyLight(ref)*smoothstep(-0.31,0.35,ref.y)*ao;
    col+=shine*sh*LIGHT*(0.1*pow(glint,16.0)+1.5*pow(glint,166.0));
    col+=bead*pow(max(dot(ref,normalize(vec3(-0.4,0.9,0.1))),0.0),11.0);
    return col;
}
vec3 water(vec3 p,vec3 rd,vec3 n){
    vec3 q=localPoint(p);
    float dist=sdTorus(q,RING);
    vec3 rr=reflect(rd,n);
    vec3 through=refract(rd,n,0.751);
    // Soft penumbra from the hull projected along the sun direction.
    float shade=1.0;
    for(int j=0;j<22;j++){
        float t=0.034+float(j)*0.093;
        float d=sdTorus(localPoint(p+t*SUN),RING);
        shade=min(shade,smoothstep(-0.055,0.064+0.142*t,d));
    }
    float ropeDist=length(vec2(length(q.xz),q.y)-lineCenter(az(q)))-0.038;
    shade*=0.27+0.73*smoothstep(0.0,0.103,ropeDist);
    // Screen out reflections of submerged points at grazing angles.
    float visibility=smoothstep(-0.32,0.06,rr.y);
    float caustic=valueNoise((p.xz+through.xz*0.55)*2.2);
    vec3 col=mix(vec3(0.003,0.034,0.051),vec3(0.008,0.114,0.143),caustic);
    col*=(0.31+0.69*shade)*(0.44+0.56*smoothstep(0.0,0.46,dist));
    vec2 wet=traceRing(p,through,0.68);
    if(wet.y>0.0){
        vec3 at=p+through*wet.x;
        vec3 under=surface(at,through,wet.y,normalAt(at));
        col=mix(col,under,exp(-wet.x*vec3(9.4,4.1,3.6)));
    }
    vec3 sky=skyLight(rr);
    vec2 h=traceRing(p+n*0.001,rr,2.6);
    if(h.y>0.0){
        vec3 at=p+n*0.001+rr*h.x;
        float clear=smoothstep(-0.018,0.012,at.y-waterHeight(at.xz));
        sky=mix(col,surface(at,rr,h.y,normalAt(at)),clear);
    }else{
        float sun=max(0.0,dot(rr,SUN));
        sky=mix(vec3(0.13,0.21,0.25),sky,visibility);
        sky+=shade*LIGHT*(54.0*pow(sun,990.0)+1.3*pow(sun,81.0));
    }
    float f=0.023+0.977*pow(clamp(1.0+dot(n,rd),0.0,1.0),5.0);
    col=mix(col,sky,f);
    vec2 froth=rot2(-0.32)*q.xz*24.0;
    vec2 dice=hash22(floor(froth));
    vec2 bubble=fract(froth)-0.5-0.44*(dice-0.5);
    float radius=0.175*dice.x;
    float rim=abs(length(bubble)-radius);
    float spark=1.0-smoothstep(0.012,0.068,length(bubble+radius*vec2(0.41,0.58)));
    float litSide=0.39+0.61*smoothstep(-0.12,0.13,bubble.y-bubble.x);
    float cluster=exp(-16.0*abs(dist))*(0.55+0.45*sin(31.0*az(q)+phase));
    col+=vec3(0.29,0.39,0.44)*(spark+0.58*litSide*(1.0-smoothstep(0.011,0.076,rim)))*smoothstep(dice.y,dice.y+0.15,cluster);
    return col;
}
vec3 render(vec2 fc){
    vec2 uv=(2.0*fc-iResolution.xy)/iResolution.y;
    vec3 v=vec3(0,ELEV,sqrt(1.0-ELEV*ELEV));
    float scale=max(0.414+1.453*ELEV,1.78*iResolution.y/iResolution.x);
    vec3 ro=7.0*v+vec3(0,-0.067,0);
    vec3 rd=normalize(scale*vec3(uv.x,uv.y*v.z,-uv.y*v.y)-7.0*v);
    float t=waterHit(ro,rd);
    vec3 p=ro+t*rd;
    vec2 hit=traceRing(ro,rd,t);
    vec3 n,col;
    if(hit.y>0.0){
        p=ro+hit.x*rd;
        n=normalAt(p);
        col=surface(p,rd,hit.y,n);
    }else{
        n=waterNormal(p.xz);
        col=water(p,rd,n);
    }
#if DEBUG_MODE == 2
    return 0.5+0.5*n;
#elif DEBUG_MODE == 3
    return 0.5+0.5*cos(hit.y*vec3(1,2,3));
#endif
    return tonemapAgXPunchy(col*max(0.55,1.32-0.165*dot(uv,uv)));
}
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    phase=TAU*fract(iTime/3.0);
    drift=vec2(cos(phase),sin(phase));
    floatRing();
    vec3 sum=vec3(0);
    for(int i=0;i<AA;i++) for(int j=0;j<AA;j++)
        sum+=render(fragCoord+(vec2(i,j)+0.5)/float(AA)-0.5);
    fragColor=vec4(linearToSrgb(sum/float(AA*AA))+ditherTPDF(fragCoord,0),1.0);
}
