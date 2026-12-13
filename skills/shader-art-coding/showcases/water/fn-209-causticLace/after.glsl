// Ember shoal | raking morning light, submerged macro
// @render time=1.2
#define DEBUG_MODE 0
const vec2 center=vec2(-0.16,0.02);
const float viewSlope=1.02;
const float scale=0.921;
vec2 turn(float a){return vec2(cos(a),sin(a));}
float sq(float a){return a*a;}
float dome(float a){return sqrt(max(0.0,1.0-a*a));}

// Local coordinate frame follows each arm's longitudinal ridge.
vec3 body(vec2 p){
    p-=center;
    float d=length(p)-0.233;
    vec2 local=vec2(0.0);
    float nearest=2.0;
    for(int i=0;i<5;i++){
        float k=float(i);
        vec2 dir=turn(0.60+k*1.256637+0.09*sin(k*4.0));
        vec2 q=vec2(dot(p,dir),dot(p,vec2(-dir.y,dir.x)));
        float end=0.84+0.075*cos(k*8.0);
        float u=clamp(q.x,0.0,end);
        q.y-=sin(5.1*u+k*3.7)*0.21*u*u;
        float radius=0.187-0.155*u/end;
        float arm=length(vec2(q.x-u,q.y))-radius;
        if(arm<nearest){nearest=arm;local=vec2(u/end,q.y);}
        float h=max(0.112-abs(d-arm),0.0);
        d=min(d,arm)-h*h/0.448;
    }
    return vec3(d,local);
}
float relief(float d){
    // Continuous at the substrate, with a steep rolled margin.
    float v=max(0.0,-d);
    return 0.305*sqrt(v)+0.023*smoothstep(0.0,0.009,v);
}
float sand(vec2 p){
    float a=9.0*p.x+5.7*p.y+3.3*valueNoise(p*1.8)+0.7*valueNoise(p*4.2);
    float w=sin(a)+0.36*sin(2.0*a+0.55);
    return (0.046*w+0.018*(valueNoise(9.0*p)-0.5))*smoothstep(0.28,1.18,length(p-center));
}
// xy from nearest granule, z its pigment seed
vec3 grain(vec2 p){
    vec2 cell=floor(p);
    vec3 best=vec3(3.0);
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
        vec2 id=cell+vec2(x,y);
        vec2 r=hash22(id);
        vec2 v=p-id-0.085-0.83*r;
        if(dot(v,v)<dot(best.xy,best.xy))best=vec3(v,r.y);
    }
    return best;
}
float base(vec2 p){
    return sand(p)+relief(body(p).x);
}
// Unroll the shoulder onto a longer arc for pigment and ossicle placement.
vec2 mantle(vec2 p,vec3 b){
    vec2 v=p-center;
    vec2 axis=v/max(0.001,length(v));
    float swell=0.67*max(0.0,0.128-relief(b.x));
    float tip=smoothstep(0.92,1.0,b.y);
    return p+swell*((0.17+tip)*axis+vec2(-axis.y,axis.x)*smoothstep(0.0,0.064-0.036*b.y,abs(b.z))*sign(b.z));
}
float skin(vec2 p){
    vec3 b=body(p);
    vec2 m=mantle(p,b);
    float a=length(grain(m*63.0).xy);
    float w=0.0038*dome(a*2.4)+0.007*dome(length(grain(m*22.0).xy)*3.7);
    return sand(p)+relief(b.x)+w+0.0015*valueNoise(m*155.0);
}
// Sparse limestone chips, partially buried in the troughs.
vec4 shingle(vec2 p,float freq){
    vec2 id=floor(p*freq);
    vec2 seed=hash22(id+23.0);
    vec2 v=fract(p*freq)-0.32-0.36*seed;
    vec2 u=turn(seed.y*12.0);
    vec2 q=vec2(dot(v,u),dot(v,vec2(-u.y,u.x)));
    q.y*=1.15+seed.x;
    float r=length(q)/(0.07+0.20*seed.x);
    r+=0.22*(valueNoise(p*freq*14.0)-0.5);
    float h=dome(r)*smoothstep(0.4,0.69,hash12(id+9.5))*seed.x;
    return vec4(q,r,h);
}
float rubble(vec2 p){
    return 0.033*shingle(p,5.2).w+0.012*shingle(p,13.6).w;
}
float floorZ(vec2 p){
    return sand(p)+rubble(p)+0.0025*valueNoise(85.0*p);
}
vec3 starColor(vec2 p,vec3 b){
    p=mantle(p,b);
    vec3 g=grain(p*63.0);
    float dots=length(g.xy);
    vec3 large=grain(p*22.0);
    float plate=length(large.xy);
    float region=valueNoise(p*13.0)+0.45*valueNoise(30.0*p);
    vec3 c=mix(vec3(0.195,0.003,0.001),vec3(0.99,0.087,0.005),smoothstep(0.2,1.22,region));
    c*=0.35+0.77*dome(dots*2.15);
    float row=abs(b.z)/(0.19-0.15*b.y);
    float mark=smoothstep(0.72,0.87,row)*smoothstep(0.19,0.34,b.y);
    float spine=1.0-smoothstep(0.10,0.205,plate);
    float crown=1.0-smoothstep(0.055,0.19,row);
    c*=1.0-0.65*(1.0-smoothstep(0.25,0.39,plate));
    c=mix(c,vec3(1.0,0.53,0.19),spine*(0.35+0.65*large.z));
    c=mix(c,vec3(1.0,0.63,0.24),max(0.61*mark,0.36*crown)*dome(2.2*dots));
    return c*(0.75+0.46*valueNoise(185.0*p));
}
vec3 sediment(vec2 p){
    vec3 g=grain(93.0*p);
    float r=length(g.xy);
    vec3 c=mix(vec3(0.225,0.142,0.078),vec3(0.71,0.58,0.405),smoothstep(0.05,0.83,g.z+0.32*valueNoise(p*6.2)));
    c*=0.74+0.36*dome(1.98*r);
    c*=0.6+0.69*valueNoise(226.0*p);
    float h=rubble(p);
    vec3 stone=mix(vec3(0.075,0.05,0.031),vec3(0.83,0.66,0.45),smoothstep(0.3,0.76,valueNoise(p*15.0)));
    return mix(c,stone*(0.53+0.84*valueNoise(120.0*p)),smoothstep(0.0001,0.004,h));
}
float current(vec2 p,float t,float fp){
    vec2 q=p*3.65+0.22*turn(t);
    q+=0.29*sin(2.1*q.yx+0.59*turn(t+0.7))+0.113*sin(3.2*q+q.yx+turn(t));
    vec2 v=mat2(0.44,0.898,-0.898,0.44)*q+0.28*turn(-t);
    float a=causticLace(q,0.94*sin(t),3.65*fp);
    float b=causticLace(v,0.8*cos(t),3.65*fp);
    float haze=causticLace(q,0.94*sin(t),0.108)+causticLace(v,0.8*cos(t),0.108);
    return 0.65*haze+0.95*a+0.70*b+2.8*a*b;
}
// Fine suspended flakes move with the same reversing surge. Integrate
// their highlights over a soft disk (well in front of the focal plane).
float motes(vec2 uv,float t){
    vec2 s=uv*5.2;
    s+=vec2(0.31*sin(t+0.51*uv.y),0.11*cos(t+uv.x));
    vec2 id=floor(s);
    vec2 seed=hash22(id-17.3);
    vec2 d=fract(s)-0.12-0.76*seed;
    float r=length(d)/(0.019+0.079*seed.y);
    return (1.0-smoothstep(0.22,1.0,r))*smoothstep(0.61,0.99,seed.x)
           *(0.5+0.46*sin(t*2.0+seed.x*84.0));
}
vec3 photo(vec2 uv,float t,float px){
    float depth=1.0/(1.0-0.19*uv.y);
    vec2 foot=scale*uv*vec2(1.0,1.43)*depth;
    vec2 slope=vec2(0.0,viewSlope)-0.204*foot;
    float z=0.27;
    // Descend through a continuous height surface, then bracket the first hit.
    for(int i=0;i<64;i++){
        vec2 v=foot+z*slope;
        float bed=sand(v);
        float surface=bed+relief(body(v).x);
        if(z<bed+0.05)surface=max(surface,floorZ(v));
        if(z<=surface)break;
        z-=0.0055;
    }
    float dz=0.00275;
    for(int i=0;i<6;i++){
        vec2 probe=foot+(z+dz)*slope;
        if(z+dz<=max(base(probe),floorZ(probe)))z+=dz;
        dz*=0.5;
    }
    vec2 p=foot+slope*z;
    vec3 b=body(p);
    bool hit=b.x<0.0 && base(p)>floorZ(p);
    vec2 e=vec2(0.0022,0.0);
    vec3 n,albedo;
    float ao=1.0,shadow=1.0;
    if(hit){
        n=normalize(vec3(skin(p-e.xy)-skin(p+e.xy),skin(p-e.yx)-skin(p+e.yx),2.0*e.x));
        albedo=starColor(p,b);
    }else{
        n=normalize(vec3(floorZ(p-e.xy)-floorZ(p+e.xy),floorZ(p-e.yx)-floorZ(p+e.yx),2.0*e.x));
        albedo=sediment(p);
        ao=1.0-0.93*exp(-19.0*b.x);
    }
    vec3 sun=normalize(vec3(-1.12,1.02,1.0));
    for(int i=1;i<=28;i++){
        float h=0.0025*float(i)+0.00029*sq(float(i));
        vec2 s=p+sun.xy*h/sun.z;
        float obstacle=base(s);
        if(!hit && h<0.052)obstacle+=rubble(s);
        shadow=min(shadow,smoothstep(-0.13,0.23,(z+h-obstacle+0.0015)/h));
    }
    vec2 q=p-sun.xy*z/sun.z;
    float lace=current(q,t,px*depth);
    float windowLight=exp(-1.86*sq(q.x*0.63+q.y*0.85-0.15+0.09*sin(t))-0.49*dot(q,q));
    windowLight*=smoothstep(0.08,0.59,valueNoise(1.36*q+1.1+0.095*turn(t))+0.22);
    vec3 ambient=vec3(0.035,0.127,0.17)*ao*(0.51+0.49*n.z);
    float facing=max(0.0,dot(n,sun));
    float spec=pow(max(0.0,dot(n,normalize(sun+normalize(vec3(-slope,1.0))))),26.0);
    vec3 energy=vec3(1.23,1.35,1.08)*shadow*windowLight*(0.77+3.4*lace);
    vec3 color=albedo*ambient+energy*(albedo*facing+0.105*spec);
    if(hit)color+=vec3(0.086,0.006,0.001)*windowLight*(0.4+0.6*n.z);
    color*=exp(-0.25*dot(uv,uv))*exp(-vec3(0.39,0.19,0.09)*(uv.y+0.53));
    color+=vec3(0.0005,0.007,0.011)*(1.2+uv.y);
    color+=vec3(0.46,0.73,0.65)*motes(uv,t)*(0.12+windowLight);
#if DEBUG_MODE == 2
    color=n*0.5+0.5;
#elif DEBUG_MODE == 5
    color=vec3(lace);
#endif
    return color;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec3 c=vec3(0.0);
    // Aperture opens away from the narrow plane of focus.
    float y=2.0*fragCoord.y/iResolution.y-1.0;
    float blur=1.0+5.8*sq(max(0.0,abs(y+0.045)-0.44))*iResolution.y/540.0;
    for(int j=0;j<9;j++){
        vec2 offset=(vec2(j%3,j/3)-1.0)*blur/3.0;
        vec2 uv=(2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y;
        c+=(1.0/9.0)*tonemapAgX(2.0*photo(uv,6.2831853*fract(iTime/3.0),2.6/iResolution.y));
    }
    fragColor=vec4(linearToSrgb(c)+ditherTPDF(fragCoord,0),1.0);
}
