// Last breath | macro study of a banked hardwood fire
// @render time=0.45
#define DEBUG_MODE 0
#define SAMPLES 12
const float aperture=0.012;
const float oxygen=1.0;
const vec3 grid=vec3(12,1.5,12);
const ivec3 count=ivec3(32,10,32);
float phase;

float n(vec2 p){return valueNoise(p)-0.5;}

// Wood fibres bend around a knot. Shrinkage breaks the bark across the grain.
vec2 wood(vec2 p){
    vec2 k=(p-vec2(-0.7,0.25))*vec2(0.52,1.25);
    p.y+=0.35*k.y*exp(-dot(k,k))+0.15*n(p*vec2(0.56,1.1));
    p+=vec2(0.33*n(p*1.8),0.09*n(p*vec2(1.9,3.8)));
    return p+0.059*vec2(n(p*8.0),n(p*vec2(5,12)));
}
// Distances to the first two nuclei and per-flake carbonization.
vec3 splitWood(vec2 p){
    vec2 id=floor(p), f=fract(p);
    vec2 d=vec2(9);
    float seed=0.0;
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){
        vec2 b=vec2(i,j);
        vec3 r=hash32(id+b);
        vec2 v=b+0.13+0.74*r.xy-f;
        float h=dot(v,v);
        if(h<d.x){d.y=d.x; d.x=h; seed=r.z;}
        else d.y=min(d.y,h);
    }
    d=sqrt(d);
    return vec3(d.y-d.x,d.x,seed);
}
vec4 relief(vec2 p){
    vec2 w=wood(p);
    vec3 a=splitWood(w*vec2(0.81,1.87));
    vec3 b=splitWood(w*vec2(1.85,6.8)+3.4);
    float body=0.26*n(p*0.72)+0.12*n(w*vec2(1.4,3.1));
    float fibre=n(w*vec2(4,44));
    float rim=a.x+0.023*fibre+0.026*n(w*30.0);
    float crown=0.125+body+0.24*a.z-0.042*a.y+0.045*n(w*vec2(4,9));
    float fissure=exp(-max(0.0,rim)*16.0);
    float split=exp(-b.x*23.0)*(0.4+0.6*a.z);
    float h=crown-0.34*fissure-0.064*split+0.035*fibre;
    return vec4(h,fissure,split,a.z);
}
float delay(vec2 p){return 1.14*p.x+0.47*p.y-1.8*n(p*0.68);}
float breath(vec2 p){
    float wave=phase-delay(p);
    return oxygen*(0.79+0.34*cos(wave)+0.09*sin(2.0*wave+2.0*n(p*2.0))+0.27*n(p*1.6));
}
vec3 ember(float h){
    h=clamp(h,0.0,1.65);
    float h2=h*h;
    return h2*h2*vec3(7.4,0.85*h2,0.036*h2*h2);
}
// Fine ash plates, striated wall and grazing blue window reflection.
float grain(vec2 w){
    return n(w*vec2(7,80))+0.54*n(w*vec2(24,153))+0.34*n(w*175.0);
}
vec3 surface(vec3 p,vec3 rd,vec4 a){
    vec2 x=p.xz,w=wood(x),e=vec2(0.006,0);
    vec2 slope=vec2(relief(x+e.xy).x-relief(x-e.xy).x,relief(x+e.yx).x-relief(x-e.yx).x);
    float g=grain(w);
    slope+=0.006*vec2(grain(w+e.xy)-grain(w-e.xy),grain(w+e.yx)-grain(w-e.yx));
    vec3 normal=normalize(vec3(-slope.x,2.0*e.x,-slope.y));
    vec3 key=normalize(vec3(-0.32,0.59,0.84));
    float shade=1.0,ao=0.0;
    for(int i=0;i<9;i++){
        float t=0.021*pow(1.62,float(i));
        float rise=relief(x+key.xz*t).x-p.y;
        shade=min(shade,smoothstep(-0.28,0.32,key.y-rise/t));
        ao+=clamp(rise/t,0.0,1.0);
    }
    float pores=smoothstep(0.63,0.85,valueNoise(w*vec2(68,189))+0.18*g);
    float crust=-0.43*pores+n(w*2.8)+0.56*n(w*vec2(6,20))+0.36*n(w*45.0)+0.32*g+0.35*(a.w-0.5);
    float ash=smoothstep(0.005,0.29,crust);
    float occlusion=exp(-0.38*ao-3.2*a.y-1.4*a.z);
    float diffuse=max(0.0,dot(normal,key));
    float sheen=pow(max(dot(normal,normalize(key-rd)),0.0),26.0);
    vec3 coal=mix(vec3(0.015,0.022,0.032),vec3(0.63,0.61,0.58),ash)*((1.0+0.72*g)*(1.0-0.63*pores));
    vec3 c=coal*(vec3(0.19,0.26,0.39)*occlusion+shade*diffuse*vec3(0.96,1.08,1.29));
    c+=vec3(0.34,0.46,0.62)*sheen*shade*(1.0-0.86*ash)*(0.68+g*0.62);
    float heat=breath(x);
    float exposed=clamp(1.87*a.y+0.86*a.z+0.09-0.38*crust,0.0,1.25);
    c+=ember(heat*exposed)*(1.0-0.7*ash);
    c+=vec3(1,0.096,0.009)*heat*heat*(a.y+0.2*a.z)*(0.25+ash);
#if DEBUG_MODE == 2
    return 0.5+0.5*normal;
#endif
    return c;
}
// Integrate incandescent particulate matter only on the open side of the crust.
// Every brick has a local plume density. Clip the last interval again at contact.
vec3 trace(vec3 ro,vec3 rd){
    vec2 bounds=volumeBoxBounds(ro,rd,-grid,grid,30.0);
    float t=bounds.x,T=1.0;
    ivec3 cell,dir;
    vec3 tNext,delta;
    brickDdaInit(ro,rd,t,-grid,grid,count,cell,dir,tNext,delta);
    vec3 light=vec3(0);
    for(int i=0;i<24;i++){
        float stop=min(bounds.y,brickDdaNextT(tNext));
        float hit=stop;
        bool contact=false;
        if(cell.y<8){
            float u=t;
            for(int j=0;j<60;j++){
                vec3 p=ro+u*rd;
                float gap=p.y-relief(p.xz).x;
                if(gap<=0.0){
                    float lo=max(t,u-0.027),hi=u;
                    for(int k=0;k<6;k++){
                        float mid=0.5*(lo+hi);
                        vec3 q=ro+mid*rd;
                        if(q.y>relief(q.xz).x)lo=mid;
                        else hi=mid;
                    }
                    hit=hi;contact=true;break;
                }
                if(u>=stop)break;
                u=min(stop,u+clamp(gap*0.28,0.009,0.027));
            }
        }
        float ds=max(hit-t,0.0);
        vec3 mid=ro+rd*(t+ds*0.5);
        vec2 center=mid.xz;
        float heat=breath(center);
        float density=(0.2+valueNoise((mid+grid)*vec3(count)/(2.0*grid)+vec3(0.18*sin(phase),0.4*cos(phase),0)))*exp(-4.5*max(mid.y,0.0));
        float opacity=1.0-exp(-ds*density*0.112);
        light+=T*opacity*ember(heat);
        T*=1.0-opacity;
        if(contact){
            vec3 pt=ro+rd*hit;
#if DEBUG_MODE == 5
            return vec3(1.0-T)*10.0;
#endif
            return light+T*surface(pt,rd,relief(pt.xz));
        }
        if(stop>=bounds.y)break;
        t=stop;
        brickDdaStep(cell,dir,tNext,delta);
    }
    return light;
}
// Entrained sparks. Each one cools before its launch phase wraps.
vec3 sparks(vec2 uv,vec3 right,vec3 up){
    vec3 radiance=vec3(0);
    for(int i=0;i<32;i++){
        vec3 r=hash33(vec3(i,49,71));
        vec2 x=(r.xy-0.5)*vec2(5.6,2.6);
        vec4 a=relief(x);
        for(int k=1;k<=8;k++){
            vec2 trial=x+vec2(0.0,0.033*float(k));
            vec4 b=relief(trial);
            if(b.y>a.y){a=b;x=trial;}
            if(a.y>0.48)break;
        }
        vec3 start=vec3(x.x,a.x-0.16,x.y);
        vec2 origin=vec2(dot(right,start),dot(up,start))/1.88;
        float age=fract((phase-delay(x))/6.2831853+0.18*(r.z-0.5));
        float intensity=smoothstep(0.08,0.4,a.y)*smoothstep(0.0,0.075,age)*(1.0-smoothstep(0.12,0.52,age));
        float drift=0.38+0.31*sin(age*9.0+float(i));
        vec2 v=uv-origin-vec2(age*drift,age*(1.55+r.x));
        v.x-=v.y*(drift+age*2.79*cos(age*9.0+float(i)))/(1.55+r.x);
        float size=0.0021+0.004*r.z+0.012*age;
        float d=length(v*vec2(1,0.44))/size;
        radiance+=intensity*vec3(1.0,0.26,0.036)*(9.0*exp(-d*d)+0.44*exp(-0.32*d));
    }
    return radiance;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    phase=6.2831853*mod(iTime,3.0)/3.0;
    vec3 axis=normalize(vec3(0.54,-1.36,1));
    vec3 right=normalize(cross(vec3(0,1,0),axis)),up=cross(axis,right);
    vec3 col=vec3(0), flecks=sparks(uv,right,up);
    for(int i=0;i<SAMPLES;i++){
        vec2 q=uv+2.0*(hash22(fragCoord+float(i)*31.0)-0.5)/iResolution.y;
        vec3 target=1.88*(right*q.x+up*q.y)+vec3(0,0.2,0);
        float angle=float(i)*2.4+6.28*hash12(fragCoord);
        vec3 ray=normalize(axis+aperture*(right*cos(angle)+up*sin(angle))*sqrt((float(i)+0.5)/float(SAMPLES)));
        vec3 c=trace(target-10.0*ray,ray);
        col+=tonemapAgXPunchy((c+flecks)*exp(-0.36*dot(q,q)));
    }
    fragColor=vec4(linearToSrgb(col/float(SAMPLES))+ditherTPDF(fragCoord,0),1);
}
