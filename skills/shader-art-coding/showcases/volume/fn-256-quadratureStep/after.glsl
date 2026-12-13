// Bitter sunrise — blood orange in mineral water
// @render time=0.35
#define DEBUG_MODE 0
const float pigment = 1.0;
const int samplesZ = 32;

float bell(float x){return exp(-x*x);}

// Distances to two closest vesicles and pigmentation of the first.
vec3 pulp(vec2 p){
    vec2 id=floor(p), f=fract(p);
    float a=9.0,b=9.0,seed=0.0;
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 k=vec2(i,j);
        vec2 v=k+0.1+0.8*hash22(id+k)-f;
        float d=dot(v,v);
        if(d<a){b=a;a=d;seed=hash12(id+k+32.0);}
        else b=min(b,d);
    }
    return vec3(sqrt(a),sqrt(b),seed);
}

float softMin(float x,float y,float k){
    float h=max(k-abs(x-y),0.0);
    return min(x,y)-h*h*0.25/k;
}
mat2 turnC(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}

// The cut face is an orthographic projection. Its back rim is displaced along x.
float radiusC(vec2 p){
    return length(p)+0.032*(valueNoise(p*3.2)-0.5)+0.009*(valueNoise(p*21.0)-0.5)
                     +0.003*(valueNoise(99.0*p)-0.5);
}
float tissue(vec2 p,out vec4 data,out vec2 axis){
    float r=radiusC(p);
    float a=atan(p.y,p.x+0.000001);
    float u=(a+0.068*sin(3.0*a)+0.043*cos(5.0*a)+0.023*sin(7.0*a))*11.0/6.2831853+5.5;
    float grain=valueNoise(p*115.0);
    u+=0.098*sin(4.0*r+2.0*a)+0.044*(valueNoise(p*10.0)-0.5)+0.01*(grain-0.5);
    float s=fract(u)-0.5;
    float side=(0.5-abs(s))*r*0.571;
    float heart=0.048+0.021*cos(5.0*a)+0.008*sin(9.0*a);
    float stopR=0.881+0.016*sin(6.0*a)+0.017*(valueNoise(p*9.0)-0.5);
    float margin=softMin(side,min(r-heart,stopR-r),0.068);
    float meat=smoothstep(0.002,0.014,margin+0.013*(grain-0.5));
    axis=vec2(cos(a),sin(a));
    // Interleaved bundles lean towards their attachment on the albedo.
    vec2 st=vec2((13.5+2.6*cos(a*3.0))*r+1.2*s*s,s*(0.37+r)*15.0+0.9*sin(5.0*r+a));
    st+=mod(floor(u),11.0)*17.0;
    vec3 cell=pulp(st+0.26*valueNoise(p*18.0)+0.069*valueNoise(p*59.0));
    float edge=cell.y-cell.x;
    float juice=smoothstep(0.0,0.32,edge);
    data=vec4(meat,juice,cell.z,margin);
    return meat*(0.003*juice+0.004*(1.0-smoothstep(0.0,0.9,cell.x))
           +0.008*smoothstep(0.003,0.045,margin))+0.0013*grain+0.003*valueNoise(32.0*p)
           -0.012*smoothstep(0.971,1.0,r);
}

// The moving line of illumination also changes the path through the juice.
float beam(vec2 p,float phase){
    float x=p.x-0.34*p.y+0.50*sin(phase)+0.095*sin(5.0*p.y+phase+3.0*p.x);
    return 0.18+1.9*bell(1.8*x)+0.57*bell(6.0*(x-0.47));
}
vec3 sliceC(vec3 bg,vec2 p,float phase,float tilt,float rot,float pixel,float shadow){
    p=turnC(-rot)*p;
    float dx=0.195*sin(tilt);
    p.x/=cos(tilt);
    dx/=cos(tilt);
    vec2 q=p-vec2(clamp(p.x,min(0.0,dx),max(0.0,dx)),0.0);
    float wall=radiusC(q)-1.0;
    if(wall>pixel*2.0)return bg;
    float r=radiusC(p);
    float g=valueNoise(p*145.0);
    float low=valueNoise(p*11.0);
    vec4 v,tmp;
    vec2 axis,axis2;
    float twist=tilt<0.0 ? 1.84 : 0.0;
    vec2 cut=turnC(twist)*p;
    float h=tissue(cut,v,axis);
    float eps=max(0.0035,pixel*0.65);
    vec2 slope=(vec2(tissue(cut+vec2(eps,0),tmp,axis2),tissue(cut+vec2(0,eps),tmp,axis2))-h)/eps;
    slope=turnC(-twist)*slope;
    axis=turnC(-twist)*axis;
    vec3 n=normalize(vec3(-slope,1.0));
    n.xz=turnC(tilt)*n.xz;
    n.xy=turnC(rot)*n.xy;
    float sun=beam(turnC(rot)*p,phase)*shadow;
    float dye=0.19+1.65*smoothstep(0.23,0.83,valueNoise(cut*3.6+4.0+twist))+0.6*v.z+0.33*low;
    dye*=tilt<0.0 ? 0.84 : 1.0;
    float tau=0.0,T=1.0;
    float angle=0.25*sin(phase);
    float ds=sqrt(1.0+angle*angle)/float(samplesZ);
    for(int i=0;i<samplesZ;i++){
        float z=(float(i)+0.5)/float(samplesZ);
        vec2 sampleXY=p+z*vec2(0.20*angle,0.015*cos(phase));
        float density=valueNoise(vec3(sampleXY*38.0+axis*z*1.5,z*4.0));
        float sigmaT=pigment*dye*(0.28+1.7*density)*mix(0.56,1.18,v.y);
        T=quadratureStep(tau,sigmaT,ds);
    }
    vec3 col=vec3(2.65*T,1.47*pow(T,2.65),0.24*pow(T,3.5))*sun;
    col+=vec3(0.068,0.004,0.002)+vec3(0.35,0.095,0.03)*bell(v.w*39.0);
    float pores=valueNoise(p*86.0);
    float fibre=valueNoise(vec2(r*197.0,12.0*dot(axis,vec2(1.0,2.0))));
    vec3 pith=vec3(1.0,0.65,0.32)*(0.18+0.33*g+0.40*pores+0.34*fibre)*(0.41+sun*0.91);
    pith*=1.0-0.65*smoothstep(0.55,0.8,pores)*smoothstep(0.89,0.94,r);
    vec3 peel=vec3(1.3,0.18,0.009)*(0.4+g)*(0.21+sun*0.48);
    col=mix(mix(pith,peel,smoothstep(0.928,0.962,r+0.017*pores)),col,v.x);
    vec3 key=normalize(vec3(-0.46,0.48,0.91));
    float spec=pow(max(dot(n,key),0.0),38.0);
    col+=vec3(0.85,0.94,1.0)*spec*(0.11+0.71*v.x)*(0.3+low);
    col+=0.35*pow(max(dot(n,normalize(vec3(0.59,0.43,0.55))),0.0),24.0);
    // Unroll the curved flavedo for the oil glands.
    float along=atan(q.y,q.x+0.000001);
    float depth=(p.x-sign(dx)*sqrt(max(0.0,1.0-q.y*q.y)))/dx;
    vec2 skin=vec2(along,0.195*depth);
    vec3 gland=pulp(skin*63.0);
    float pit=bell(gland.x*4.5);
    float gl=valueNoise(skin*134.0);
    float rim=1.0-smoothstep(0.0,0.024,-wall);
    float lift=0.12+1.25*smoothstep(-0.4,0.93,(turnC(rot)*q).y);
    vec3 flank=vec3(0.86,0.092,0.003)*lift*(0.49+gl-0.32*pit)*(1.0-0.68*rim);
    flank+=vec3(1.0,0.49,0.16)*bell(wall*150.0)*(0.4+gl);
    flank+=lift*0.4*bell((gland.x-0.27)*11.0)*gl;
    flank*=0.42+0.58*smoothstep(-0.02,0.42,depth);
    flank+=vec3(0.31,0.19,0.065)*lift*bell((r-1.0)*71.0);
    col=mix(col,flank,smoothstep(0.992,1.006,r));
    col*=sqrt(shadow);
    // CO2 nucleates in patches, with a small shadow underneath each bead.
    vec2 grid=p*32.0;
    vec2 id=floor(grid);
    vec2 seed=hash22(id);
    if(valueNoise(id*0.20)>0.51 && hash12(id+73.0)<0.29){
        vec2 d=fract(grid)-0.3-0.4*seed;
        float size=0.093+0.165*seed.y;
        vec2 uv=turnC(rot)*d/size;
        float br=length(uv);
        float bw=pixel*16.0/size;
        float cover=1.0-smoothstep(0.82-bw,0.98+bw,br);
        col*=1.0-0.51*bell(length(uv-vec2(0.14,-0.27)));
        vec3 bead=col*(1.7-1.62*smoothstep(0.22,0.84,br));
        bead+=vec3(0.72,0.83,0.92)*(0.83*bell((br-0.84)*8.0)+4.5*bell(length(uv-vec2(-0.32,0.46))*4.0));
        col=mix(col,bead,cover);
    }
    if(DEBUG_MODE==5)col=vec3(T*v.x);
    return mix(bg,col,1.0-smoothstep(-pixel,pixel,wall));
}

vec3 bubbles(vec3 c,vec2 p,float t,float scale,float speed,float blur,float pixel){
    p=p*scale+vec2(15.72,4.85);
    p.y-=t*speed;
    vec2 id=floor(p);
    id.y=mod(id.y,speed);
    vec2 h=hash22(id+scale*7.0);
    vec2 q=fract(p)-0.235-h*0.53;
    q.x+=0.06*sin(6.2831853*t+id.y+id.x);
    float rad=0.031+0.113*pow(hash12(id+91.0),2.6);
    float r=length(q)/rad;
    float w=min(0.23/rad-1.0,blur+0.40*pixel*scale/rad);
    float k=smoothstep(0.0,pixel*scale,rad)/(1.0+w*w*3.0);
    if(r<1.0+2.0*w && hash12(id+scale*31.0)<0.49){
        vec2 uv=q/rad;
        float rim=bell((r-0.87)/(0.085+w));
        float shine=bell(length(uv-vec2(-0.36,0.57))/(0.195+w));
        vec3 b=c*(1.13-0.98*smoothstep(0.25,0.83,r));
        b+=vec3(0.75,0.92,1.0)*(rim*(0.22+0.62*abs(uv.y))+4.0*shine+0.7*bell(length(uv-vec2(0.22,-0.68))/(0.21+w)));
        c=mix(c,b,k*(1.0-smoothstep(1.0-w,1.0+w,r)));
    }
    return c;
}
vec3 sceneC(vec2 p,float t,float pixel){
    float phase=6.2831853*t;
    float wave=0.06*sin(phase+2.5*p.x+1.7*p.y);
    float shafts=valueNoise(vec2(3.6*(p.x-0.52*p.y+wave),p.y*0.55));
    vec3 c=vec3(0.014,0.127,0.166)*exp(2.1*p.y)*(0.1+1.48*shafts*shafts);
    c+=vec3(2.25,1.03,0.32)*exp(-2.7*dot(p-vec2(-1.05,1.03),p-vec2(-1.05,1.03)));
    c=bubbles(c,p,t,3.7,9.0,0.46,pixel);
    c=bubbles(c,p,t,12.0,25.0,0.16,pixel);
    if(DEBUG_MODE==5)c=vec3(0.0);
    vec2 front=p-vec2(-0.48,-0.028);
    vec2 back=p-vec2(0.77,0.10);
    float shadow=smoothstep(0.88,1.19,length(front-vec2(0.045,-0.025)));
    c=sliceC(c,back/0.784,phase+0.8,-0.93,-0.43,pixel/0.784,0.14+0.66*shadow);
    c=sliceC(c,front/0.898,phase,0.52,0.38,pixel/0.898,1.0);
    if(DEBUG_MODE==0){
        c=bubbles(c,p,t,8.2,19.0,0.033,pixel);
        c=bubbles(c,p,t,2.65,7.0,0.037,pixel);
    }
    return c;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    float pixel=2.0/iResolution.y;
    vec2 p=(fragCoord-0.5*iResolution.xy)*pixel;
    float t=mod(iTime,3.0)/3.0;
    vec3 c=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 offset=turnC(1.57079633*float(i))*vec2(0.125,0.375);
        vec3 light=sceneC(p+pixel*offset,t,pixel*0.67);
        if(DEBUG_MODE==5){c+=0.25*light;continue;}
        c+=0.25*tonemapAgXPunchy(light/(1.0+0.12*dot(p,p)));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
