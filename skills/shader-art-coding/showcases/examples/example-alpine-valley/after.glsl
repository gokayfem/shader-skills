// Alpine valley: designed lowland corridor, multiscale ridges, snow accumulation, strata and aerial depth.
// A heightfield cannot make overhangs. The controlled valley is not a drainage/erosion simulation.
// @render time=0.0
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=4
#define DEBUG_MODE 0 // 0 beauty | 1 elevation | 2 normal | 3 grass/rock/snow | 4 steps
const vec3 ALPINE_SUN=normalize(vec3(-0.98,0.205,-0.23));
const float SNOW_ALTITUDE=1.9;
const float FAR_DISTANCE=70.0;
const int ALPINE_TRACE_STEPS=320;
const float WATER=0.18;
const float LENS=1.84;


// The low run of the stream opens out into a tarn at the foot of the cirque.
float channel(vec2 p) {
    float bend=0.92*sin(0.49*p.y)+0.47*sin(0.86*p.y+2.0);
    float lake=smoothstep(-8.0,4.0,p.y);
    return abs(p.x-bend)-0.48-2.65*lake-0.4*sin(p.y*0.77);
}
float alpineValleyMask(float x){return 1.0-exp(-0.045*x*x);}

// Folded rock spines with a steep scarp and a longer dip slope.
float spine(vec2 q,vec4 slope) {
    return max(q.x*slope.x,-q.x*slope.y)+max(q.y*slope.z,-q.y*slope.w);
}
float massif(vec2 p) {
    vec2 q=p-vec2(6.0,-23.5);
    float horn=14.8-spine(vec2(q.x-0.36*q.y,q.y),vec4(0.87,1.82,0.95,1.3));
    float shoulder=10.3-spine(vec2(q.x+0.59*q.y-8.5,q.y-3.5),vec4(0.55,1.33,0.75,1.0));
    float saddle=7.8-length((p+vec2(8,28))*vec2(0.47,0.88));
    float west=8.6-spine(p+vec2(17,12),vec4(0.63,1.2,0.77,0.48));
    return max(0.0,max(max(horn,shoulder),max(saddle,west)));
}
float sideSlope(vec2 p) {
    float x=p.x+1.9*sin(p.y*0.42+0.6);
    return alpineValleyMask(max(0.0,abs(x)-2.45));
}
float alpineCeiling(vec2 p) {
    float bound=max(sideSlope(p)*1.8,massif(p)+3.7*smoothstep(0.0,1.0,-p.y+5.0));
    return WATER+0.66+bound+4.7*min(1.0,bound*0.6);
}
bool alpineMayHit(vec3 p) {
#ifdef ALPINE_CACHE
    return true;
#else
    return p.y<=alpineCeiling(p.xz);
#endif
}
float alpineHeight(vec2 p) {
    float side=sideSlope(p);
    vec2 faults=vec2(fbm(p*0.22,4),fbm(p*0.37+4.3,4));
    float ridge=massif(p+faults*1.1);
    float bank=smoothstep(-0.46,0.83,channel(p)+0.55*fbm(p*1.26,4));
    float base=max(ridge,side*(0.91+0.87*fbm(p*0.105,4)));
    // Lower the outlet across the foothills to keep the basin connected.
    float plain=WATER-0.19+bank*(0.34+0.29*fbm(p*0.7,5));
    float h=plain+0.055*fbm(p*4.0,4);
    float outlet=smoothstep(-0.34,1.80,channel(p));
    base*=mix(outlet,1.0,smoothstep(1.0,3.5,ridge));
    if(base<=0.0)return h;
    // Runoff cuts grooves down the strike of the main buttress. Broad
    // deformation carries the finer ridges with it.
    vec2 fold=vec2(p.x-0.29*p.y,p.y);
    fold.x+=1.7*fbm(p*0.16,3);
    float ribs=ridgedFbm(fold*vec2(0.345,0.165)+3.6,8);
    float erosion=erodedFbm(p*0.31+vec2(2,7),6);
    float gully=3.15*(ribs-0.57)+1.72*erosion;
    float cliff=h+base+min(1.0,base*0.6)*gully;
    cliff+=0.20*smoothstep(0.4,2.4,base)*fbm(p*2.9+vec2(0.0,0.58*cliff),4);
    // A gentler debris apron fills the deepest cuts on the lower slopes.
    float fan=h+base*(0.67+0.10*faults.y)+0.08*fbm(p*3.0,3)*smoothstep(0.1,0.6,base);
    return max(cliff,fan);
}
vec2 map(vec3 p) {return vec2((p.y-alpineHeight(p.xz))*0.12,1.0);}

// Coarse-to-fine heightfield intersection. Distance-proportional sampling avoids the asymptotic
// slowdown of a small globally scaled gap near the horizon; crossings are refined by bisection.
vec3 traceAlpine(vec3 ro,vec3 rd) {
    float t=0.02,previous=0.0;
    for(int i=0;i<ALPINE_TRACE_STEPS;i++) {
        vec3 p=ro+rd*t;
        if (rd.y >= 0.0 && p.y > 21.5) break;
        if (alpineMayHit(p) && p.y < max(WATER,alpineHeight(p.xz))) {
            float lo=previous,hi=t;
            for(int j=0;j<10;j++) {
                float mid=0.5*(lo+hi);
                vec3 q=ro+rd*mid;
                if(q.y>max(WATER,alpineHeight(q.xz)))lo=mid;else hi=mid;
            }
            return vec3(0.5*(lo+hi),1.0,float(i));
        }
        previous=t;
        t+=0.027+0.013*t;
        if(t>FAR_DISTANCE)break;
    }
    return vec3(-1.0,0.0,float(ALPINE_TRACE_STEPS));
}


vec3 alpineSky(vec3 rd) {
    vec3 c=simpleSky(rd,ALPINE_SUN)*vec3(0.072,0.23,0.53);
    float glow=pow(max(dot(rd,ALPINE_SUN),0.0),5.0);
    c+=vec3(1.0,0.68,0.39)*(glow*3.5+2.85*exp(-8.8*max(rd.y,0.0)));
    vec2 q=rd.xz/max(rd.y+0.08,0.08)*vec2(1.38,3.45)-vec2(iTime*0.028,0);
    q+=vec2(0.44,0.85)*fbm(q*0.57,5);
    q.y+=0.22*fbm(q*1.8,4);
    float veil=fbm(q,7)+0.26*fbm(q*vec2(1.3,4.0),5);
    return mix(c,vec3(3.1,1.42,0.74),smoothstep(0.035,0.48,veil)*0.49);
}

// Traverse a rotated grid in front-to-back order. Keep each tree inside
// its cell so both the camera and sunlight can find the same crown.
const float SPACING=0.105;
vec4 trees(vec3 ro,vec3 rd,float limit) {
    if(ro.y>1.48 && rd.y>=0.0)return vec4(-1);
    float t=max(0.0,(ro.y-1.48)/max(0.000001,-rd.y));
    const mat2 turn=mat2(0.8,0.6,-0.6,0.8);
    vec2 origin=turn*ro.xz/SPACING;
    vec2 dir=turn*rd.xz/SPACING;
    vec2 cell=floor(origin+dir*t);
    vec2 delta=1.0/max(abs(dir),vec2(0.00001));
    vec2 next=(0.5+sign(dir)*(cell+0.5-origin))*delta;
    for(int i=0;i<326;i++){
        if(t>min(limit,24.0) || ro.y+rd.y*t>1.481)break;
        vec2 seed=hash22(cell);
        vec2 root=transpose(turn)*(cell+0.5+(seed-0.5)*0.32)*SPACING;
        vec2 axis=step(next.xy,next.yx);
        t=min(next.x,next.y);
        cell+=axis*sign(dir);
        next+=axis*delta;
        if(abs(root.x)>8.0)continue;
        float along=dot(root-ro.xz,rd.xz)/max(dot(rd.xz,rd.xz),1e-6);
        vec2 offset=ro.xz+along*rd.xz-root;
        float w=length(offset);
        if(w>0.035 || along>limit+0.02 || along<0.0 || channel(root)<-0.5)continue;
        float grove=fbm(root*0.75,3)+0.12*min(abs(root.x),3.0);
        if(grove<0.22*seed.x)continue;
        float base=alpineHeight(root);
        if(base<WATER+0.04 || base>1.16)continue;
        // Thin soils and high exposure stunt the crown. Exclude cliffs.
        vec2 slope=vec2(alpineHeight(root+vec2(0.04,0)),alpineHeight(root+vec2(0,0.04)))-base;
        float health=1.0-smoothstep(0.48,1.36,base+6.0*length(slope)-0.35*grove);
        if(health<0.14)continue;
        float age=hash12(root*1345.6);
        float size=(0.073+0.171*age)*sqrt(health)*(1.0-smoothstep(17.0,24.0,along));
        float y=(ro.y+along*rd.y-base)/max(size,0.001);
        if(y<0.0 || y>1.0)continue;
        float branch=fract(y*(4.0+7.0*seed.y)+seed.x+0.21*sin(y*29.0+seed.x*7.0));
        float tuft=gradientNoise(vec2(offset.x-offset.y,y*0.35)*63.0+seed*21.0);
        // Asymmetric branch lengths along the exposed edge.
        float spread=1.0+0.34*gradientNoise(vec2(y*6.0,age*31.0)+offset*23.0);
        float radius=spread*size*(0.13+0.13*seed.x)*pow(1.0-y,0.41+0.6*seed.y)*(1.05-0.44*branch+0.57*tuft)*smoothstep(0.025,0.11+0.29*seed.x,y);
        if(w<min(0.035,radius) || w<0.016*size*(1.0-y)) {
            float side=dot(offset,ALPINE_SUN.xz)/max(radius,0.001);
            return vec4(along,y,clamp(side,-1.0,1.0),branch+tuft);
        }
    }
    return vec4(-1);
}

// Integrate a drifting, shallow inversion layer along both optical paths.
// Sampling world positions makes the mist continue through the reflection.
vec3 valleyAir(vec3 col,vec3 ro,vec3 rd,float distanceToHit) {
    vec3 haze=vec3(0.26,0.41,0.67)+vec3(1.0,0.62,0.24)*pow(max(0.0,dot(rd,ALPINE_SUN)),4.0);
    float fog=heightFog(ro,rd,distanceToHit,0.007,0.43);
    float ds=min(distanceToHit,38.0)/12.0;
    float mist=0.0;
    for(int j=0;j<12;j++){
        vec3 q=ro+rd*(float(j)+0.5)*ds;
        if(q.y>3.5)break;
        vec2 wind=q.xz*0.20-vec2(iTime*0.029,0.0);
        float height=q.y-0.62-0.85*fbm(wind,4);
        float layer=exp(-3.4*height*height);
        float densityMask=fbm(wind+vec2(2.0,q.y*1.25),4);
        mist+=layer*smoothstep(-0.24,0.25,densityMask)*smoothstep(0.0,10.0,-q.z);
    }
    return mix(mix(col,haze,fog),vec3(0.49,0.52,0.64),1.0-exp(-0.063*mist*ds));
}

vec3 landscape(vec3 ro,vec3 rd,vec3 hit,vec4 fir) {
    if(hit.x<0.0 && fir.x<0.0)return alpineSky(rd);
    if(fir.x>0.0)hit.x=fir.x;
    vec3 p=ro+rd*hit.x;
    float footprint=hit.x*2.0/(iResolution.y*LENS);
    vec3 n=calcNormal(p,max(0.002,footprint*0.55));
    vec2 face=p.xz+p.y*vec2(0.51,0.74);
    float chips=fbmLod(face*14.0,5,footprint*10.0);
    // Follow the deformed beds through vertical exposures as well as ledges.
    float bedding=p.y+0.31*p.x+0.53*fbm(face*0.83,5);
    float fracture=fbmLod(face*3.4,5,footprint*2.3);
    float strata=fbmLod(vec2((p.x+p.z)*2.1,bedding*10.0),4,footprint*5.0);
    // Project jointing onto the upright face to avoid pulling horizontal
    // texture samples into long stripes on the near-vertical scarp.
    vec2 scarp=vec2(p.x+0.63*p.z,p.y+0.18*p.x);
    float joints=fbmLod(scarp*vec2(4.2,2.7)+fracture,5,footprint*2.8);
    float grain=chips+strata*0.52+fracture*0.68+joints*0.86*(1.0-n.y);
    vec3 broad=calcNormal(p,0.17);
    float toe=alpineHeight(p.xz+0.23*broad.xz)+alpineHeight(p.xz-0.23*broad.xz)-2.0*p.y;
    float talus=smoothstep(0.02,0.15,toe)*smoothstep(0.55,0.91,broad.y);
    float retention=mix(n.y,broad.y,0.48)+0.09*clamp(toe,-0.65,0.65);
    float snow=smoothstep(SNOW_ALTITUDE-0.2,SNOW_ALTITUDE+2.0,p.y+0.8*grain)*
        smoothstep(0.44,0.72,retention+grain*0.32+0.032*p.y);
    float grass=smoothstep(0.52,0.88,n.y+grain*0.3)*(1.0-smoothstep(1.1,2.6,p.y));
    grass*=1.0-talus;
    grass*=smoothstep(WATER,WATER+0.07,p.y+grain*0.08);
    vec3 rock=vec3(0.096,0.088,0.082)*exp(1.65*grain);
    vec3 meadow=mix(vec3(0.039,0.069,0.021),vec3(0.235,0.17,0.036),
        smoothstep(-0.25,0.45,fbm(p.xz*1.34,5)+0.65*grain));
    // Small meadow tussocks and a broken shingle band at the waterline.
    float grit=fbmLod(p.xz*51.0,3,footprint*27.0);
    meadow*=exp(1.35*grit+0.65*chips);
    rock*=exp(grit+talus*0.32)*mix(0.29,1.0,smoothstep(WATER,WATER+0.05,p.y));
    vec3 albedo=mix(mix(rock,meadow,grass),vec3(0.84,0.91,1.0),snow);
    float shadow=softShadow(p+n*0.025,ALPINE_SUN,0.023,18.0,18.0);
    if(fir.x>0.0) {
        grass=1.0;
        snow=0.0;
        n=normalize(vec3(-fir.z,0.45,0.45));
        albedo=vec3(0.018,0.046,0.024)*(0.15+fir.y)*(0.7+0.6*fir.w);
    } else if(p.y<1.1 && shadow>0.0) {
        if(trees(p+vec3(0,0.004,0),ALPINE_SUN,1.0).x>0.0)shadow*=0.035;
    }
    // The sun clears the western ridge first at the summit. A band of
    // broken cloud shades the basin while its shadow drifts across the shore.
    vec2 sunPlane=p.xz+ALPINE_SUN.xz*(16.0-p.y)/max(ALPINE_SUN.y,0.01);
    float gap=fbm(sunPlane*0.11-vec2(0.008*iTime,0.0),4);
    shadow*=mix(0.10,1.0,smoothstep(-0.07,0.23,gap+0.095*p.y));
    vec3 col=shadePBR(n,-rd,ALPINE_SUN,albedo,0.84,0.0)*vec3(6.7,2.65,1.17)*shadow;
    if(fir.x>0.0)col=albedo*vec3(4.5,2.7,0.85)*shadow*max(0.0,fir.z+0.4*fir.y);
    col+=albedo*hemisphereLight(n,vec3(0.075,0.152,0.31),vec3(0.055,0.046,0.053));
#if DEBUG_MODE == 1
    return vec3(p.y/16.0);
#elif DEBUG_MODE == 2
    return n*0.5+0.5;
#elif DEBUG_MODE == 3
    return vec3(grass,1.0-grass,0.0)*(1.0-snow)+vec3(0,0,snow);
#endif
    return valleyAir(col,ro,rd,hit.x);
}

vec3 alpineRender(vec2 coord) {
    vec2 uv=(2.0*coord-iResolution.xy)/iResolution.y;
    // The forward and lateral moves share a phase. The target stays ahead.
    float travel=0.25*iTime;
    vec3 ro=vec3(0.2+0.68*sin(travel*0.4),0.96,10.0-1.6*sin(travel/2.5));
    ro.y=max(ro.y,alpineHeight(ro.xz)+0.7);
    vec3 rd=cameraRay(cameraMatrix(ro,ro+vec3(-0.066,-0.012,-1.0),0.0),uv,LENS);
    vec3 hit=traceAlpine(ro,rd);
#if DEBUG_MODE == 4
    return debugHeat(hit.z/float(ALPINE_TRACE_STEPS));
#endif
    vec4 fir=trees(ro,rd,hit.x<0.0 ? FAR_DISTANCE : hit.x);
    vec3 p=ro+hit.x*rd;
#if DEBUG_MODE == 0
    if(fir.x<0.0 && hit.x>0.0 && p.y<WATER+0.0001) {
        float depth=max(WATER-alpineHeight(p.xz),0.0);
        vec2 q=p.xz-vec2(0,iTime*0.135);
        vec3 ripple=gradientNoiseD(q*vec2(4.0,17.0)+fbm(q*3.0,3));
        vec3 swell=gradientNoiseD(p.xz*vec2(1.6,4.2)-vec2(iTime*0.27,iTime*0.52));
        vec2 tilt=(ripple.yz*vec2(0.0014,0.003)+swell.yz*0.002)*smoothstep(0.0,0.12,depth);
        // Distant ripples occupy a fraction of a pixel at grazing angles.
        tilt*=1.0-0.81*smoothstep(4.0,14.0,hit.x);
        vec3 wn=normalize(vec3(tilt.x,1,tilt.y));
        vec3 r=reflect(rd,wn);
        p.y=WATER+0.003;
        // One reflected ray. Stop at the first solid surface.
        vec3 bounce=traceAlpine(p,r);
        vec4 reflectedFir=trees(p,r,bounce.x<0.0 ? FAR_DISTANCE : bounce.x);
        vec3 reflection=landscape(p,r,bounce,reflectedFir);
        // Unpolarized dielectric Fresnel for air to cold fresh water.
        const float eta=1.333;
        float ci=clamp(-dot(rd,wn),0.0,1.0);
        float ct=sqrt(1.0-(1.0-ci*ci)/(eta*eta));
        float rs=(ci-eta*ct)/(ci+eta*ct);
        float rp=(eta*ci-ct)/(eta*ci+ct);
        float f=0.5*(rs*rs+rp*rp);
        vec3 body=vec3(0.001,0.013,0.017)*smoothstep(0.0,0.12,depth);
        return valleyAir(mix(body,reflection,f),ro,rd,hit.x);
    }
#endif
    return landscape(ro,rd,hit,fir);
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
#if DEBUG_MODE == 0
    // Fixed subpixel samples keep the canopy stable without frame history.
    vec3 col=vec3(0);
    for(int i=0;i<3;i++){
        vec2 offset=vec2(-0.31,-0.21);
        if(i==1)offset=vec2(0.02,0.36);
        if(i==2)offset=vec2(0.29,-0.15);
        col+=tonemapAgX(alpineRender(fragCoord+offset)*1.15);
    }
    col=linearToSrgb(col/3.0)+ditherTPDF(fragCoord,iFrame);
#else
    vec3 col=alpineRender(fragCoord);
#endif
    fragColor=vec4(col,1.0);
}
