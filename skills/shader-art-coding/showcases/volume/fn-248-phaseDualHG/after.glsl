// Cinder weather • telephoto across a caldera
// @render time=0.35
const float WEIGHT=0.68, GF=0.72, GB=-0.48;
const vec3 FIRE=vec3(1.0,0.094,0.004);
const float VENT=-0.39;
float cycle, pulse;

// Rotated lattices in world space keep eddies round in the sheared column.
float turbulence(vec3 q,int oct){
    float a=0.5,n=0.0;
    for(int i=0;i<7;i++){
        if(i>=oct) break;
        n+=a*(valueNoise(q)-0.5);
        q=mat3(0.0,0.8,0.6,-0.8,0.36,-0.48,-0.6,-0.48,0.64)*q*2.09+5.1;
        a*=0.56;
    }
    return n;
}
float ash(vec3 p,int oct){
    float h=p.y;
    if(h<0.0||h>1.41)return 0.0;
    float s=smoothstep(0.22,1.1,h);
    float x=p.x-VENT;
    float d=length(vec3(x-0.44*h*h,p.z,1.6*max(h-0.77,0.0)))-0.14-0.28*s;
    d=min(d,length(vec3((x-0.86)*0.78,h-0.87,p.z-0.08))-0.325);
    d=min(d,length(vec3(x-0.19,h-0.71,p.z-0.24))-0.27);
    if(d>0.31)return 0.0;
    float a=cycle-6.0*h;
    vec3 q=p*5.8+vec3(13.8,1.2,4.8);
    q+=vec3(0.15*sin(a),0.26*cos(a),0.18*sin(a+1.0));
    q+=0.63*vec3(valueNoise(q.yzx),valueNoise(q.zxy+5.0),valueNoise(q+2.1));
    d+=(0.46+0.33*s)*turbulence(q,oct);
    return 27.0*smoothstep(-0.055,0.115,-d)*(1.0-smoothstep(1.3,1.41,h));
}
vec3 distanceView(vec2 p){
    vec2 delta=p-vec2(0.96,0.36);
    float r=length(delta);
    float cirrus=fbm(p*vec2(2.2,12.0)+0.22*fbm(p*3.0,4),7);
    float y=p.y+0.32*cirrus;
    vec3 c=mix(vec3(0.42,0.153,0.058),vec3(0.007,0.024,0.059),smoothstep(0.08,1.32,y));
    c+=vec3(1.0,0.39,0.125)*(0.28/(0.068+6.0*r*r)+0.036/(0.005+r*r)+15.0*(1.0-smoothstep(0.058,0.063,r)))*exp(0.9*cirrus);
    for(int i=0;i<6;i++){
        float k=float(i);
        float h=0.18-0.083*k+0.29*fbm(vec2(p.x*(1.83-0.17*k),5.1*k),8,2.07,0.54)+0.08*abs(p.x);
        float valley=fbm(p*vec2(3.5,14.0)+vec2(k,2.8),6);
        float fog=exp(-0.66*k+3.7*(h-p.y)+0.31*valley);
        vec3 ridge=vec3(0.083,0.086,0.13)+vec3(0.43,0.155,0.046)*exp(-1.65*r);
        ridge*=fog*(0.69+0.15*fbm(p*vec2(23,19)+k,5));
        c=mix(c,ridge,smoothstep(-0.007,0.007,h-p.y));
    }
    return c;
}
// Radially eroded cone, seen a little above the rim.
vec2 terrain(vec2 p){
    float r=length(p);
    float a=atan(p.x,max(0.0001,p.y));
    float warp=fbm(p*6.0,4);
    float u=a+0.054*warp;
    float flute=fbm(vec2(11.0*u,2.2*r),4);
    float rock=fbm(p*35.0,3);
    float h=0.12-0.51*r+0.058*warp+0.083*flute*min(r,1.0)+0.009*rock;
    h-=0.085*(1.0-smoothstep(0.12,0.19,r));
    float path=abs(u-0.48-0.11*sin(r*9.0)-0.14*warp);
    path=min(path,abs(u+0.97+0.17*sin(5.0*r)+0.18*warp)+0.027*r);
    h-=0.012*exp(-42.0*path*r);
    return vec2(h,path*r+0.006*rock);
}
vec3 cone(vec2 p,vec3 sky){
    if(p.y>0.115||abs(p.x)>1.67)return sky;
    float z=1.54;
    for(int i=0;i<185;i++){
        vec2 pos=vec2(p.x,z);
        vec2 t=terrain(pos);
        float gap=p.y+0.105*z-t.x;
        if(gap<0.0){
            // Refine the first crossing, then filter the normal over a rock facet.
            float dz=0.002;
            for(int j=0;j<4;j++){
                pos.y+=dz;
                t=terrain(pos);
                dz=abs(dz)*0.5*sign(t.x-p.y-0.105*pos.y);
            }
            vec2 e=vec2(0.005,0);
            vec3 n=normalize(vec3(terrain(pos-e).x-terrain(pos+e).x,2.0*e.x,terrain(pos-e.yx).x-terrain(pos+e.yx).x));
            float r=length(pos);
            float key=max(dot(n,normalize(vec3(1,0.45,-0.9))),0.0);
            float shade=1.0;
            for(int j=1;j<=7;j++){
                float stepLen=0.006*float(j*j);
                float slope=(terrain(pos+vec2(1,-0.9)*stepLen).x-t.x)/stepLen;
                shade=min(shade,1.0-smoothstep(0.19,0.73,slope));
            }
            key*=0.08+0.92*shade;
            float heat=exp(-65.0*max(t.y,0.0))*exp(-2.0*r);
            // Crossfade two downhill translations where each wrapping copy is dark.
            float f=cycle/TAU;
            float g=fract(f+0.5);
            vec2 uvFlow=vec2(t.y*122.0,r*63.0);
            float flow=mix(fbm(uvFlow-vec2(0,3.0*g),4),fbm(uvFlow-vec2(0,3.0*f),4),
                           0.5-0.5*cos(cycle));
            vec3 c=vec3(0.006,0.011,0.019)*(0.24+0.74*n.y)+vec3(0.115,0.055,0.027)*key;
            c+=FIRE*(heat*(1.2+18.0*max(flow+0.06,0.0))+pulse*exp(-12.0*r)*(0.9+n.y));
            return c;
        }
        z-=clamp(gap*0.56,0.004,0.08);
        if(z< -0.24)break;
    }
    return sky;
}
// Finite exposure along the instantaneous tangent of each ballistic arc.
float ejecta(vec2 p){
    if(abs(p.x)>0.68||p.y>0.53||p.y<0.01)return 0.0;
    float energy=0.0;
    float px=2.0/iResolution.y;
    for(int i=0;i<165;i++){
        vec3 seed=hash33(vec3(float(i),17.0,31.0));
        float age=fract(cycle/TAU+seed.z);
        float height=(0.045+0.36*seed.y*seed.y)*(1.0-0.23*sin(TAU*seed.z));
        float span=(seed.x-0.5)*1.23;
        vec2 v=vec2(span,4.0*height*(1.0-2.0*age));
        vec2 d=p-vec2(span*age,0.028+4.0*height*age*(1.0-age));
        d-=v*clamp(dot(v,d)/max(dot(v,v),0.001),-0.006,0.006);
        float radius=0.0011+0.0017*seed.y*abs(2.0*seed.x-1.0);
        float rr=radius*radius+0.28*px*px;
        energy+=exp(-dot(d,d)/rr)*(radius*radius/rr)*smoothstep(0.0,0.09,age)
            *(1.0-smoothstep(0.51,0.98,age))*exp(-2.0*age);
    }
    return energy*smoothstep(0.01,0.06,p.y);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    cycle=TAU*fract(iTime/3.0);
    pulse=1.0+0.32*sin(cycle)+0.14*cos(cycle*3.0);
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec2 p=uv+vec2(0,0.49);
    // Camera looks down -Z. mu is the view ray dotted with the direction to light.
    vec3 sun=normalize(vec3(0.5,0.23,-1.0));
    vec3 fill=normalize(vec3(-0.65,0.55,1.0));
    vec3 sky=distanceView(p);
    vec3 c=vec3(0);
    float tr=1.0;
    float jitter=0.5+0.23*(interleavedGradientNoise(fragCoord)-0.5);
    for(int i=0;i<180;i++){
        vec3 q=vec3(p,0.85-(float(i)+jitter)*0.009);
        float rho=ash(q,7);
        if(rho<=0.0)continue;
        float a=0.0,b=0.0;
        float t=0.012;
        for(int j=0;j<8;j++){
            float dt=0.022+0.018*float(j);
            a+=ash(q+t*sun,5)*dt;
            b+=ash(q+t*fill,5)*dt;
            t+=dt+0.009;
        }
        vec3 v=q-vec3(VENT,0.052,-0.055);
        vec3 light=vec3(5.7,2.3,0.88)*phaseDualHG(-sun.z,GF,GB,WEIGHT)*exp(-a*0.83);
        light+=vec3(0.61,1.05,1.8)*phaseDualHG(-fill.z,GF,GB,WEIGHT)*exp(-b);
        light+=FIRE*phaseDualHG(v.z/max(length(v),0.001),GF,GB,WEIGHT)*pulse*3.6*exp(-5.0*length(v))/(0.009+dot(v,v));
        float alpha=1.0-exp(-rho*0.009);
        c+=tr*alpha*(light+vec3(0.006,0.008,0.014));
        tr*=1.0-alpha;
        if(tr<0.003)break;
    }
    c+=sky*tr;
    vec2 local=p-vec2(VENT,0.0);
    c+=vec3(15.0,2.35,0.17)*ejecta(local)*(0.56+0.44*tr);
    c=cone(local,c);
    c+=FIRE*pulse*0.8*exp(-12.0*length(local*vec2(0.75,1.0)));
    fragColor=vec4(linearToSrgb(tonemapAgX(c)),1.0);
}
