// King tide | Pecten
// @render time=0.35
#define DEBUG_MODE 0
#define AA 2
const float probe=0.125;
float phase;
vec2 tide;

vec3 fan(vec3 p){
    float a=atan(p.x,max(p.y,0.00001));
    float r=length(p.xy);
    float w=48.0*a+0.54*sin(8.0*a)+0.28*sin(17.0*a+2.0*r)+0.4*r;
    return vec3(a,r,w);
}
float margin(vec3 f){
    return 1.65-0.32*f.x*f.x+0.026*cos(f.z)+0.012*sin(11.0*f.x)
        +0.005*sin(f.z*2.0+0.8)+0.003*sin(f.z*3.0);
}
vec2 map(vec3 p){
    vec3 f=fan(p);
    float r=f.y;
    float rim=margin(f);
    float u=clamp(r/rim,0.0,1.0);
    float rib=cos(f.z);
    float flute=0.029*r*(rib-0.14*cos(2.0*f.z));
    float z=0.49*sin(1.92*r)*cos(1.32*f.x)+flute;
    float wall=mix(0.096,0.016,u)+min(r,rim)*0.008*rib;
    float edge=max(r-rim,0.44*abs(p.x)-p.y+0.028+0.038*sin(6.1*p.x)+0.12*smoothstep(0.82,1.24,abs(p.x)));
    float bevel=min(wall*0.75,0.011);
    vec2 d=vec2(abs(p.z-z)-wall,edge)+bevel;
    return vec2(length(max(d,0.0))+min(max(d.x,d.y),0.0)-bevel,1);
}
// A moving focus from a wave crest, in the plane of the valve
float pool(vec2 q){
    float x=q.x-0.45*q.y+0.18*sin(q.y*5.0+phase)+0.8*tide.x;
    float v=valueNoise(q*2.7+tide*0.41);
    return 0.037+2.15*exp(-4.2*x*x)+0.26*v*v+0.57*exp(-24.0*abs(v-0.55));
}
vec3 water(vec2 uv){
    float x=uv.x-0.56*uv.y;
    float shaft=valueNoise(vec2(4.0*x,0.54*uv.y)+tide*0.14);
    float glow=exp(-1.4*dot(uv-vec2(0.9,1),uv-vec2(0.9,1)));
    vec3 c=vec3(0.002,0.009,0.016)+vec3(0.045,0.33,0.37)*
        (0.11+glow)*(0.1+shaft*shaft*1.6)*smoothstep(-0.92,0.98,uv.y);
    for(int i=0;i<4;i++){
        float j=float(i);
        vec2 grid=uv*(4.0+5.5*j)+j*21.3+0.19*tide*vec2(0.7,1.0)+0.07*sin(phase+3.0*j);
        vec2 id=floor(grid);
        vec2 off=grid-id-0.5+(0.29+0.12*j)*(hash22(id)-0.5);
        float h=hash12(id+13.7);
        float d=length(off);
        float rad=mix(0.29,0.029,j/3.0)*h;
        c+=vec3(0.36,0.74,0.71)*pow(h,14.0)*(0.02+glow)*
            (1.0-smoothstep(rad*0.48,rad+0.052,d))*(0.09+j*0.13);
    }
    return c;
}
float bed(vec2 q){
    return -0.66-0.075*q.x+0.082*valueNoise(vec2(q.x*4.0,1.7))+0.02*valueNoise(q*26.0);
}
// Layered shingle. Compare projected heights so adjacent grains bury each other.
vec4 shingle(vec2 q,float y){
    float hmax=-0.02;
    vec3 normal=vec3(0,1,0);
    vec2 key=vec2(0);
    float size=0.0;
    for(int i=0;i<3;i++){
        float j=float(i);
        float scale=0.029+0.044*j*j;
        vec2 g=q*vec2(1.0,1.52)/scale+17.42*j;
        vec2 base=floor(g);
        for(int x=-1;x<=1;x++)for(int z=-1;z<=1;z++){
            vec2 k=base+vec2(x,z);
            vec2 center=k+0.5+0.77*(hash22(k)-0.5);
            float seed=hash12(k+2.8);
            float r=0.35+0.49*seed;
            vec2 v=g-center;
            v.y+=v.x*(hash12(k-3.5)-0.5);
            v.x*=0.86+0.53*hash12(k+9.0);
            float d=r*r-dot(v,v);
            if(d<=0.0 || seed<0.34*j)continue;
            vec2 origin=(center-17.42*j)*scale/vec2(1.0,1.52);
            if(origin.y>bed(origin)-0.06*scale)continue;
            float h=(sqrt(d)-0.29*j)*scale;
            if(h>hmax){
                hmax=h;
                key=k;
                normal=normalize(vec3(v.x,v.y*1.23,sqrt(d)));
                size=scale;
            }
        }
    }
    float mineral=hash12(key+4.3);
    float mottling=valueNoise(q*79.0)+0.5*valueNoise(q*216.0);
    vec3 n=normalize(normal+0.23*(vec3(mottling,valueNoise(q*100.0),0)-vec3(0.75,0.5,0)));
    float shade=0.12+0.88*smoothstep(-0.011,0.039,hmax);
    float shadow=0.12+0.88*smoothstep(0.04,0.54,length((q-vec2(-0.18,-0.65))*vec2(0.68,1.42)));
    vec3 stone=mix(vec3(0.038,0.083,0.089),vec3(0.56,0.32,0.152),pow(mineral,3.0));
    stone*=0.36+0.83*mottling;
    float l=max(0.0,dot(n,normalize(vec3(0.62,0.76,-0.16))));
    float s=pow(max(0.0,dot(n,normalize(vec3(0.51,0.72,0.52)))),17.0);
    vec3 c=shade*(stone*vec3(0.12,0.23,0.31)+shadow*(0.13+pool(q)*0.53)*(stone*l+vec3(0.76,0.97,1.0)*s*0.55));
    return vec4(c,max(size,-y));
}
vec4 gravel(vec2 q,float y){
    if(y>0.19)return vec4(0);
    vec4 g=shingle(q,y);
    float blur=smoothstep(0.04,0.39,-y);
    if(blur>0.0){
        for(int i=1;i<25;i++){
            float a=float(i)*2.4;
            vec2 d=vec2(cos(a),sin(a))*sqrt(float(i))*0.0037*blur;
            g.rgb+=shingle(q+d,y+d.y).rgb;
        }
        g.rgb/=25.0;
    }
    return g;
}
vec3 shell(vec3 p,vec3 n,vec3 rd,vec2 uv){
    vec3 f=fan(p);
    float lip=1.0-smoothstep(0.0,0.017,margin(f)-f.y);
    float t=sdfThickness(p,n,probe);
    float rib=cos(f.z);
    // Concentric accretion fronts interrupted by pigment laid down along the mantle.
    float age=f.y/(1.65-0.32*f.x*f.x+0.013*sin(11.0*f.x))+0.004*rib;
    age+=0.0025*valueNoise(p.xy*59.0)+0.005*valueNoise(p.xy*15.0);
    float ring=valueNoise(vec2(f.x*4.0,age*34.0));
    float grain=valueNoise(vec2(f.x*290.0,age*18.0));
    float fleck=valueNoise(vec2(f.x*53.0,age*42.0+grain));
    float stripes=sin(age*74.0+sin(17.0*age)+0.85*ring);
    float milk=smoothstep(0.54,0.78,0.34*fleck+0.29*ring+0.11*stripes+0.105*valueNoise(vec2(f.x*7.0,age*13.0))+0.21*grain+0.13*rib);
    float pores=valueNoise(p.xy*180.0);
    float lines=cos(675.0*age+ring*5.0);
    vec3 pigment=mix(vec3(0.15,0.005,0.017),vec3(0.93,0.21,0.038),0.41+0.35*stripes);
    pigment=mix(pigment,vec3(0.94,0.74,0.48),max(milk,lip*0.69));
    pigment*=0.56+0.43*grain+0.16*pores+0.11*lines;
    vec3 radial=vec3(sin(f.x),cos(f.x),0);
    vec3 b=normalize(n+radial*(0.059*lines+0.064*(pores-0.5))+vec3(radial.y,-radial.x,0)*0.1*(grain-0.5));
    vec3 l=normalize(vec3(-0.74,0.63,0.26));
    float diffuse=max(0.0,dot(l,b));
    float occ=0.61+0.34*rib;
    float beam=pool(uv);
    vec3 c=pigment*(vec3(0.064,0.16,0.23)*occ+diffuse*vec3(0.53,0.62,0.68)*occ);
    float trans=pow(1.0-t,2.6);
    c+=beam*trans*vec3(4.8,1.22,0.24)*(vec3(0.055,0.026,0.01)+pigment);
    vec3 ref=reflect(rd,b);
    float sky=pow(max(0.0,ref.y),6.0);
    c+=vec3(0.24,0.58,0.74)*sky*0.24*occ;
    c+=vec3(0.94,0.89,0.74)*pow(max(dot(ref,l),0.0),44.0)*occ*0.77;
    // Narrow surface reflection across the crest of each flute.
    float sheen=exp(-42.0*pow(abs(ref.x+0.31*ref.y-0.14),2.0));
    c+=vec3(0.32,0.52,0.62)*sheen*smoothstep(0.17,0.95,ref.y)*(0.31+pores)*occ;
    c*=smoothstep(-0.065,0.27,uv.y-bed(uv));
#if DEBUG_MODE == 5
    c=vec3(t);
#endif
    return c;
}
vec3 scene(vec2 uv){
    float y=uv.y-bed(uv);
    vec4 stones=gravel(uv,y);
    if(stones.a>0.0)return stones.rgb;
    vec2 q=uv-vec2(-0.05,-0.80);
    q=mat2(0.979,0.205,-0.205,0.979)*q;
    vec3 rd=normalize(vec3(0.29,-0.09,-1.0));
    vec3 ro=vec3(q.x/0.96,q.y,0)-rd*2.0;
    vec3 hit=raymarch(ro,rd,1.28,2.25,0.32);
    if(hit.x<0.0)return water(uv);
    vec3 p=ro+rd*hit.x;
    return shell(p,calcNormal(p,0.0014),rd,uv);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.0);
    tide=vec2(sin(phase),cos(phase));
    vec3 c=vec3(0);
    for(int i=0;i<AA;i++)for(int j=0;j<AA;j++){
        vec2 uv=(2.0*(fragCoord+(vec2(i,j)+0.5)/float(AA)-0.5)-iResolution.xy)/iResolution.y;
        c+=tonemapAgX(scene(uv)*1.22/(1.0+0.29*dot(uv,uv)));
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
