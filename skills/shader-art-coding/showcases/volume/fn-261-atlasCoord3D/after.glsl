// Midnight crossing
// @render time=1.2
#define DEBUG_MODE 0
const int STEPS = 256;  // line-of-sight integration
const int AA = 3;       // samples along each pixel axis
const float INTENSITY = 1.25;
const float SHORE = 0.97;
float phase;
// Virtual R32F texture: each integer address stores one stable PCG sample.
float voxel(ivec3 idx){
    ivec2 texel=atlasCoord3D(idx,ivec3(512,32,64),8);
    return hash12(vec2(texel));
}
float planeNoise(ivec3 i,vec2 f){
    return mix(mix(voxel(i),voxel(i+ivec3(1,0,0)),f.x),
               mix(voxel(i+ivec3(0,1,0)),voxel(i+ivec3(1,1,0)),f.x),f.y);
}
float plasma(vec3 p){
    ivec3 i=ivec3(floor(p));
    vec3 f=smoothstep(vec3(0),vec3(1),fract(p));
    return mix(planeNoise(i,f.xy),planeNoise(i+ivec3(0,0,1),f.xy),f.z);
}
vec3 curtain(vec2 p){
    vec3 light=vec3(0);
    for(int j=0;j<STEPS;j++){
        float z=0.65+2.8*float(j)/float(STEPS);
        float h=p.y*z-0.88;
        if(h< -0.12) continue;
        float x=p.x*z+0.135*h;
        float bend=phase+2.0*x;
        float fold=1.83+0.57*sin(1.8*x+0.34*sin(bend))+0.28*sin(4.6*x+0.44*cos(bend));
        fold+=0.088*sin(10.0*x+0.72*sin(bend)+z*2.2)+0.029*cos(24.0*x+cos(bend));
        float d=z-fold;
        if(abs(d)>0.84)continue;
        float n=plasma(vec3(256.0+x*27.0+1.5*sin(bend),10.0+h*1.7,18.0+z*5.0+cos(phase)));
        float arc=exp(-151.0*d*d)+0.24*exp(-210.0*(d-0.32)*(d-0.32));
        float a=arc*smoothstep(-0.038,0.047,h)*exp(-2.85*h)*n*n;
        a+=0.024*exp(-11.0*d*d-1.8*h)*smoothstep(-0.12,0.08,h);
        light+=a*mix(vec3(0.045,1.0,0.54),vec3(0.42,0.18,0.52),smoothstep(0.18,0.97,h));
    }
    return light*INTENSITY*42.0/float(STEPS);
}
// Orthographic projection of the far shore. z increases inland.
float summit(vec2 p,vec2 anchor,float height,vec2 grade){
    return height-length((p-anchor)*grade);
}
float massif(vec2 p){
    float m=summit(p,vec2(-1.07,0.82),0.675,vec2(0.81,0.76));
    m=max(m,summit(p,vec2(-0.78,0.97),0.48,vec2(1.4,0.63)));
    m=max(m,summit(p,vec2(-1.69,0.51),0.41,vec2(0.7,0.95)));
    m=max(m,summit(p,vec2(1.52,0.94),0.435,vec2(0.65,0.7)));
    m=max(m,summit(p,vec2(0.93,1.04),0.309,vec2(0.85,0.56)));
    m=max(m,summit(p,vec2(0.48,1.14),0.26,vec2(0.76,0.62)));
    m=max(m,summit(p,vec2(-0.21,1.28),0.23,vec2(0.47,0.58)));
    vec2 q=p*vec2(5.0,3.3)+17.2;
    float amp=0.17;
    for(int j=0;j<7;j++){
        m+=amp*(0.21-abs(valueNoise(q)-0.5));
        q=mat2(1.89,0.81,-0.81,1.89)*q+5.73;
        amp*=0.47;
    }
    return m;
}
vec3 rock(vec2 p,float y){
    vec2 e=vec2(0.002,0);
    vec3 n=normalize(vec3(massif(p-e.xy)-massif(p+e.xy),0.004,massif(p-e.yx)-massif(p+e.yx)));
    vec3 sun=normalize(vec3(0.85,0.46,-0.39));
    float shade=1.0;
    float t=0.009;
    for(int j=0;j<10;j++){
        shade=min(shade,smoothstep(-0.07,0.1,(y+t*sun.y-massif(p+t*sun.xz))/t));
        t*=1.58;
    }
    float snow=smoothstep(0.47,0.77,n.y+0.2*fbm(p*91.0,3)+0.45*y)*smoothstep(0.03,0.26,y);
    vec3 diffuse=vec3(0.021,0.055,0.105)*(0.24+n.y)+vec3(0.27,0.40,0.52)*max(0.0,dot(n,sun))*shade;
    vec3 haze=vec3(0.09,0.16,0.205);
    return mix(diffuse*(0.067+snow),haze,0.67*smoothstep(0.24,1.5,p.y)*exp(-2.6*y));
}
vec3 heavens(vec2 p){
    vec3 c=vec3(0.003,0.008,0.024)+vec3(0.34,0.31,0.33)*exp(-6.0*p.y);
    float cloud=fbm(p*vec2(2.3,4.7),7);
    c+=vec3(0.016,0.023,0.038)*exp(-5.0*abs(p.x+p.y*0.85-1.56+0.26*cloud))*(1.0+cloud);
    for(int j=0;j<2;j++){
        float sc=j==0?36.0:12.0;
        vec2 s=p*sc;
        vec2 delta=(fract(s)-0.5-0.78*(hash22(s)-0.5))/sc;
        float r=dot(delta,delta);
        float bright=pow(hash12(s+54.0),13.0);
        c+=vec3(0.83,0.93,1.0)*bright*(j==0?0.29*exp(-220000.0*r):1.9*exp(-100000.0*r)+0.032*exp(-5500.0*r));
    }
    return c+curtain(p);
}
vec3 landscape(vec2 p){
    vec3 c=vec3(0);
    float z=0.0;
    if(p.y<0.84){
        for(int j=0;j<94;j++){
            float gap=p.y-massif(vec2(p.x,z));
            if(gap<0.0006){c=rock(vec2(p.x,z),p.y);break;}
            z+=clamp(gap*0.42,0.001,0.064);
            if(z>1.5)break;
        }
    }
    if(c.b==0.0)c=heavens(p);
    return c;
}
// Offsets along shore, foundation heights and half widths.
const vec3 huts[8]=vec3[8](
    vec3(-0.352,0.011,0.014),vec3(-0.299,0.016,0.018),
    vec3(-0.172,0.019,0.022),vec3(-0.104,0.027,0.018),
    vec3(-0.032,0.018,0.031),vec3(0.047,0.013,0.023),
    vec3(0.215,0.020,0.022),vec3(0.275,0.014,0.016));
// A row of fishing huts sheltered by a low spit.
vec3 harbor(vec3 c,vec2 p){
    float x=p.x-SHORE;
    if(abs(x)>0.59||p.y>0.24)return c;
    float bank=(0.035+0.021*fbm(vec2(x*8.0,1),6))*(1.0-smoothstep(0.32,0.51,abs(x)));
    vec3 amber=vec3(1.0,0.36,0.075);
    if(p.y<bank)c=vec3(0.008,0.016,0.023)*(0.67+0.6*valueNoise(p*220.0))+vec3(0.04,0.062,0.084)*smoothstep(bank-0.012,bank,p.y);
    vec3 glow=vec3(0);
    for(int j=0;j<8;j++){
        vec2 r=hash22(vec2(j,11));
        vec2 d=vec2(x,p.y)-huts[j].xy;
        float w=huts[j].z;
        if(abs(d.x)<w&&d.y<=0.0)c*=0.34;
        if(j==4&&abs(d.x-0.013)<0.003&&d.y>0.04&&d.y<0.068)c=vec3(0.009);
        float roof=1.91*w-0.75*abs(d.x);
        if(d.y>0.0&&abs(d.x)<w&&d.y<roof)c=vec3(0.031,0.009,0.006)*(0.47+0.58*valueNoise(p*vec2(250,8)));
        if(abs(d.x)<w+0.004&&abs(d.y-roof)<0.004)c=d.x>0.0?vec3(0.135,0.19,0.23):vec3(0.024,0.055,0.086);
        d.y-=w*0.56;
        if(j==3||j==7)continue;
        float rad=dot(d,d);
        float window=length(vec2(abs(d.x)-w*0.51,d.y*0.73));
        glow+=amber*(0.45+0.8*r.y)*(5.0*exp(-80000.0*window*window)+0.24*exp(-5800.0*rad)+0.025*exp(-560.0*rad));
    }
    return c+glow;
}
vec3 exposure(vec2 uv){
    vec2 p=uv+vec2(0,0.285);
    bool wet=p.y<0.0;
    float depth=abs(p.y);
    float ripple=0.0;
    if(wet){
        vec2 q=vec2(p.x*5.0,45.0*log(1.0+2.0*depth));
        ripple=fbm(q+0.44*vec2(cos(phase),sin(phase)),3);
        ripple+=0.14*sin(q.y*2.6+phase+q.x+1.4*ripple);
        p.y=abs(depth+(0.046+0.20*depth)*ripple);
        p.x+=0.023*ripple;
    }
#if DEBUG_MODE == 5
    return curtain(p);
#else
    vec3 c=harbor(landscape(p),p);
    if(wet){
        c=c*vec3(0.37,0.53,0.56)+vec3(0.003,0.008,0.011)*(1.0+0.4*ripple);
        // Long specular tails from the brightest windows on tilted facets.
        for(int j=0;j<8;j++){
            if(j==3||j==7)continue;
            float dx=(p.x-SHORE-huts[j].x)/huts[j].z;
            c+=vec3(0.86,0.30,0.075)*exp(-0.95*dx*dx-11.0*depth)*smoothstep(0.12,0.59,-ripple);
        }
    }
    return tonemapAgXPunchy(c*1.56*exp(-0.19*dot(uv,uv)));
#endif
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    phase=6.2831853*fract(iTime/3.0);
    vec3 c=vec3(0);
    for(int y=0;y<AA;y++)for(int x=0;x<AA;x++){
        vec2 offset=(vec2(x,y)+0.5)/float(AA)-0.5;
        c+=exposure((2.0*(fragCoord+offset)-iResolution.xy)/iResolution.y);
    }
    fragColor=vec4(linearToSrgb(c/float(AA*AA))+ditherTPDF(fragCoord,0),1);
}
