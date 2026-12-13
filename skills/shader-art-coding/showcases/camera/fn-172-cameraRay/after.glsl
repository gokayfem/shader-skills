// First lift • dawn above the pass
// @render time=1.2
#define DEBUG_MODE 0
const float DOLLY = 0.29;
const float DISTANCE_SCALE = 1.84;
float phase;
float flame;
float mist(vec2 p){
    float f=0.0,a=0.5;
    for(int j=0;j<6;j++){
        f+=a*valueNoise(p);
        p=mat2(1.68,1.23,-1.23,1.68)*p+8.3;
        a*=0.51;
    }
    return f;
}
// Back-to-front relief slices. Sample haze in world space independently of the crest.
vec3 valley(vec3 ro,vec3 rd){
    vec2 s=rd.xy/(-rd.z);
    float sun=length(s-vec2(-0.64,0.186));
    vec3 gold=vec3(1.,0.41,0.115);
    float flare=exp(-3.95*sun);
    vec3 horizon=vec3(0.85,0.36,0.216)+gold*flare*2.3;
    vec3 sky=mix(horizon,vec3(0.018,0.085,0.17),smoothstep(0.04,0.39,s.y));
    vec2 cirrus=s*vec2(3.8,24.)+vec2(0.011*sin(phase),0.);
    float cloud=mist(cirrus+1.2*mist(s*5.));
    sky=mix(sky,horizon*0.64,smoothstep(0.49,0.8,cloud)*0.83);
    sky+=gold*(0.027/(sun+0.002)+60.0*(1.0-smoothstep(0.034,0.036,sun)));
    for(int j=0;j<9;j++){
        float k=float(j);
        float z=85.*exp(-0.338*k);
        vec2 p=(ro.xy+s*(ro.z+z))/z;
        vec2 seed=vec2(p.x*2.1,25.6*k+3.);
        float h=0.072-0.081*k+0.51*(mist(seed)-0.51);
        h+=0.007*valueNoise(seed*86.);
        float d=h-p.y;
        float fog=exp(-0.56*k);
        vec3 hill=mix(vec3(0.003,0.012,0.023),vec3(0.38,0.22,0.183),fog);
        vec2 q=p*vec2(5.,39.)+k*12.;
        float wisps=mist(q+mist(p*6.+k)*1.8+0.032*sin(phase+k));
        float bank=smoothstep(0.015,0.27,0.108-k*0.081-p.y+0.28*(wisps-0.51));
        hill+=vec3(0.065,0.121,0.175)*bank*exp(-k*0.14);
        hill+=gold*flare*(1.24*fog+bank*0.29)*exp(-k*0.19);
        // Eroded spurs, increasingly lost in the intervening haze.
        vec2 rock=p*vec2(41.,14.)+k;
        rock.x+=5.*p.y+2.8*mist(p*17.+k);
        float facet=mist(rock);
        float relief=(facet-0.5)*smoothstep(0.,0.05,d);
        hill*=1.+relief*(0.3+0.9*smoothstep(1.,5.,k))*(1.-bank);
        hill+=vec3(0.055,0.081,0.11)*exp(-0.29*k);
        hill+=gold*0.36*flare*exp(-0.27*k);
        sky=mix(sky,hill,smoothstep(-0.003,0.003,d));
    }
    return sky+gold*(0.24*flare+0.08*exp(-sun*13.));
}
float gore(vec3 p){
    return atan(p.x,p.z+0.0000001)*10./PI+0.5;
}
float skin(vec3 p){
    float u=fract(gore(p))-0.5;
    float r=length(p.xz);
    float inset=0.046*u*u*(2.5+6.*u*u);
    float d=p.y> -0.65?length(vec2(r,p.y))-1.0:0.759934*r-0.65*p.y-1.0;
    return max(d+inset*r,-1.36-p.y);
}
float rounded(vec3 p,vec3 extent,float radius){
    vec3 b=abs(p)-extent;
    return length(max(b,0.))+min(0.,max(max(b.x,b.y),b.z))-radius;
}
float hull(vec3 p){
    float d=skin(p);
    if(p.y> -1.05)return min(d,p.y+1.27);
    vec3 b=p+vec3(0.,1.77,0.);
    b.xz*=1.-0.6*b.y;
    float box=rounded(b,vec3(0.113,0.071,0.089),0.012);
    float rim=rounded(b-vec3(0.,0.074,0.),vec3(0.12,0.003,0.096),0.012);
    vec2 q=abs(p.xz);
    float cord=max(length(q-vec2(0.106,0.078))-0.005,abs(p.y+1.61)-0.103);
    float wire=max(length(q-vec2(0.106,0.078)-vec2(0.32,0.12)*(p.y+1.51))-0.003,abs(p.y+1.425)-0.093);
    float opening=rounded(b-vec3(0.,0.083,0.),vec3(0.096,0.048,0.074),0.012);
    box=max(min(box,rim),-opening);
    // Pilot looking towards the light
    vec3 head=p-vec3(-0.051,-1.604,0.017);
    float pilot=min(length(head)-0.023,rounded(head+vec3(0.,0.066,0.),vec3(0.014,0.026,0.008),0.024));
    float bar=rounded(p+vec3(0.,1.511,0.),vec3(0.109,0.003,0.08),0.006);
    float nozzle=rounded(p+vec3(0.,1.484,0.),vec3(0.043,0.022,0.03),0.006);
    return min(min(d,box),min(min(wire,cord),min(min(bar,nozzle),pilot)));
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(0.002,0.);
    return normalize(vec3(hull(p+e.xyy)-hull(p-e.xyy),hull(p+e.yxy)-hull(p-e.yxy),hull(p+e.yyx)-hull(p-e.yyx))+1e-8);
}
float stripe(float d,float w,float aa){
    return 1.-smoothstep(w,w+aa,abs(d));
}
vec3 silk(vec3 p,vec3 n,vec3 rd){
    float a=gore(p);
    float i=floor(a);
    float u=fract(a);
    float y=p.y;
    vec3 l=normalize(vec3(-0.64,0.186,-1.));
    float edge=min(u,1.-u);
    float incidence=max(0.0,-dot(n,rd));
    float r=length(p.xz);
    float aa=0.005/max(0.16,incidence);
    float lateral=aa/max(0.055,0.314*r);
    float seam=1.-smoothstep(0.005,0.008+lateral,edge);
    float v=y>0.?asin(clamp(y,0.,1.)):y*1.18;
    float course=v*6.6;
    float joint=abs(fract(course+0.5)-0.5);
    vec2 st=vec2(a,course);
    float fold=(valueNoise(st*vec2(14.,1.9))-0.5)*exp(-joint*8.);
    float crease=(valueNoise(st*vec2(1.9,8.))-0.5)*exp(-edge*10.);
    vec3 tangent=normalize(vec3(p.z,0.,-p.x)+1e-7);
    n=normalize(n+0.36*(fold*tangent+crease*cross(n,tangent)));
    float diff=max(0.,dot(l,n));
    float bounce=max(0.,dot(-l,n));
    vec3 light=vec3(0.021,0.054,0.108)*(1.1+n.y)+vec3(6.,2.4,0.72)*diff;
    vec3 fire=vec3(1.,0.245,0.028)*flame;
    if(y< -1.361){
        vec3 cane=vec3(0.26,0.096,0.031);
        float weave=sin(y*560.+1.9*sin(p.x*230.));
        cane*=0.76+0.23*weave;
        if(y> -1.707||y< -1.831||abs(abs(p.x)-0.084)<0.009)cane=vec3(0.043,0.025,0.022);
        float heat=exp(-10.*abs(y+1.45));
        float shade=1.-0.67*exp(-110.*abs(y+1.714));
        float clearance=hull(p+0.032*n);
        shade*=0.42+0.58*smoothstep(0.,0.032,clearance);
        if(y> -1.69 && abs(p.x)<0.103 && abs(p.z)<0.076)cane*=0.27;
        if(y< -1.70 && abs(p.x)<0.107 && abs(p.z)<0.080)cane*=0.11;
        cane*=shade;
        return cane*(light+0.18+fire*heat*4.)+fire*heat*0.095+0.19*diff;
    }
    vec3 wine=vec3(0.47,0.014,0.007);
    vec3 flax=vec3(0.91,0.61,0.282);
    vec3 ink=vec3(0.018,0.035,0.055);
    vec3 dye=mix(wine,flax,step(1.,mod(i,2.)));
    float band=abs(v+0.303);
    float tooth=abs(u-0.5)*0.24;
    dye=mix(dye,ink,stripe(band,0.168+tooth,aa));
    dye=mix(dye,vec3(0.98,0.38,0.028),stripe(band-0.138-tooth,0.009,aa));
    dye=mix(dye,flax,stripe(band+tooth,0.103,aa));
    dye=mix(dye,ink,stripe(band+tooth,0.051,aa));
    if(y< -1.19||y>0.946)dye=ink;
    dye=mix(dye,flax,stripe(y+1.165,0.009,aa));
    float panel=hash12(vec2(mod(i,20.),floor(course)));
    float stitch=stripe(joint,0.006,aa*5.);
    float density=0.89+0.16*panel+0.10*(valueNoise(st*vec2(9.,5.))-0.5);
    density*=1.-0.34*stitch;
    density*=1.-0.59*seam;
    density*=1.+0.48*(fold+crease);
    float transfer=0.032+0.36*pow(1.-bounce,2.)+1.72*pow(max(0.,-p.x),2.);
    vec3 col=dye*(light+vec3(1.,0.47,0.23)*transfer);
    col+=fire*dye*9.*exp(-2.98*abs(y+1.21))*(0.38+0.62*(1.-pow(2.*abs(u-0.5),4.)));
    col+=vec3(0.12,0.135,0.18)*pow(1.-incidence,3.)*(0.6+n.y*0.45);
    // Sun grazes the left shoulder. Doubled webbing cuts transmitted light.
    float rim=pow(max(0.,1.-incidence),2.)*smoothstep(0.1,0.85,-p.x+0.34*p.y);
    col+=vec3(1.,0.49,0.16)*rim*1.38;
    float web=exp(-edge*edge*2800.);
    return col*density*(1.-web*0.23);
}
vec3 photo(vec2 uv){
    // Track focal length with camera distance. Lens shift keeps the sunrise in frame.
    float focal=2.06+DOLLY*cos(phase);
    vec3 ro=vec3(0.205*sin(phase),-0.48,focal*DISTANCE_SCALE);
    mat3 cam=cameraMatrix(ro,vec3(0.,-0.39,0.),0.);
    uv.x-=0.56;
    vec3 rd=cameraRay(cam,uv,focal);
    vec3 col=valley(ro,rd);
    ro.y-=0.038*sin(phase-2.85);
    float t=ro.z-1.01;
    for(int j=0;j<164;j++){
        vec3 p=ro+rd*t;
        float d=hull(p);
        if(d<0.0007){
            vec3 n=normalAt(p);
            col=silk(p,n,rd);
#if DEBUG_MODE == 2
            return n*0.5+0.5;
#endif
            break;
        }
        t+=d*0.67;
        if(t>ro.z+1.5)break;
    }
    vec3 jet=ro+rd*(-ro.z/rd.z)+vec3(0.,1.435,0.);
    jet.x+=0.004*sin(phase*13.+jet.y*87.);
    float hot=length(jet.xy*vec2(1.,0.36));
    col+=flame*vec3(1.,0.29,0.043)*(18.*exp(-2300.*hot*hot)*smoothstep(-0.03,-0.019,jet.y)+0.47*exp(-16.*length(jet.xy)));
    return tonemapAgX(col*1.14);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=TAU*fract(iTime/3.);
    flame=smoothstep(-0.35,0.65,-cos(phase));
    vec3 col=vec3(0.);
    for(int i=0;i<2;i++)for(int j=0;j<2;j++){
        vec2 uv=(2.*fragCoord+vec2(i,j)-0.5-iResolution.xy)/iResolution.y;
        col+=0.25*photo(uv);
    }
    fragColor=vec4(linearToSrgb(col)+ditherTPDF(fragCoord,0),1.);
}
