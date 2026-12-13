// Locked Groove • ruby pickup on a modulated test pressing
// @render time=0.5
const float pitchV=0.066, depthV=0.022, radiusV=7.8;
const float apertureV=0.006;
const int samplesV=24;
float spin, flex;
// pitchV must exceed twice depthV. The signed nearest-track coordinate
// jumps halfway between tracks, where its absolute value is continuous.
vec2 rotateV(vec2 p,float a){return mat2(cos(a),sin(a),-sin(a),cos(a))*p;}
vec2 centerV(){ return rotateV(vec2(0.045,0),spin); }
float track(vec2 p){
    vec2 q=p+vec2(radiusV,0)-centerV();
    float a=atan(q.y,q.x)-spin;
    return length(q)-radiusV-0.009*sin(9.0*a)-0.002*cos(23.0*a+sin(7.0*a));
}
float vinyl(vec3 p){
    float b=track(p.xy);
    b-=pitchV*floor(b/pitchV+0.5);
    return opEngrave(p.z,b,depthV);
}
vec2 nearestV(vec2 a,vec2 b){if(a.x<b.x)return a;return b;}
float barrel(vec3 p,float radius,float h,float bevel){
    vec2 d=vec2(length(p.xz)-radius,abs(p.y)-h)+bevel;
    return length(max(d,0.0))+min(max(d.x,d.y),0.0)-bevel;
}
vec3 armSpace(vec3 p){
    p.xy=rotateV(p.xy,0.22);
    p.yz=rotateV(p.yz-vec2(0,0.279),-0.30);
    return p;
}
vec2 pickup(vec3 p){
    vec3 q=armSpace(p);
    q.x+=flex*clamp(q.y/0.86,0.0,1.0);
    vec2 d=vec2(barrel(q-vec3(0,0.58,0),0.077,0.5,0.006),2);
    // Swaged shoe with a burnished lip
    d=nearestV(d,vec2(barrel(q-vec3(0,0.052,0),0.096,0.129,0.023),4));
    d=nearestV(d,vec2(barrel(q-vec3(0,0.202,0),0.091,0.014,0.006),4));
    d=nearestV(d,vec2(barrel(q-vec3(0,0.25,0),0.081,0.009,0.003),5));
    d=nearestV(d,vec2(barrel(q+vec3(0,0.077,0),0.054,0.005,0.003),5));
    d=nearestV(d,vec2(barrel(q+vec3(0,0.082,0),0.046,0.004,0.002),4));
    vec2 u=abs(rotateV(p.xy,0.18));
    float facet=max(max(u.x,u.y),dot(u,vec2(0.707107)));
    float ruby=max((facet-0.48*(p.z+depthV))*0.88,facet-0.068);
    // Round the point. A ball tangent to both 45-degree flanks has
    // its center sqrt(2) radii above the bottom.
    float ball=length(p-vec3(0,0,1.414214*0.013-depthV))-0.013;
    ruby=max(ruby,max(p.z-0.222,0.015-depthV-p.z));
    d=nearestV(d,vec2(min(ruby,ball),3));
    // Ferrule, elastomer suspension and concentric socket
    vec3 h=q-vec3(0,1.14,0);
    d=nearestV(d,vec2(barrel(h+vec3(0,0.246,0),0.114,0.122,0.009),2));
    d=nearestV(d,vec2(barrel(h+vec3(0,0.16,0),0.19,0.118,0.047),5));
    d=nearestV(d,vec2(barrel(h+vec3(0,0.08,0),0.235,0.143,0.009),4));
    d=nearestV(d,vec2(barrel(h,0.266,0.180,0.018),5));
    vec3 body=h-vec3(0,0.34,0.063);
    float shell=sdRoundBox(body,vec3(0.74,0.48,0.41),0.062);
    shell=max(shell,0.7071*(abs(body.x)-body.z-0.94));
    d=nearestV(d,vec2(shell,6));
    d=nearestV(d,vec2(sdRoundBox(body-vec3(0,0,0.46),vec3(0.75,0.49,0.085),0.028),4));
    vec3 screw=vec3(abs(h.x)-0.477,h.y+0.144,h.z-0.05);
    float bolt=barrel(screw,0.096,0.027,0.014);
    screw.xz=rotateV(screw.xz,0.74);
    bolt=max(bolt,max(abs(screw.x)-0.014,screw.y+0.009)*-1.0);
    d=nearestV(d,vec2(bolt,2));
    return d;
}
float bell(float x){return exp(-x*x);}
vec3 studio(vec3 r,float rough){
    float f=1.0+rough;
    vec3 light=vec3(0.034,0.045,0.075)*(1.0+r.z);
    light+=vec3(0.61,0.83,1.0)*(2.1*bell((r.x+0.64)*4.8/f)+
         5.0*bell((r.x+0.29)*24.0/f))*smoothstep(-0.4,0.4,r.z);
    light+=vec3(1.0,0.84,0.66)*(3.0*bell((r.z-0.41)*6.0/f)+
        8.0*bell((r.z-0.67)*33.0/f))*smoothstep(-0.3,0.2,r.x);
    light+=vec3(0.5,0.69,1)*3.2*bell((r.y+0.68)*8.0/f);
    light+=vec3(4.0,1.4,0.45)*bell((r.z+0.14)*12.0/f);
    return light;
}
vec3 metalV(vec3 q,float id,vec3 rd){
    vec2 e=vec2(0.0012,0);
    vec3 n=normalize(vec3(pickup(q+e.xyy).x-pickup(q-e.xyy).x,pickup(q+e.yxy).x-pickup(q-e.yxy).x,pickup(q+e.yyx).x-pickup(q-e.yyx).x));
    vec3 h=armSpace(q);
    float angle=atan(h.z,h.x+0.000001);
    vec2 grain=vec2(h.y,angle*0.1);
    if(id==6.0)grain=vec2(h.z,h.x);
    float cut=valueNoise(grain*vec2(307,8));
    float scuff=valueNoise(grain*vec2(54,23));
    float grit=valueNoise(q*196.0);
    float wear=0.55*cut+0.24*scuff+0.21*grit;
    vec3 r=reflect(rd,n);
    r=normalize(r+(wear-0.5)*vec3(0.062,0.21,0.23));
    float ao=1.0;
    for(int i=1;i<=4;i++){
        float s=0.02*float(i*i);
        ao-=0.23*max(0.0,1.0-pickup(q+n*s).x/s);
    }
    vec3 env=studio(r,0.38*wear);
    vec3 col=env*(0.48+0.74*wear)+vec3(0.045,0.061,0.09);
    if(id==4.0)col=col*vec3(1.0,0.46,0.103)+vec3(0.35,0.135,0.035)*wear*(1.0-n.y);
    if(id==5.0)col=0.054*env+vec3(0.014,0.013,0.012)*(0.6+grit);
    if(id==6.0){
        col=vec3(0.56,0.019,0.006)*(0.49+0.35*n.z-0.29*n.y+0.25*grit)+env*0.071;
    }
    if(id==3.0){
        vec3 tr=refract(rd,n,0.57);
        // Approximate the return from the opposite pavilion facets.
        vec3 back=q+tr*0.112;
        float cutLine=abs(back.x+0.53*back.y)-0.55*back.z;
        float glint=bell(cutLine*119.0)+0.35*bell((back.y-back.z*0.25)*81.0);
        col=vec3(1.0,0.02,0.033)*(0.055+3.8*glint+1.7*pow(abs(sin(29.0*q.z+21.0*tr.y+18.0*q.x-6.0*q.y)),4.0))+studio(reflect(rd,n),0.0)*0.123;
    }
    return col*ao*ao;
}
vec3 pressing(vec3 p,vec3 rd,vec3 tip){
    for(int i=0;i<46;i++){
        float d=vinyl(p);
        if(d<0.000025)break;
        p+=rd*d*0.93;
    }
    vec2 e=vec2(0.00125,0);
    vec3 n=normalize(vec3(vinyl(p+e.xyy)-vinyl(p-e.xyy),vinyl(p+e.yxy)-vinyl(p-e.yxy),vinyl(p+e.yyx)-vinyl(p-e.yyx)));
    vec3 r=reflect(rd,n);
    vec2 disc=p.xy+vec2(radiusV,0)-centerV();
    vec2 st=rotateV(disc,-spin);
    float along=disc.y;
    float radial=length(disc);
    float polish=valueNoise(vec2(radial*388.0,sin(spin)*0.6));
    float fleck=valueNoise(vec2(radial*187.0,along*1.1));
    float sweep=p.x+0.17*p.y+1.23*(r.x+0.42)+0.041*(polish-0.5);
    vec3 env=vec3(0.21,0.26,0.38)+vec3(0.56,0.81,1.0)*(
        3.4*bell((sweep+0.08)*2.6)+8.0*bell((sweep+0.48)*9.0));
    env+=vec3(1,0.49,0.18)*4.6*bell((sweep-1.99)*2.2);
    env*=0.68+0.32*cos(3.0*p.y+r.y*4.0);
    // The second strip catches the wall facing the platter hub.
    env+=vec3(0.58,0.77,1.0)*(0.45+3.6*bell((p.x-0.55+p.y*0.42)*3.0))*smoothstep(0.03,0.51,-n.x);
    env+=vec3(0.75,0.87,1.0)*1.9*bell((sweep-0.76)*6.0);
    vec3 v=p-tip;
    // Raking white strip and dispersed return from the groove facets.
    float fan=p.x-0.52*p.y+0.11*n.x;
    vec3 bands=0.52+0.48*cos(11.0*fan+vec3(0.0,2.0,4.0));
    env+=bell(2.7*(fan-0.26))*(0.28+bands*1.12);
    env+=vec3(0.55,0.74,1.0)*bell((fan+0.05)*5.0)*(0.64+2.4*max(n.x,0.0));
    env+=vec3(0.7,0.84,1.0)*1.8*bell((sweep-1.39)*4.0);
    float shade=1.0;
    for(int i=0;i<14;i++){
        float s=0.009+0.006*float(i*i);
        shade=min(shade,2.9*pickup(v+s*normalize(vec3(-0.48,0.55,1))).x/s);
    }
    // Reflected pickup silhouette in the polished lands
    if(r.z>0.12){
        vec3 a=armSpace(v);
        vec3 b=armSpace(v+r)-a;
        float s=clamp(-dot(a.xz,b.xz)/max(dot(b.xz,b.xz),0.0001),0.0,1.6);
        vec3 k=a+b*s;
        float mirror=sdCapsule(k,vec3(0,-0.05,0),vec3(0,1.0,0),0.087);
        env=mix(env,vec3(0.11,0.12,0.16)+vec3(1.3,0.7,0.28)*bell((k.x-0.05)*43.0),1.0-smoothstep(-0.045,0.035,mirror));
    }
    float fres=0.049+0.66*pow(clamp(1.0+dot(n,rd),0.0,1.0),5.0);
    vec3 col=vec3(0.007,0.009,0.013)+env*fres*(0.60+0.57*polish+0.22*fleck);
    col*=1.0+0.37*p.z/depthV;
    col+=vec3(0.11,0.083,0.062)*smoothstep(0.91,1.0,valueNoise(st*56.0))*smoothstep(0.45,0.8,valueNoise(st*63.0));
    // Ruby reflected below the seat
    vec3 k=v+clamp(-dot(v.xy,r.xy)/max(dot(r.xy,r.xy),0.001),0.0,0.4)*r;
    float gem=1.0-smoothstep(0.0,0.021,length(k.xy)-clamp(0.48*(k.z+depthV),0.0,0.068));
    col=mix(col,vec3(0.26,0.002,0.011)*(0.65+0.35*sin(k.z*99.0)),gem*smoothstep(0.0,0.12,r.z)*(1.0-smoothstep(0.155,0.21,k.z)));
    return col*(0.32+0.68*clamp(shade,0.0,1.0));
}
vec3 shotV(vec2 uv,vec2 lens){
    vec3 rd=normalize(vec3(-0.726,0.688,-0.685));
    vec3 right=normalize(cross(rd,vec3(0,0,1)));
    vec3 up=cross(right,rd);
    vec3 ro=right*(0.71*uv.x+0.24)+up*(0.71*uv.y+0.21)-rd*3.0;
    rd=normalize(rd+right*lens.x+up*lens.y);
    ro-=(right*lens.x+up*lens.y)*3.0;
    // Solve track(x,0)=0, then bend the arm back toward the socket.
    vec3 tip=vec3(0);
    tip.x=-track(tip.xy);
    tip.x-=track(tip.xy);
    flex=(tip.x-centerV().x)*0.975;
    float t=0.0;
    for(int i=0;i<96;i++){
        vec3 p=ro+t*rd;
        if(p.z < -depthV)break;
        vec2 hit=pickup(p-tip);
        if(hit.x<0.0001){
            if(p.z<0.0 && vinyl(p)<0.0)break;
            return metalV(p-tip,hit.y,rd);
        }
        t+=hit.x*0.98;
    }
    return pressing(ro-rd*(ro.z/rd.z),rd,tip);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    spin=6.2831853*fract(iTime/3.0);
    vec3 c=vec3(0);
    float seed=hash12(floor(fragCoord));
    for(int i=0;i<samplesV;i++){
        float j=float(i);
        vec2 off=fract(j*vec2(0.75488,0.56984)+seed)-0.5;
        vec2 lens=rotateV(vec2(apertureV*sqrt((j+0.5)/float(samplesV)),0),2.4*j+6.28*seed);
        c+=tonemapACES(shotV((2.0*(fragCoord+off)-iResolution.xy)/iResolution.y,lens));
    }
    fragColor=vec4(linearToSrgb(c/float(samplesV)),1);
}
