// A macro camera among open barrel sponges. The rims, bores and silty shelf share one distance field.
// @render time=1.0
// @variant DEBUG_MODE=2
#define DEBUG_MODE 0 // 2 normals
const float LANTERN = 1.2;

// The current bends the crown. Use the same local coordinates for the
// distance, pigmentation and pores so the skin follows the living wall.
const float TILE=3.35;
float seabed(vec2 p){
    float bank=exp(-dot(p*vec2(0.65,1.15),p*vec2(0.65,1.15)));
    float rock=gradientNoise(p*2.6)+0.52*gradientNoise(p*6.7)+0.22*gradientNoise(p*17.0);
    return -0.89+0.46*bank+0.225*rock+0.044*gradientNoise(p*27.0)+0.08*sin(2.1*p.x+p.y);
}
// Slice jittered cavities through the entire wall. Their gradient gives
// each aperture a light-facing bevel without an angular texture seam.
vec4 pits(vec3 p){
    vec3 cell=floor(p);
    vec4 best=vec4(1.0,0.0,0.0,0.0);
    for(int i=0;i<8;i++){
        vec3 c=cell+vec3(i&1,(i>>1)&1,i>>2);
        vec3 h=hash33(c);
        vec3 q=p-c-0.81*(h-0.5);
        float r=length(q);
        float d=r-(0.12+0.26*h.y);
        if(d<best.x) best=vec4(d,q/max(r,0.001));
    }
    return best;
}
// Larger inhalant openings dent the actual surface. Warp in object space.
vec4 canals(vec3 q){
    return pits(vec3(14.0,11.0,14.0)*q+0.26*sin(16.0*q.yzx+7.0*q.zxy));
}
struct Barrel {
    float d, lip, side, level;
    vec3 skin;
};
Barrel barrel(vec3 p,vec3 h,float bud){
    float size=bud==0.0?1.0:(bud<0.0?0.58:0.76);
    p.xz-=vec2(bud*0.58,abs(bud)*(0.14-0.07*bud));
    float height=(1.05+0.76*h.z)*size;
    // Subtle osculum contraction travels down the inner collar.
    float breath=0.5+0.5*cos(1.22*iTime+2.7*bud+0.52*sin(iTime*0.61));
    float t=clamp(p.y/height,0.0,1.0);
    float seed=6.28*h.x+3.1*bud;
    float flow=0.013*sin(1.52*iTime+seed*0.38)+0.007*sin(2.2*iTime-p.y);
    p.xz-=vec2(0.265*bud+0.12*(h.y-0.64)*(1.0-abs(bud))+flow,-0.05+0.055*bud+flow*0.36)*t*t;
    float r=length(p.xz);
    float a=atan(p.z,abs(p.x)<1e-7?1e-7:p.x)+seed;
    float folds=sin(7.0*a+2.7*t)+0.52*sin(12.0*a-3.0*t)+0.28*sin(19.0*a+t);
    float radius=size*((0.34+0.12*h.y)*(0.52+0.48*t+0.20*exp(-8.0*t))+0.083*sin(PI*t)
                 +0.021*folds+0.039*sin(3.0*a+t)+0.045*sin(2.0*a+1.6*t));
    float flutes=sin(24.0*a+3.2*sin(5.0*a+t)+2.0*sin(8.0*p.y+3.0*a));
    radius+=size*(0.012*flutes+0.004*sin(34.0*a+2.0*flutes))*(1.0-0.66*t);
    float lip=p.y-height-size*(0.046*sin(a+1.2)+0.048*sin(3.0*a)+0.027*sin(6.0*a+seed)+0.012*sin(11.0*a));
    float wall=size*(0.027+0.064*(1.0-t)+0.005*sin(9.0*a+t));
    radius-=size*0.029*breath*breath*smoothstep(0.76,1.0,t);
    float side=r-radius;
    // Distance to a rounded strip in section. Flatten the bore at its foot.
    float d=length(vec2(side,max(lip,0.0)))-wall;
    d=min(d,max(side-wall,p.y-0.16));
    if(abs(d)<0.066){
        float hole=canals(p).x;
        d+=0.023*gradientNoise(p*14.0)+0.010*gradientNoise(p*39.0)
          +0.015*(1.0-smoothstep(-0.21,0.035,hole))-0.004*exp(-110.0*hole*hole);
    }
    return Barrel(d,lip,side,t,p);
}
vec3 colony(vec2 id){
    if(all(equal(id,vec2(0)))) return vec3(0.87,0.64,0.54);
    vec3 h=hash32(id);
    h.z*=0.52+0.48*smoothstep(1.0,2.0,length(id));
    return h;
}
vec3 localPoint(vec3 p,vec2 id,vec3 h){
    vec2 root=TILE*id+0.34*(h.xy-0.5);
    return p-vec3(root.x,seabed(root)-0.092,root.y);
}
// A patch of star polyps. Offset each crown in its cell and taper
// the free ends of the tentacles. Keep this secondary growth on the bank.
vec3 polyp(vec3 p){
    vec2 cell=floor(p.xz*7.0);
    vec3 h=hash32(cell+41.0);
    vec2 root=(cell+0.5+0.34*(h.xy-0.5))/7.0;
    float coverage=gradientNoise(root*3.1)+0.12*h.z;
    vec2 foot=root-vec2(0.126,0.048);
    float bud=clamp(floor(foot.x/0.58+0.5),-1.0,1.0);
    float gap=length(foot-vec2(bud*0.58,abs(bud)*(0.14-0.07*bud)));
    if(dot(root,root)>3.5 || coverage<0.17 || gap<0.47-0.09*abs(bud)) return vec3(0.3,0,0);
    vec3 q=p-vec3(root.x,seabed(root),root.y);
    float flex=sin(iTime*1.8+root.x*5.0-root.y*3.0);
    float height=0.022+0.058*h.z;
    float v=clamp(q.y/height,0.0,1.0);
    q.x-=0.006*v*v*flex;
    float r=length(q.xz);
    float a=atan(q.z,abs(q.x)<1e-7?1e-7:q.x)+h.x*6.28;
    float tip=0.5+0.5*cos(a*12.0+1.2*v);
    float cap=q.y-height-0.023*tip*smoothstep(0.013,0.022,r);
    float radius=(0.011+v*v*(0.012+0.015*tip))*(0.66+0.34*h.z);
    float d=max(r-radius,cap);
    d=max(d,min(0.016-r,0.012+q.y-height));
    return vec3(d,r,tip);
}
vec2 shelfField(vec3 p,bool marching){
    vec2 id=floor(p.xz/TILE+0.5);
    vec3 h=colony(id),q=localPoint(p,id,h);
    vec2 best=vec2(0.51*(p.y-seabed(p.xz)),0.0);
    if(best.x<0.15 && dot(p.xz,p.xz)<4.0){
        float flower=0.43*polyp(p).x;
        vec2 margin=(0.5-abs(fract(p.xz*7.0)-0.5))/7.0;
        if(flower<best.x) best=vec2(flower,4.0);
        if(marching) best.x=min(best.x,min(margin.x,margin.y)+0.003);
    }
    for(int j=-1;j<=1;j++){
        if(j!=0 && h.z<0.74 && dot(id,id)>0.0) continue;
        float d=barrel(q,h,float(j)).d*0.44;
        if(d<best.x) best=vec2(d,2.0+float(j));
    }
    vec2 edge=0.5*TILE-abs(p.xz-TILE*id);
    if(marching) best.x=min(best.x,min(edge.x,edge.y)+0.034);
    return best;
}
vec2 shelfField(vec3 p){ return shelfField(p,false); }
vec3 normalAt(vec3 p,float eps){
    vec2 e=vec2(eps,0.0);
    return normalize(vec3(shelfField(p+e.xyy).x-shelfField(p-e.xyy).x,
                          shelfField(p+e.yxy).x-shelfField(p-e.yxy).x,
                          shelfField(p+e.yyx).x-shelfField(p-e.yyx).x)+vec3(0,1e-8,0));
}
float visibility(vec3 p,vec3 l){
    float v=1.0,s=0.012;
    for(int i=0;i<30;i++){
        float d=shelfField(p+s*l).x;
        v=min(v,6.0*d/s);
        s+=clamp(d,0.006,0.063);
        if(v<0.01||s>2.3)break;
    }
    return clamp(v,0.0,1.0);
}
float caustics(vec3 p){
    vec2 q=3.4*(p.xz+vec2(0.64,0.31)*p.y);
    float t=iTime*0.48;
    q+=0.73*sin(q.yx*1.41+t)+0.36*sin(2.62*q+vec2(-t,t));
    float f=sin(q.x+t)+sin(1.4*q.y-t)+0.6*sin(q.x+q.y);
    return exp(-5.0*abs(f));
}
vec3 shade(vec3 p,vec3 n,vec3 rd,float mat,float px){
    vec3 l=normalize(vec3(-0.86,1.0,-0.35));
    float shadow=visibility(p+0.006*n,l);
    float ao=clamp(0.12+1.48*shelfField(p+0.16*n).x/0.16,0.1,1.0);
    float grain=gradientNoise(p*14.0);
    vec3 base;
    vec3 glow=vec3(0);
    vec3 scatter=vec3(0);
    vec3 bump=gradientNoiseD(p*78.0).yzw*0.52;
    float textureLight=1.0;
    if(mat>3.5){
        vec3 flower=polyp(p);
        float fringe=smoothstep(0.013,0.026,flower.y);
        base=mix(vec3(0.42,0.105,0.045),vec3(0.73,0.47,0.12),fringe);
        glow=vec3(0.43,0.22,0.05)*fringe*flower.z*max(0.0,n.y);
        bump*=0.16;
    }else if(mat<0.5){
        vec4 gravel=pits(p*21.0);
        vec4 sand=gradientNoiseD(p*147.0);
        float algae=gradientNoise(p*4.8)+0.46*gradientNoise(p*17.0);
        float flecks=1.0-smoothstep(-0.05,0.10,gravel.x);
        base=mix(vec3(0.036,0.049,0.06),vec3(0.134,0.094,0.089),
                 smoothstep(-0.21,0.34,gradientNoise(p*4.5)+grain*0.5));
        base=mix(base,vec3(0.18,0.066,0.074),smoothstep(0.06,0.23,algae+grain*0.25));
        base=mix(base,vec3(0.073,0.139,0.099),smoothstep(0.16,0.38,-algae));
        base+=vec3(0.16,0.13,0.085)*flecks;
        bump+=0.53*sand.yzw+flecks*gravel.yzw;
        textureLight=0.88+0.78*sand.x;
    }else{
        vec2 id=floor(p.xz/TILE+0.5);
        vec3 h=colony(id);
        Barrel b=barrel(localPoint(p,id,h),h,mat-2.0);
        vec3 q=b.skin;
        float inner=1.0-smoothstep(-0.025,0.001,b.side);
        float lip=exp(21.0*min(0.0,b.lip));
        float mottle=gradientNoise(q*6.0)+0.5*gradientNoise(q*21.0);
        vec4 a=canals(q), f=pits(q*46.0+0.28*sin(35.0*q.zxy));
        float large=1.0-smoothstep(-0.14,0.06,a.x);
        float fine=1.0-smoothstep(-0.17,0.10,f.x);
        float ridge=exp(-90.0*a.x*a.x);
        vec4 fiber=gradientNoiseD(q*113.0);
        bump=-0.47*ridge*a.yzw-0.73*exp(-54.0*f.x*f.x)*f.yzw
            +0.39*fiber.yzw+0.28*gradientNoiseD(q*46.0).yzw;
        textureLight=(1.0-0.86*large)*(1.0-0.81*fine)*(1.0+0.42*ridge+0.69*fiber.x);
        float dye=clamp(h.x+0.36*(mat-2.0)+0.33*mottle,0.0,1.0);
        base=mix(vec3(0.32,0.026,0.25),vec3(0.96,0.16,0.032),dye*dye);
        base*=0.53+0.54*b.level+0.56*mottle;
        // Pale spicules cluster around pore margins and in the crown.
        float spicules=smoothstep(0.23,0.46,fiber.x+0.13*mottle);
        base+=vec3(0.94,0.49,0.17)*(0.105*ridge+spicules*(0.21+0.42*lip));
        base=mix(base,vec3(0.99,0.46,0.19),0.52*lip);
        ao*=mix(1.0,0.09+0.87*lip,inner)*(0.52+0.48*smoothstep(0.0,0.42,b.level));
        // A thin collar transmits more amber light than the thick foot.
        // Probe the light side just beyond the wall for occluders.
        float thin=smoothstep(0.32,1.0,b.level);
        float through=clamp(11.0*shelfField(p+0.19*l).x,0.0,1.0);
        scatter=vec3(1.0,0.165,0.045)*through*thin*(0.13+0.34*lip)
               *max(0.0,-dot(l,n))*(1.0+0.76*caustics(p));
        glow=LANTERN*mix(vec3(1.0,0.18,0.24),vec3(1.0,0.51,0.13),dye)
             *lip*(0.21+0.76*max(n.y,0.0)+0.34*mottle+0.14*ridge);
    }
    vec3 N=normalize(n+(bump-n*dot(n,bump))*(1.0-smoothstep(0.004,0.018,px)));
    float key=max(0.0,0.24+0.76*dot(N,l))*shadow*(0.88+1.25*caustics(p));
    float rim=pow(1.0-clamp(dot(n,-rd),0.0,1.0),3.0);
    vec3 ambient=vec3(0.395,0.435,0.56)+vec3(0.13,0.21,0.25)*N.y;
    // Cool fill from the open water lights the lee side of the bank.
    vec3 fill=normalize(vec3(0.74,0.63,0.45));
    float open=clamp(7.5*shelfField(p+0.235*fill).x,0.0,1.0);
    ambient+=vec3(0.38,0.61,0.72)*max(dot(N,fill),0.0)*open*(mat<0.5?2.5:0.46);
    vec3 col=base*(ambient*ao+vec3(2.88,3.12,2.86)*key)+glow+scatter;
    col+=vec3(0.34,0.72,0.78)*(0.07*rim*ao+0.38*key*pow(max(dot(N,(l-rd)/max(length(l-rd),0.001)),0.0),16.0));
    return col*textureLight;
}
// Suspended grains trace the upward jet before bending with the current.
// Fade the ends of each path so recycling is invisible.
float outflow(vec3 ro,vec3 rd,float depth){
    vec3 source=-localPoint(vec3(0),vec2(0),colony(vec2(0)))+vec3(0,1.335,-0.05);
    float light=0.0;
    for(int i=0;i<21;i++){
        vec3 h=hash33(vec3(i,27,12));
        float age=fract(0.23*iTime+h.z);
        vec3 q=source+vec3(0.32*(h.x-0.5),age*0.67,0.32*(h.y-0.5));
        q.x+=0.36*age*age+0.038*sin(5.0*age+4.0*h.y+iTime);
        vec3 v=q-ro;
        float dist=dot(rd,v);
        vec3 perp=v-rd*dist;
        float w=0.0034+0.003*h.x;
        light+=exp(-dot(perp,perp)/(w*w))*smoothstep(0.0,0.15,age)
            *(1.0-smoothstep(0.58,0.95,age))*smoothstep(dist,dist+0.018,depth);
    }
    return light;
}
vec3 snow(vec3 ro,vec3 rd,float depth){
    float sum=0.0;
    for(int i=0;i<12;i++){
        float z=(ro.z-1.36+float(i)*0.39)/max(-rd.z,0.12);
        vec3 p=ro+rd*z;
        vec2 q=3.1*(p.xy-vec2(0.054,-0.023)*iTime+0.034*sin(p.yx*3.1+z+iTime));
        vec3 h=hash33(vec3(floor(q),float(i)));
        vec2 v=fract(q)-0.16-0.68*h.xy;
        float w=0.006+0.004*z+0.013*abs(z-1.78);
        sum+=exp(-dot(v,v)/(w*w))*pow(h.z,5.0)*0.44/(1.0+0.15*z*z)*smoothstep(z,z+0.2,depth);
    }
    return vec3(0.51,0.94,1.0)*sum;
}
vec3 sampleShelf(vec2 fragCoord,vec2 lens){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(0.85+0.10*sin(0.38*iTime),2.11+0.04*sin(iTime*0.52),2.59+0.055*sin(0.32*iTime));
    vec3 target=vec3(0.18,0.25,0);
    mat3 frame=cameraMatrix(ro,target,-0.09);
    vec3 rd=cameraRay(frame,uv,2.72);
#if DEBUG_MODE == 0
    vec3 focus=ro+rd*((length(target-ro)-0.51)/dot(rd,frame[2]));
    ro+=frame*vec3(lens*0.017,0);
    rd=normalize(focus-ro);
#endif
    float rays=gradientNoise(vec2(14.0*rd.x+7.0*rd.y,iTime*0.25))+0.32*gradientNoise(vec2(52.0*rd.x+26.0*rd.y,iTime*0.42));
    rays+=0.64*gradientNoise(vec2(4.0*rd.x+2.0*rd.y,iTime*0.17));
    vec3 water=mix(vec3(0.004,0.018,0.044),vec3(0.048,0.63,0.77),
        exp(min(0.0,3.5*rd.y-1.37*rd.x-0.61))*(0.93+0.65*rays));
    vec3 col=water,n=vec3(0);
    float t=0.03;
    for(int i=0;i<172;i++){
        vec3 p=ro+t*rd;
        vec2 hit=shelfField(p,true);
        if(hit.x<0.00042+0.00022*t){
            n=normalAt(p,0.002+0.0006*t);
            vec3 lit=shade(p,n,rd,hit.y,t/iResolution.y);
            if(hit.y>0.5 && hit.y<3.5 && dot(p.xz,p.xz)>2.8)
                lit*=0.18;
            col=mix(water,lit,beerTransmittance(vec3(0.82,0.53,0.43),max(t-2.80,0.0)+1.42*smoothstep(3.85,6.2,t)));
            break;
        }
        t+=hit.x;
        if(t>11.0)break;
    }
    col+=snow(ro,rd,t)+vec3(0.38,0.72,0.68)*outflow(ro,rd,t);
    col*=1.0-0.13*min(dot(uv,uv),5.0);
#if DEBUG_MODE == 2
    col=0.5+0.5*n;
#endif
    return tonemapNeutral(col);
}

void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 sum=vec3(0);
    for(int i=0;i<8;i++){
        float angle=2.39996*float(i);
        vec2 lens=sqrt((float(i)+0.5)/8.0)*vec2(cos(angle),sin(angle));
        vec2 offset=fract(vec2(0.625,0.125)*float(i)+0.0625)-0.5;
        sum+=sampleShelf(fragCoord+offset,lens);
    }
    fragColor=vec4(linearToSrgb(sum*0.125),1.0);
}
