// Alpine firs drawn as bounded clusters. Subpixel branches collapse into a crown silhouette.
// @render time=2.0
// @variant DEBUG_MODE=4
#define DEBUG_MODE 0 // 4 warm = explicit boughs, blue = crown proxy
const float ERROR_PX=1.5;
const float WIND=0.55;
// First light over the pass. Distances use half-screen heights.
const vec2 SUN=vec2(-0.39,0.345);

float turbulence(vec2 p){
    float f=0.0,a=0.62;
    for(int i=0;i<5;i++){
        f+=a*gradientNoise(p);
        p=mat2(1.81,0.96,-0.96,1.81)*p+7.1;
        a*=0.53;
    }
    return f;
}

// Fold a jagged crest into spurs that spread out towards the valley.
float crest(float x){
    float mainPeak=max(0.822-abs(x-0.72)*1.06,0.59-abs(x-1.24)*0.55);
    float pass=max(0.29-abs(x+0.08)*0.59,0.576-abs(x+1.61)*0.68);
    return max(mainPeak,pass)+0.12*turbulence(vec2(x*8.0,8.3))
           +0.032*turbulence(vec2(x*46.0,3.7));
}

// Low relief on the visible face. Stretch fracture coordinates down
// the fall line so the gullies and the snow use the same local slopes.
float relief(vec2 p){
    float x=p.x+0.14*sin(p.x*5.0+0.26)*(0.82-p.y);
    x+=0.060*turbulence(p*vec2(6.0,3.0));
    vec2 q=vec2(7.0*x,2.7*p.y);
    float r=0.0;
    float amp=0.14;
    for(int i=0;i<5;i++){
        r-=amp*abs(gradientNoise(q));
        q=mat2(2.09,0.34,-0.34,2.09)*q+7.73;
        amp*=0.51;
    }
    return r-0.57*min(abs(x-0.72),min(abs(x-1.25),abs(x+1.61)));
}

vec3 dawn(vec2 p,float px){
    vec2 s=p-SUN;
    float r=length(s);
    float glow=exp(-2.25*r);
    vec3 sky=mix(vec3(1.15,0.56,0.205),vec3(0.029,0.076,0.134),
                 smoothstep(0.22,0.84,p.y));
    sky+=vec3(2.6,1.34,0.43)*glow;
    vec2 wind=vec2(0.022*iTime,0.0);
    vec2 q=(p-wind)*vec2(2.1,6.0);
    q.y+=0.65*gradientNoise(q*0.45);
    float cloud=turbulence(q)+0.13*turbulence(q*4.1+wind);
    float veil=smoothstep(-0.07,0.21,cloud+p.y*0.7-0.40);
    sky=mix(sky,vec3(0.048,0.078,0.113)+vec3(0.53,0.28,0.17)*glow+
            vec3(2.2,0.94,0.32)*exp(-12.0*abs(cloud+p.y*0.7-0.43)),0.92*veil);
    sky+=vec3(1.0,0.76,0.36)*(4.8*exp(-10.0*r)+
         (1.0-smoothstep(0.066-px,0.066+px,r))*26.0)*(1.0-0.86*veil);

    float h=crest(p.x)-p.y;
    if(h>-px){
        float r0=relief(p);
        vec2 stepUV=vec2(0.0035,0.0);
        vec2 slope=(vec2(relief(p+stepUV),relief(p+stepUV.yx))-r0)/stepUV.x;
        vec3 normal=normalize(vec3(-slope.x,0.66-slope.y,1.0));
        float sunSide=sign(SUN.x-p.x);
        vec3 lightDir=normalize(vec3(sunSide,0.27,-0.18));
        float facing=max(0.0,dot(lightDir,normal));
        float shadow=1.0;
        for(int i=1;i<=4;i++){
            float d=0.012*float(i*i);
            vec2 pt=p+d*lightDir.xy;
            float blocker=relief(pt)-r0-d*lightDir.z;
            shadow*=1.0-smoothstep(0.0,0.012+0.13*d,blocker)*smoothstep(0.0,0.028,crest(pt.x)-pt.y);
        }
        float snow=smoothstep(0.34,0.53,p.y+0.19*normal.y-0.11+0.16*turbulence(p*32.0));
        vec3 shade=mix(vec3(0.026,0.044,0.076),vec3(0.21,0.27,0.41),snow);
        vec3 lit=mix(vec3(0.72,0.32,0.12),vec3(2.8,1.37,0.65),snow);
        vec3 stone=shade*(0.7+0.29*normal.y)+lit*facing*(0.16+0.84*shadow);
        vec3 air=vec3(0.32,0.307,0.39)+vec3(2.1,0.79,0.22)*glow;
        stone=mix(stone,air,0.17+0.79*(1.0-smoothstep(-0.06,0.51,p.y+0.12*cloud)));
        sky=mix(sky,stone,smoothstep(-px,px,h));
    }
    return sky;
}

// The leader bends as a unit. Two smaller orders of growth inherit the
// parent tangent and add progressively quicker motion towards the tips.
// Return coverage, LOD, skylight and the fraction lit through the spray.
vec4 fir(vec2 p,float px,float errorPx,float seed,float sunward){
    float y=p.y;
    float phase=1.42*iTime+seed;
    p.x-=currentBend(y,0.026*WIND,phase)+y*(0.042*sin(7.0*seed)+0.012*sin(seed+8.0*y)+0.003*sin(seed+23.0*y));
    float side=sign(p.x),x=abs(p.x);
    float key=seed*31.0+side*9.0;
    float reach=0.192+0.049*cos(seed*13.0)+0.035*sin(key);
    float taper=pow(max(0.0,1.0-y),0.73);
    float proxy=max(x-reach*taper*(0.72+0.72*gradientNoise(vec2(key+x*14.0,y*27.0))),max(-y,y-1.0));
    float detail=smoothstep(ERROR_PX,ERROR_PX*2.0,errorPx);
    float bark=max(x-0.001-0.009*(1.0-y),abs(y-0.42)-0.58);
    float cover=1.0-smoothstep(-px,px,bark);
    float barkRidge=gradientNoise(vec2(573.0*p.x,42.0*y+key));
    float blue=(0.02+0.02*barkRidge)*cover;
    float amber=0.21*cover*smoothstep(-0.002,0.0,bark)*max(0.0,side*sunward);
    if(detail>0.0 && x<0.42 && y<1.045 && y> -0.17){
        float count=34.0+floor(6.0*cos(seed*8.0));
        float row=floor((y+0.31*x)*count);
        for(int k=-10;k<=10;k++){
            float i=row+float(k);
            if(i<0.0 || i>=count) continue;
            vec3 b=hash32(vec2(i,key));
            float h=(i+0.16+0.8*b.x)/count;
            float len=reach*pow(1.03-h,0.69)*(0.22+0.92*b.y);
            float u=x/len;
            float size=0.022+0.046*(1.0-h);
            if(x>len+1.5*size+px) continue;
            float bend=0.14+0.50*b.z+0.22*(1.0-h)-0.35*min(u,1.2);
            bend+=WIND*0.039*sin(phase+5.0*h+2.0*b.y)*min(u,1.0);
            float v=y-h+x*bend;
            if(abs(v)>size*1.42+px) continue;
            float wood=max(abs(v)-(0.001+0.005*(1.0-h)*(1.0-u)),x-len);
            // Branchlets fan off the curved rachis. Work in a sheared
            // coordinate so that only adjacent attachment sites are needed.
            float pitch=size*(0.23+0.18*b.x);
            float tilt=0.38+0.62*b.z;
            float along=x-abs(v)*tilt;
            float base=floor(along/pitch);
            float leaf=1.0;
            for(int j=-1;j<=1;j++){
                float t=base+float(j);
                vec3 r=hash32(vec2(t+48.0*i,key+sign(v)));
                float a=(t+0.24+0.5*r.x)*pitch;
                if(a<0.0 || a>len) continue;
                float growth=(v>0.0?0.78:0.99)*(0.32+0.81*r.y)*(1.0-0.56*a/len);
                float span=growth*size;
                float f=abs(v)/span;
                float dx=along-a+abs(v)*(0.4*(r.z-0.5)+0.06*WIND*sin(phase*1.9+t));
                float feather=gradientNoise(vec2(340.0*dx+key,410.0*(abs(v)-abs(dx)*0.55)+i));
                float width=pitch*(0.52+0.44*r.z)*(1.0-0.82*f);
                width*=1.0+1.3*feather*(1.0-smoothstep(0.002,0.009,px));
                leaf=min(leaf,max(abs(dx)-width,abs(v)-span));
            }
            float aa=0.82*px;
            float coverage=1.0-smoothstep(-aa,aa,min(leaf,wood));
            float outward=smoothstep(0.1,1.1,u);
            float openSky=smoothstep(-0.3,0.68,v/size+0.32*outward);
            float sun=outward*(0.38+0.62*openSky)*(0.28+0.72*max(0.0,side*sunward));
            float fine=smoothstep(-0.008,0.003,leaf)*smoothstep(-0.002,0.004,wood);
            // A gap in the tier above admits diffuse sky to this shoot.
            float gap=smoothstep(0.18,0.81,b.x+0.24*u);
            float bounce=(0.08+0.92*openSky)*(0.21+0.79*gap)*(0.43+0.57*fine);
            blue=mix(blue,bounce,coverage);
            amber=mix(amber,sun*fine,coverage);
            cover+=coverage*(1.0-cover);
        }
    }
    float cheap=1.0-smoothstep(-px,px,min(proxy,bark));
    return vec4(mix(cheap,cover,detail),detail,mix(0.23,blue,detail),amber*detail);
}

float ridge(float x,float l){
    float n=l/6.0;
    return -0.10-1.30*n*n+0.29*sin(x*1.72+l*2.34)
        +0.22*turbulence(vec2(x*2.2,13.0+l));
}

vec3 lightFir(vec4 f, float air,float glare,float variation){
#if DEBUG_MODE == 4
    return mix(vec3(0.026,0.17,0.46),vec3(0.97,0.35,0.055),f.y);
#else
    vec3 shade=vec3(0.014,0.022,0.026)+vec3(0.074,0.135,0.108)*f.z*variation;
    shade+=vec3(1.0,0.44,0.09)*(0.16+2.89*glare)*f.w;
    return shade+air*(vec3(0.115,0.165,0.215)+vec3(1.56,0.67,0.18)*glare);
#endif
}

vec3 landscape(vec2 uv,float px){
    vec3 col=dawn(uv,px);
    float travel=0.11*sin(0.19*iTime);
    float glare=exp(-1.8*length(uv-SUN));
    // Project tree cells and the height at each individual trunk together.
    for(int layer=0;layer<6;layer++){
        float l=float(layer),n=l/6.0;
        float z=49.0*exp(-0.565*l);
        float scale=1.5/z;
        float worldX=uv.x+travel*scale;
        float ground=ridge(worldX,l);
        float spacing=0.148;
        float x=worldX/scale+l*16.31;
        float id=floor(x/spacing);
        float air=pow(1.0-n,1.63);
        float depth=ground-uv.y;
        vec3 hill=lightFir(vec4(1.0,0.0,0.15,0.0),air,glare,1.0);
        float groves=turbulence(vec2(worldX*16.0,depth*5.0+l*12.0));
        float tops=gradientNoise(vec2(worldX*185.0,uv.y*68.0));
        hill*=1.0+0.55*groves+0.35*tops;
        col=mix(col,hill,smoothstep(-px,px,depth));
        if(abs(depth)<2.9*scale){
            for(int j=-5;j<=5;j++){
                float tree=id+float(j);
                vec3 seed=hash32(vec2(tree,l));
                float dx=x-(tree+0.08+0.84*seed.x)*spacing;
                float tx=worldX-dx*scale;
                float height=min(1.49,(0.56+0.84*seed.y)*(0.8+0.46*gradientNoise(vec2(tx*5.0,l))));
                float root=ridge(tx,l)-scale*(0.01+0.39*seed.z);
                vec2 local=vec2(dx,(uv.y-root)/scale)/height;
                if(abs(local.x)>0.49 || local.y>1.1 || local.y< -0.2) continue;
                float err=projectedErrorPx(0.042*height,z,1.5,iResolution.y);
                vec4 f=fir(local,px/(scale*height),err,6.28*seed.z,clamp(3.0*(SUN.x-uv.x),-1.0,1.0));
                col=mix(col,lightFir(f,air*(0.8+0.45*seed.z),glare,seed.x+0.5),f.x);
            }
        }
#if DEBUG_MODE != 4
        // Cloud banks fill depressions between successive ridges.
        vec2 q=vec2(worldX-iTime*0.028,uv.y)*vec2(2.6,9.0)+l*13.7;
        q.y+=0.79*gradientNoise(q*0.6);
        float billow=turbulence(q)+0.24*turbulence(q*3.7+0.05*iTime);
        float density=0.078-0.75*n*n-uv.y+0.42*billow;
        float opacity=smoothstep(-0.105,0.22,density)*(0.90-0.51*n);
        // Light reaching a wisp is attenuated by the cloud on its sunward side.
        vec2 toward=(SUN-uv)/max(0.03,length(SUN-uv));
        float blocking=turbulence(q+vec2(0.26,0.85)*toward);
        float shine=exp(-3.5*max(0.0,density)-2.1*max(0.0,blocking-billow));
        vec3 fog=vec3(0.31,0.49,0.65)*(0.48+0.52*shine)*(1.0-0.81*n);
        fog+=vec3(5.3,2.6,0.82)*glare*shine;
        float ray=(uv.x-SUN.x)/max(0.14,SUN.y-uv.y);
        float shade=gradientNoise(vec2(1.55*ray,1.8))+0.21*gradientNoise(vec2(6.0*ray,4.2));
        float horizon=ridge(uv.x+0.45*(SUN.x-uv.x)+travel*scale,l);
        float clear=smoothstep(-0.1,0.1,mix(uv.y,SUN.y,0.45)-horizon);
        fog*=0.64+0.36*clear;
        col=mix(col,fog,opacity);
        col+=vec3(0.58,0.27,0.069)*glare*clear*(max(0.0,0.53+shade))*smoothstep(0.12,0.33,SUN.y-uv.y);
#endif
    }
    // A small grove on the near bluff, from saplings to older wind-pruned firs.
    const vec3 grove[7]=vec3[7](vec3(-1.58,-1.22,1.48),vec3(-0.56,-1.21,0.68),
        vec3(1.57,-1.33,1.42),vec3(0.68,-1.13,0.79),vec3(-1.32,-1.17,1.96),
        vec3(1.43,-1.14,1.66),vec3(-0.91,-1.23,1.42));
    for(int i=0;i<7;i++){
        vec3 tree=grove[i];
        float z=1.5/tree.z;
        vec2 p=(uv-tree.xy)/tree.z+vec2(travel*0.47,0.0);
        if(abs(p.x)>0.49 || p.y>1.08) continue;
        vec4 f=fir(p,px/tree.z,projectedErrorPx(0.042,z,1.5,iResolution.y),
                   1.78+float(i)*4.71,clamp(3.0*(SUN.x-uv.x),-1.0,1.0));
        col=mix(col,lightFir(f,0.008*float(6-i),glare,1.0),f.x);
    }
    return col;
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 uv=(2.0*fragCoord-iResolution.xy)/iResolution.y;
    float px=2.0/iResolution.y;
    vec3 col=vec3(0.0);
    for(int sampleId=0;sampleId<4;sampleId++){
        vec2 offset=vec2(float(sampleId%2),float(sampleId/2))-0.5;
        vec2 p=uv+px*mat2(0.5,0.25,-0.25,0.5)*offset;
        vec3 radiance=landscape(p,px*0.68);
#if DEBUG_MODE != 4
        radiance+=vec3(1.0,0.49,0.14)*1.95*exp(-7.0*length(uv-SUN));
#endif
        col+=0.25*tonemapNeutral(radiance);
    }
    fragColor=vec4(linearToSrgb(col),1.0);
}
