// Last breath • Image reads Buffer A, 256 square nearest float.
// @render time=0.16
const float HEAT = 1.0;
const float ASH = 0.6;

float grain(vec2 p) {
    return 0.52*valueNoise(p)+0.28*valueNoise(p*2.14)+0.14*valueNoise(p*4.31)+0.06*valueNoise(p*8.7);
}
// Nearest site from the unit JFA pass. Reconstruct subpixel perpendicular
// bisectors against surrounding sites for a continuous bevel profile.
vec3 coal(vec2 p) {
    vec4 seed = jfaStep2D(iChannel0,ivec2(p),ivec2(256),1);
    vec2 cell = floor(seed.xy/23.0);
    float edge = 45.0;
    for(int j=-2;j<=2;j++) for(int i=-2;i<=2;i++){
        if(i==0 && j==0) continue;
        vec2 id=cell+vec2(i,j);
        vec2 q=floor(23.0*(id+0.15+0.70*hash22(id)))+0.5;
        edge=min(edge,dot(0.5*(seed.xy+q)-p,normalize(q-seed.xy)));
    }
    return vec3(max(edge,0.0),hash12(seed.xy),length(seed.xy-p));
}
// A sloping bed of coals seen through a defocused lens.
vec3 hearth(vec2 uv,float t){
    vec2 p=uv*vec2(2.1,3.8);
    float ember=grain(p+0.15*vec2(cos(t),sin(t)));
    float light=pow(max(ember,0.0),5.0)*3.0;
    vec3 col=vec3(0.007,0.009,0.016)+vec3(1.1,0.07,0.002)*light;
    for(int i=0;i<42;i++){
        vec3 r=hash33(vec3(float(i),32,6));
        vec2 v=uv-(r.xy-0.5)*vec2(4.1,2.45);
        float radius=0.04+0.18*r.z;
        float k=length(v)/radius;
        float b=0.5+0.5*sin(t+32.0*r.y);
        col+=vec3(1.0,0.132,0.011)*b*b*r.x*
           (0.65*(1.0-smoothstep(0.72,1.16,k))+0.24*exp(-k*k*0.6));
    }
    return col*vec3(0.28,0.33,0.48);
}
// Spatially correlated fluting, open pores and breached carbon crust.
vec2 planePoint(vec2 p){
    vec2 bend=vec2(grain(p*0.115),grain(p*vec2(0.042,0.123)));
    return p+128.0+9.0*(bend-0.5)+
        1.6*(vec2(valueNoise(p*0.63),valueNoise(p*vec2(0.27,1.23)))-0.5);
}
vec4 surface(vec2 p){
    vec3 c=coal(planePoint(p));
    float f=grain(p*vec2(0.086,1.42));
    float splits=smoothstep(0.58,0.74,f+0.14*(grain(p*0.34)-0.5));
    float d=c.x-0.38-0.65*grain(p*0.38)-0.64*splits;
    float h=(3.5+4.2*c.y-0.11*c.z)*smoothstep(-0.25,2.35,d);
    h+=0.8*f-1.85*splits;
    return vec4(h,d,c.y,f);
}
float skin(vec2 p){
    return 0.17*grain(p*vec2(0.65,4.2))+0.08*valueNoise(p*4.3);
}
vec3 branch(vec2 uv,float t){
    vec2 a=mat2(0.955,-0.296,0.296,0.955)*uv;
    a.y+=0.044*sin(2.4*a.x)+0.048;
    float width=0.565+0.075*sin(2.1*a.x)+0.056*grain(a*7.0);
    float side=a.y/width;
    if(abs(side)>=1.0) return hearth(uv,t);
    float z=sqrt(1.0-side*side);
    vec2 p=vec2(a.x*39.0,asin(side)*41.0);
    // March down to the frontmost char plate. Refine the crossing.
    vec2 slope=vec2(0.17,0.68+0.42*side);
    float hi=9.0,lo=-1.5;
    for(int i=0;i<20;i++){
        float level=9.0-0.525*float(i);
        if(surface(p-slope*level).x>=level){lo=level;break;}
        hi=level;
    }
    for(int i=0;i<5;i++){
        float level=0.5*(lo+hi);
        if(surface(p-slope*level).x>=level)lo=level;
        else hi=level;
    }
    p-=slope*lo;
    vec4 s=surface(p);
    float e=0.135;
    vec2 dx=vec2(e,0.0),dy=dx.yx;
    vec2 grad=vec2(surface(p+dx).x-surface(p-dx).x,surface(p+dy).x-surface(p-dy).x);
    grad+=vec2(skin(p+dx)-skin(p-dx),skin(p+dy)-skin(p-dy))*2.2;
    vec3 n=normalize(vec3(-grad,2.0*e));
    n.yz=mat2(z,-side,side,z)*n.yz;
    vec3 key=normalize(vec3(-0.53,0.81,0.34));
    float shadow=1.0;
    for(int i=1;i<=5;i++){
        float r=0.39*float(i*i);
        float h=surface(p+key.xy*r).x-s.x;
        shadow=min(shadow,smoothstep(-0.28,0.48,0.49+side*0.65-h/r));
    }
    float dust=grain(p*vec2(0.27,0.61));
    float ash=smoothstep(0.51,0.68,0.53*dust+0.27*s.w+0.2*s.z+0.21*(grain(p*2.0)-0.5)+0.25*(grain(p*0.13)-0.5));
    float ao=smoothstep(-0.45,3.5,s.y);
    float lambert=max(dot(n,key),0.0);
    float sheen=pow(max(dot(n,normalize(key+vec3(0,0,1))),0.0),15.0);
    vec3 carbon=vec3(0.52,0.67,0.9)*(0.039+ASH*ash);
    vec3 col=carbon*(0.115+1.35*shadow*lambert)+vec3(0.13,0.17,0.2)*sheen*shadow;
    col*=ao*(0.36+0.9*z)*(0.5+0.96*dust);
    // A travelling oxygen front catches the open seams first.
    float wave=0.5+0.5*cos(t-0.063*p.x-0.027*p.y+1.3*dust);
    float fuel=smoothstep(0.29,0.62,grain(p*0.092)+0.09*(s.w-0.5));
    float heat=HEAT*(0.016+1.35*wave*wave)*(0.049+fuel)*(0.36+0.64*z);
    // Thin longitudinal checks can re-open in the middle of a plate.
    float checkLine=smoothstep(0.65,0.76,s.w)*smoothstep(0.39,0.65,dust);
    float core=heat*(exp(-max(0.0,s.y)*1.53)+checkLine*0.38)*(0.38+1.25*grain(p*1.48));
    col+=vec3(10.4,0.31+1.9*core,0.12*core*core)*core;
    col+=vec3(1.0,0.048,0.004)*heat*exp(-0.45*max(0.0,s.y));
    col+=vec3(0.102,0.012,0.002)*max(0.0,-n.y)*ao*(0.3+wave);
    // Warm light scattered by the smoke close to an exposed edge.
    col+=vec3(0.054,0.005,0.001)*wave*(1.0-ao);
    return col;
}
vec3 sparks(vec2 uv,float t){
    vec3 light=vec3(0);
    for(int i=0;i<26;i++){
        vec3 r=hash33(vec3(i,26,3));
        float age=fract(t/6.2831853+r.x);
        float x=(r.y-0.5)*3.5;
        vec2 pos=vec2(x+age*(0.4+0.13*sin(7.0*age+r.z*18.0)),0.31*x+0.54+age*(0.8+r.z));
        vec2 delta=uv-pos;
        delta.x-=0.28*delta.y;
        float d=length(delta*vec2(1.0,0.48))/(0.0018+0.009*r.z*r.z);
        light+=vec3(5.0,1.3,0.12)*(exp(-d*d)+0.075*exp(-0.3*d))*smoothstep(0.0,0.08,age)*(1.0-age);
    }
    return light;
}
void mainImage(out vec4 color,in vec2 coord){
    float t=6.2831853*fract(iTime/3.0);
    vec3 sum=vec3(0.0);
    for(int i=0;i<4;i++){
        vec2 off=vec2(i%2,i/2)*0.5-0.25;
        vec2 uv=(2.0*(coord+off)-iResolution.xy)/iResolution.y;
        vec3 col=branch(uv,t)+sparks(uv,t);
        sum+=tonemapAgX(col*exp(-0.31*dot(uv,uv)));
    }
    color=vec4(linearToSrgb(sum*0.25),1.0);
}
