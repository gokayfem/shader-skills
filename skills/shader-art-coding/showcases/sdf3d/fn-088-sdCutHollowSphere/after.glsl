// Elf cups • discharge
// @render time=1.05
#define DEBUG_MODE 0
const float CUT=-0.18;
const float WALL=0.046;
float clockPhase;
// Crossfade across the polar seam to keep radial grain continuous.
float striae(vec2 f,float angle,float frequency){
    float blend=smoothstep(2.85,3.14159265,angle);
    return mix(valueNoise(f),valueNoise(f-vec2(6.2831853*frequency,0)),blend);
}
mat2 spin(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
vec3 localCup(vec3 p,float id){
    if(id==1.0){
        p-=vec3(-0.49,0.235,0.04);
        p.xy=spin(-0.13)*p.xy;
        p.yz=spin(-0.18)*p.yz;
    }else{
        p=(p-vec3(1.135,-0.093,-0.31))/0.60;
        p.xy=spin(0.22)*p.xy;
        p.yz=spin(-0.24)*p.yz;
    }
    p.z*=1.12;
    float a=atan(p.z,p.x+0.000001)+id;
    p.y+=min(1.15,dot(p.xz,p.xz))*(0.07*sin(4.0*a)+0.036*cos(7.0*a)+0.014*sin(15.0*a)+0.008*sin(31.0*a)+0.004*sin(61.0*a+1.0));
    p.xz*=1.0+0.041*sin(3.0*a)+0.016*sin(9.0*a+2.0*p.y)+0.006*sin(23.0*a+3.0*p.y);
    return p;
}
float field(vec3 p,float id){
    vec3 q=localCup(p,id);
    return sdCutHollowSphere(q,1.0,CUT,WALL)*(id==1.0?1.0:0.60);
}
float bark(vec2 p){
    return 0.15*valueNoise(p*vec2(2,4))+0.06*valueNoise(p*vec2(5,24))+0.012*valueNoise(p*64.0);
}
vec2 map(vec3 p){
    float a=field(p,1.0),b=field(p,2.0);
    vec2 m=a<b?vec2(a,1):vec2(b,2);
    float g=p.y+0.79+0.12*p.z*p.z-0.031*p.x-bark(p.xz);
    return g<m.x?vec2(g,3):m;
}
vec3 normalAt(vec3 p){
    vec2 e=vec2(0.001,0);
    return normalize(vec3(map(p+e.xyy).x-map(p-e.xyy).x,map(p+e.yxy).x-map(p-e.yxy).x,map(p+e.yyx).x-map(p-e.yyx).x));
}
float shadow(vec3 p,vec3 l){
    float s=1.0,t=0.014;
    for(int i=0;i<32;i++){
        float d=map(p+t*l).x;
        s=min(s,5.0*d/t);
        t+=max(0.008,0.55*d);
        if(s<0.01||t>2.5)break;
    }
    return clamp(s,0.0,1.0);
}
// Sun gaps in a defocused canopy
vec3 woods(vec2 u){
    vec2 v=spin(-0.42)*u;
    float shafts=valueNoise(vec2(6.0*v.x,v.y*0.55));
    float m=valueNoise(2.2*u)+0.24*valueNoise(7.5*u);
    vec3 c=vec3(0.006,0.023,0.029)*(0.6+2.0*m*m+shafts);
    float beam=exp(-1.3*dot(u-vec2(1.31,1.0),u-vec2(1.31,1.0)));
    c+=vec3(0.42,0.36,0.19)*beam*(0.45+shafts);
    for(int i=0;i<66;i++){
        vec3 h=hash33(vec3(i,7,2));
        vec2 q=(h.xy-0.5)*vec2(4.1,2.3);
        float r=0.027+0.185*h.z;
        float d=length(u-q)-r;
        c+=mix(vec3(0.13,0.38,0.33),vec3(1.0,0.78,0.31),h.x)*
           (1.0-smoothstep(-0.018,0.018,d))*(0.058+1.25*beam)*h.y*h.y;
    }
    return c;
}
// Directional texture follows the growth axis on the exterior.
float fibers(vec3 q){
    float a=atan(q.z,q.x+1e-6);
    vec2 f=vec2(108.0*a+1.5*sin(a*13.0+q.y*6.0)+q.y*3.0,q.y*13.0);
    return striae(f,a,108.0)+0.43*striae(f*vec2(2.4,2.2),a,259.2);
}
float pore(vec3 q){
    return valueNoise(q*54.0)+0.5*valueNoise(q*137.0);
}
vec3 skin(vec3 q,vec3 n,float outer,float id){
    vec2 e=vec2(0.003,0);
    vec3 x=q+e.xyy,y=q+e.yxy,z=q+e.yyx;
    vec3 grain=vec3(pore(x),pore(y),pore(z))-pore(q);
    vec3 hairs=vec3(fibers(x),fibers(y),fibers(z))-fibers(q);
    vec3 b=0.67*grain+0.38*outer*hairs;
    b.z*=1.12;
    b.yz=spin(id==1.0?0.18:0.24)*b.yz;
    b.xy=spin(id==1.0?0.13:-0.22)*b.xy;
    return normalize(n+b-n*dot(n,b));
}
vec3 cupLight(vec3 p,vec3 n,vec3 rd,float id,vec3 l,float sh,float ao){
    vec3 q=localCup(p,id);
    float fib=fibers(q),fine=pore(q);
    float a=atan(q.z,q.x+1e-6);
    float veins=striae(vec2(17.0*a,q.y*2.3),a,17.0)+0.48*valueNoise(q*12.0);
    float outer=smoothstep(-0.026,0.012,length(q)-1.0+0.032*(fine-0.7)+0.009*(fib-0.6));
    vec3 b=skin(q,n,outer,id);
    float rim=exp(-10.5*abs(q.y-CUT));
    float key=max(0.0,dot(b,l));
    float view=clamp(-dot(b,rd),0.0,1.0);
    float glancing=pow(1.0-view,3.0);
    float back=clamp(0.56+0.52*dot(normalize(q),l),0.0,1.0);
    vec3 warm=vec3(1,0.77,0.46);
    vec3 fruit=mix(vec3(0.32,0.002,0.001),vec3(1.0,0.042,0.005),clamp(0.36*veins+0.4*fine+0.15*rim,0.0,1.0));
    vec3 fuzz=mix(vec3(0.28,0.055,0.014),vec3(0.92,0.64,0.39),clamp(fib*0.7+0.3*fine,0.0,1.0));
    vec3 base=mix(fruit,fuzz,outer);
    vec3 diffuse=vec3(0.15,0.21,0.26)*(0.45+0.55*n.y)*ao+warm*sh*key*3.1;
    diffuse+=vec3(0.48,0.31,0.18)*max(0.0,dot(b,normalize(vec3(-1,0.4,0.3))))*ao;
    vec3 c=base*diffuse;
    // Light carried across the thin wall, attenuated towards the root.
    c+=vec3(1.0,0.042+rim*0.137,0.004)*(0.084+1.74*back*back)*(0.15+rim+0.38*(1.0-outer))*(0.27+0.49*veins+0.34*fine+0.12*fib);
    c+=warm*glancing*outer*(0.23+2.5*back*back)*fib;
    float h=max(dot(b,normalize(l-rd)),0.0);
    c+=warm*sh*(0.19*pow(h,26.0)+2.3*pow(h,185.0))*(1.0-0.84*outer);
    c+=vec3(0.12,0.16,0.21)*pow(max(0.0,dot(b,normalize(vec3(-0.76,0.69,0.44)))),64.0)*(0.5+fine);
    return c*smoothstep(-0.86,-0.38,p.y);
}
// Several depth planes of lanceolate moss leaves, with a central ridge
// and the occasional taller capsule nodding in the draught.
vec3 moss(vec3 c,vec2 uv,float depth,bool ground){
    for(int j=0;j<15;j++){
        float z=-1.0+float(j)*0.178;
        float visible=ground?smoothstep(-0.58,0.03,z-depth):step(depth,z);
        if(visible==0.0)continue;
        float scale=4.49/(5.09-z);
        vec2 v=uv/scale;
        for(int neighbor=-1;neighbor<=1;neighbor++){
            float cell=floor(v.x*12.0)+float(neighbor);
            vec3 h=hash33(vec3(cell,j,11));
            float x=(cell+0.23+0.54*h.x)/12.0;
            if(length(vec2(x-1.135,z+0.31))<0.398 || length(vec2(x+0.49,z))<0.52)continue;
            float y=-0.698+0.031*x-0.12*z*z-0.315*z+0.09*h.z;
            vec2 p=v-vec2(x,y);
            float blur=0.003+0.034*abs(z-0.16);
            float sun=0.134+0.83*smoothstep(0.86,1.76,abs(x+0.16)+0.48*z);
            float sway=sin(6.283185*clockPhase+2.0*x+z);
            if(h.z>0.94 && (x< -1.34 || x>1.50)){
                float size=0.21+0.42*h.y;
                float t=clamp(p.y/size,0.0,1.0);
                float bend=0.10*(h.x-0.5)+0.011*sway;
                vec2 w=p-vec2(bend*t*t,t*size);
                float stalk=1.0-smoothstep(0.001,0.003+blur,length(w));
                vec2 bud=spin(0.65)*(p-vec2(bend,size));
                float d=length(bud*vec2(1.0,0.46));
                c=mix(c,vec3(0.37,0.20,0.027)*sun*t,visible*stalk*0.7);
                c=mix(c,vec3(0.37,0.12,0.013)*sun*(1.0+2.0*smoothstep(0.006,0.016,d)),visible*(1.0-smoothstep(0.014-blur,0.018+blur,d)));
            }
            for(int k=0;k<5;k++){
                vec3 r=hash33(vec3(cell,j,k+52));
                vec2 q=spin((r.x-0.5)*1.95+0.085*sway)*p;
                float t=clamp(q.y/(0.079+0.133*r.y),0.0,1.0);
                float width=(0.005+0.014*r.z)*sin(3.14159*t);
                float a=abs(q.x+0.013*t*t);
                float d=a-width;
                float mask=(1.0-smoothstep(-blur,blur,d))*smoothstep(0.0,0.14,t)*(1.0-smoothstep(0.89,1.0,t));
                vec3 leaf=mix(vec3(0.012,0.043,0.009),vec3(0.26,0.37,0.038),t*t);
                leaf*=sun*(0.36+r.x+0.35*exp(-a*440.0));
                c=mix(c,leaf,mask*visible);
            }
        }
    }
    return c;
}
vec3 scene(vec2 uv,vec2 lens){
    vec3 ro=vec3(0,1.53,5);
    vec3 f=normalize(vec3(0,-1.53,-5));
    vec3 ray=f*4.6+vec3(uv.x,-uv.y*f.z,uv.y*f.y);
    vec3 offset=vec3(lens.x,-lens.y*f.z,lens.y*f.y);
    ro+=offset;
    vec3 rd=normalize(ray-offset*0.91);
    float t=3.25;
    vec2 m;
    vec3 p;
    for(int i=0;i<215;i++){
        p=ro+t*rd;m=map(p);
        if(m.x<0.00085||t>8.0)break;
        t+=m.x*0.44;
    }
    vec3 c=woods(uv);
    float depth=-4.0;
    if(m.x<0.00085){
        depth=p.z;
        vec3 n=normalAt(p);
        vec3 l=normalize(vec3(1.15,1.1,-1.22));
        float sh=shadow(p+n*0.008,l);
        float ao=clamp(map(p+0.18*n).x/0.18,0.08,1.0);
        if(m.y==3.0){
            float g=valueNoise(p*96.0);
            float green=smoothstep(0.38,0.72,valueNoise(p*6.0)+0.32*g);
            c=mix(vec3(0.093,0.042,0.016),vec3(0.11,0.17,0.031),green)*(0.25+g);
            c*=ao*(0.21+2.8*max(dot(n,l),0.0)*sh);
        }else c=cupLight(p,n,rd,m.y,l,sh,ao);
        if(DEBUG_MODE==2)return 0.5+0.5*n;
    }
    return moss(c,uv,depth,m.y==3.0);
}
vec3 discharge(vec2 uv){
    vec3 mist=vec3(0);
    for(int i=0;i<240;i++){
        vec3 h=hash33(vec3(i,38,99));
        bool small=i>=178;
        float age=(small?fract(clockPhase+0.63):clockPhase)-0.19*h.y-0.13*abs(h.x-0.42);
        float a=clamp(age*1.55,0.0,1.0);
        vec2 x=vec2(-0.46,-0.11)+vec2((h.x-0.5)*(0.45+0.27*a),0.16*(h.y-0.5));
        x+=vec2(0.34*a*a+0.21*sin(7.0*a+3.0*h.y)*a,1.05*a*(1.31-0.48*a)*(0.60+0.69*h.z));
        if(small)x=vec2(0.956,-0.156)+0.63*(x+vec2(0.46,0.11));
        float r=0.003+0.013*abs(h.y-0.5);
        float d=length(uv-x);
        float life=(small?0.53:1.0)*smoothstep(0.01,0.17,age)*(1.0-smoothstep(0.34,0.69,age));
        mist+=vec3(1,0.81,0.47)*life*(0.38*exp(-d*d/(r*r))*0.006/r+0.0026*exp(-82.0*d*d));
    }
    return mist;
}
#define SAMPLES 12
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    clockPhase=fract(iTime/3.0);
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 col=vec3(0);
    vec3 dust=discharge(uv);
    for(int j=0;j<SAMPLES;j++){
        float a=2.39996*float(j);
        vec2 lens=vec2(cos(a),sin(a))*sqrt((float(j)+0.5)/float(SAMPLES));
        vec2 jitter=fract(vec2(0.75488,0.56984)*float(j)+0.5)-0.5;
        vec3 c=scene(uv+2.0*jitter/iResolution.y,lens*0.061);
        col+=tonemapAgXPunchy((c+dust)*1.31/(1.0+0.25*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(col/float(SAMPLES))+ditherTPDF(fragCoord,0),1);
}
