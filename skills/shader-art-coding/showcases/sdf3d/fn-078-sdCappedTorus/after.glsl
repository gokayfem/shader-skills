// Understory | scarlet-legged millipede
// @render time=0.65
#define DEBUG_MODE 0
const float pitch=0.136;
float phase, aperture, radius;
vec2 sc;
vec3 headFrame(vec3 p){
    return vec3(dot(p.xy,sc)-radius,dot(p.xy,vec2(sc.y,-sc.x)),p.z);
}
float feeler(vec3 h,float side){
    vec3 a=vec3(side*0.088,0.14,0.03);
    vec3 b=a+vec3(side*0.085,0.165,0.05+0.035*sin(phase*2.+side));
    vec3 c=b+vec3(side*(0.10+0.066*sin(phase+side)),0.16,-0.10+0.055*cos(phase*2.+side));
    float joint=length(h-b)-0.018;
    float root=sdCapsule(h,a,mix(a,b,0.35),0.021);
    float club=sdCapsule(h,mix(b,c,0.81),c,0.017);
    return min(min(root,joint),min(sdCapsule(h,a,b,0.014),min(sdCapsule(h,b,c,0.010),club)));
}
// Use accumulated arc length so the plates stay registered during flexion.
float arcPos(vec3 p){
    return atan(p.x,p.y+0.000001)*radius;
}
float seam(vec3 p){
    return arcPos(p)/pitch+0.62*p.z+0.055*sin(17.*p.z+2.*p.x);
}
vec2 map(vec3 p){
    float body=sdCappedTorus(p,sc,radius,0.193);
    float s=arcPos(p);
    float f=fract(seam(p)+0.5)-0.5;
    float end=smoothstep(1.94,2.17,abs(s));
    body+=mix(0.009*f+0.013*smoothstep(0.27,0.50,abs(f))-0.004*cos(6.283*f),s<0.?0.024:-0.004,end);
    vec2 d=vec2(body,1);
    vec3 h=headFrame(p);
    float ant=min(feeler(h,1.),feeler(h,-1.));
    if(ant<d.x)d=vec2(ant,3);
    float eye=length(vec3(abs(h.x)-0.145,h.y-0.121,h.z-0.076))-0.039;
    if(eye<d.x)d=vec2(eye,4);
    // Paired palps and a chitinous upper lip under the antenna roots.
    vec3 jaw=vec3(abs(h.x),h.yz);
    float mouth=min(sdCapsule(jaw,vec3(0.078,0.157,-0.042),vec3(0.038,0.206,-0.08),0.026),
                    sdCapsule(jaw,vec3(0.038,0.206,-0.08),vec3(0.019,0.221,-0.057),0.012));
    if(mouth<d.x)d=vec2(mouth,5);
    float i=clamp(floor(s/pitch+0.5),-15.,15.);
    float x=length(p.xy)-radius;
    vec3 q=vec3(abs(x),s-pitch*i,p.z);
    float gait=sin(phase*3.-i*0.74+sign(x));
    float rise=max(0.,cos(phase*3.-i*0.74+sign(x)));
    vec3 k=vec3(0.223+0.014*sin(1.7*i),0.009*gait,-0.10+0.014*rise);
    vec3 ankle=vec3(0.272,0.028*gait,-0.219+0.046*rise);
    vec3 toe=ankle+vec3(0.049,-0.008,-0.021);
    float leg=min(sdCapsule(q,vec3(0.104,-0.016,-0.12),k,0.023),
              min(sdCapsule(q,k,ankle,0.015),sdCapsule(q,ankle,toe,0.010)));
    leg=min(leg,length(q-k)-0.026);
    // Bound the angular stretch on the inside of the bend.
    leg=max(leg*0.66,max(abs(s)-2.125,abs(x)-0.35));
    if(leg<d.x)d=vec2(leg,2);
    return d;
}
float sat(float x){return clamp(x,0.,1.);}
float visibility(vec3 p,vec3 l){
    float t=0.009,r=1.;
    for(int j=0;j<38;j++){
        float d=map(p+l*t).x;
        r=min(r,5.2*d/t);
        t+=max(0.004,0.83*d);
        if(r<0.01||t>1.32)break;
    }
    return smoothstep(0.,1.,r);
}
// Difference between the nearest two cell distances picks out fine areoles.
float cells(vec2 p){
    vec2 id=floor(p), f=fract(p);
    vec2 m=vec2(5);
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 k=vec2(i,j);
        vec2 v=k+0.16+0.68*hash22(id+k)-f;
        float d=dot(v,v);
        m=vec2(min(m.x,d),min(m.y,max(m.x,d)));
    }
    return sqrt(m.y)-sqrt(m.x);
}
vec3 tissue(vec2 p){
    float y=p.y+0.56-0.095*p.x*p.x;
    float a=abs(y);
    float x=p.x-0.83*a-0.18*a*a+0.085*fbm(p*2.,3);
    float side=abs(fract(x*2.35+0.5+0.22*sign(y))-0.5);
    float rib=exp(-a*28.);
    float vein=exp(-side*22.)*exp(-0.67*a);
    float network=exp(-cells(vec2(x*8.,a*11.)+fbm(p*9.,3))*11.);
    float dust=fbm(p*47.,3);
    return vec3(0.028*rib+0.009*vein+0.0016*network+0.0019*dust+0.008*fbm(p*6.,3),
                0.8*rib+0.61*vein+0.18*network, dust);
}
vec3 leafLight(vec3 p,vec3 rd,vec3 l,float vis){
    vec2 v=p.xy;
    vec3 tex=tissue(v);
    vec2 e=vec2(0.004,0);
    vec3 n=normalize(vec3(tex.x-tissue(v+e.xy).x,tex.x-tissue(v+e.yx).x,e.x));
    float cloud=fbm(v*1.7,5);
    float pool=0.15+1.05*smoothstep(-0.26,0.45,cloud+0.16*v.y);
    float ao=smoothstep(-0.025,0.39,sdCappedTorus(p,sc,radius,0.193));
    vec3 pigment=mix(vec3(0.008,0.051,0.023),vec3(0.23,0.34,0.033),sat(tex.y+0.14+0.44*cloud+0.12*tex.z));
    vec3 c=pigment*(vec3(0.13,0.24,0.31)*(0.24+ao)+pool*vis*(0.34+sat(dot(n,l))));
    c+=vec3(0.072,0.14,0.15)*pow(sat(dot(reflect(rd,n),l)),12.)*vis*pool;
    return c;
}
// Shallow spherical caps on the lamina. Trace the exposed half only.
// The small footprint permits a single nearby bead per dispersed cell.
vec3 dew(vec3 base,vec3 p,vec3 rd,vec3 l,float vis){
    vec2 id=floor(p.xy*2.6);
    vec2 center=(id+0.29+0.42*hash22(id+17.))/2.6;
    if(length(center)>0.43 && length(center)<1.53)return base;
    float size=0.012+0.058*pow(hash12(id+123.),3.);
    vec3 v=vec3(p.xy-center,0.25*size)/size;
    float b=dot(v,rd);
    float disc=b*b-dot(v,v)+1.;

    base*=1.-0.47*(1.-smoothstep(0.7,1.65,length(v.xy+0.32*l.xy)))*vis;
    if(disc<=0.||b+sqrt(disc)<0.)return base;
    vec3 n=v-rd*(b+sqrt(disc));
    float fres=0.022+0.978*pow(1.-sat(-dot(n,rd)),5.);
    vec3 r=reflect(rd,n);
    vec3 water=base*(0.68+2.6*pow(sat(dot(-n,l)*0.5+0.5),4.));
    water+=vis*vec3(0.19,0.32,0.09)*exp(-6.*dot(v.xy+0.43*l.xy,v.xy+0.43*l.xy));
    water=mix(water,vec3(0.33,0.47,0.6)*max(0.08,r.z),fres);
    return water+vis*vec3(4.4,4.3,3.8)*pow(sat(dot(r,l)),48.);
}
vec3 study(vec2 uv){
    vec3 rd=normalize(vec3(0,0.94,-1));
    vec3 ro=vec3(1,0,0)*uv.x+cross(rd,vec3(-1,0,0))*uv.y-rd*2.5;
    ro.xy+=vec2(0.00,-0.075);
    mat2 roll=mat2(0.60,-0.80,0.80,0.60);
    ro.xy=roll*ro.xy; rd.xy=roll*rd.xy;
    vec3 l=normalize(vec3(0.23,1.0,0.86));
    float floorT=(-0.25-ro.z)/rd.z;
    vec3 hit=raymarch(ro,rd,(0.225-ro.z)/rd.z,floorT,0.68);
    bool leaf=hit.x<0.;
    vec3 p=ro+rd*(leaf?floorT:hit.x);
    vec3 n=leaf?vec3(0,0,1):calcNormal(p,0.0015);
    if(DEBUG_MODE==2)return n*0.5+0.5;
    float vis=visibility(p+n*0.003,l);
    vec3 c;
    if(leaf){
        c=leafLight(p,rd,l,vis);
        // Keep the path of the moving feet clear.
        c=dew(c,p,rd,l,vis);
    }
    else{
        float s=arcPos(p);
        float f=fract(seam(p)+0.5)-0.5;
        float ao=sat((p.z+0.25)*3.7+0.16);
        float x=length(p.xy)-radius;
        vec2 st=vec2(s,p.z-0.41*x);
        float mottling=fbm(st*39.,3);
        float grit=fbm(st*vec2(42,124),2);
        float rim=1.-sat(-dot(n,rd));
        vec3 pigment=vec3(0.008,0.018,0.024);
        float shine=1.;
        if(hit.y==1.){
            float stripe=f+0.046*mottling;
            float mask=1.-smoothstep(1.96,2.14,abs(s));
            float fleck=1.-smoothstep(0.07,0.17,abs(f+0.17)+abs(p.z-0.106)*4.);
            float band=smoothstep(0.20,0.255,stripe)*(1.-smoothstep(0.36,0.41,stripe));
            pigment=mix(pigment,vec3(1.12,0.24,0.015),max(fleck,band)*mask);
            pigment+=vec3(0.15,0.013,0.003)*smoothstep(2.11,2.29,s);
            pigment*=1.+0.48*mottling+0.22*grit;
            ao*=1.-0.6*mask*smoothstep(0.32,0.49,abs(f));
            vec3 tangent=vec3(p.y,-p.x,0);
            n=normalize(n+0.048*grit*cross(n,tangent)+0.03*mottling*tangent);
        }else if(hit.y==2.){
            pigment=vec3(0.92,0.092,0.008)*(0.5+smoothstep(-0.23,-0.11,p.z));
            float joint=1.-smoothstep(0.004,0.015,abs(p.z+0.173));
            pigment*=1.-0.45*joint;
            shine=0.76;
        }else if(hit.y==3.){
            vec3 h=headFrame(p);
            pigment=vec3(0.24,0.049,0.008)*(0.68+0.32*sin(171.*length(h)));
        }else if(hit.y==5.)pigment=vec3(0.31,0.048,0.007);
        else pigment=vec3(0.001);
        vec3 r=reflect(rd,n);
        vec3 key=vec3(3.1,2.45,1.68);
        c=pigment*(vec3(0.25,0.36,0.48)*ao + vec3(0.34,0.22,0.13)*sat(dot(n,normalize(vec3(-1.,-1.,0.2))))+key*sat(dot(n,l))*vis);
        vec3 sky=normalize(vec3(-0.56,0.33,0.94));
        vec3 edge=normalize(vec3(1.,-0.8,0.42));
        float soft=pow(sat(dot(r,sky)),9.);
        vec3 spec=key*vis*(0.6*pow(sat(dot(l,r)),38.)+2.6*pow(sat(dot(l,r)),190.));
        spec+=vec3(0.28,0.48,0.68)*(soft+1.7*pow(sat(dot(r,sky)),70.));
        spec+=vec3(0.91,0.57,0.19)*pow(sat(dot(edge,r)),24.);
        spec+=vec3(0.31,0.59,0.87)*pow(sat(dot(r,normalize(vec3(-1.,-0.6,0.34)))),34.);
        c+=shine*ao*(spec*(0.56+3.*rim*rim)+vec3(0.048,0.079,0.046)*rim);
    }
    return tonemapAgX(c*exp(-0.39*dot(uv,uv)));
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.);
    aperture=2.30+0.25*cos(phase);
    radius=2.18/aperture;
    sc=vec2(sin(aperture),cos(aperture));
    vec3 c=vec3(0);
    for(int i=0;i<4;i++){
        vec2 sub=vec2(-0.125,-0.375);
        if(i==1)sub=vec2(0.375,-0.125);
        if(i==2)sub=vec2(0.125,0.375);
        if(i==3)sub=vec2(-0.375,0.125);
        vec2 uv=(2.*(fragCoord+sub)-iResolution.xy)/iResolution.y;
        c+=study(uv*1.34)*0.25;
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1);
}
