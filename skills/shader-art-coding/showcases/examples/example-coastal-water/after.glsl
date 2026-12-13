// Coastal water: analytic finite-depth waves, refracted seabed, reflected land, exact interface Fresnel,
// RGB Beer-Lambert attenuation, scattered-light approximation, shore/crest foam, GGX glints and filtered ripples.
// Single-pass visual study, not fluid simulation: caustics are artistic; reflected waves/multiple scattering are omitted.
// @render time=5.0
// @variant QUALITY=1
// @variant QUALITY=3
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6
#define QUALITY 2 // 1 interactive: sky reflection | 2 high: land reflection | 3 still: 4x AA, more waves/steps
#define DEBUG_MODE 0 // 0 beauty | 1 optical path | 2 normals | 3 foam | 4 primary steps | 5 Fresnel | 6 transmission
const int WATER_AA=QUALITY==3?4:1;
const int WATER_WAVES=QUALITY==3?12:8;
const int WATER_STEPS=QUALITY==3?240:180;
const vec3 COAST_SUN=normalize(vec3(0.68,0.52,-0.705));
const vec3 EXTINCTION=vec3(0.42,0.085,0.045); // illustrative clear turquoise water, 1/m
const float WATER_IOR=1.333;
const float WATER_FAR=95.0;

const float FOCAL=2.04;

// Cut the spur with a sea cave oriented down the prevailing swell.
// Positive field values are outside. Keep the floor below the arch intact.
float coastField(vec3 p) {
    vec2 x=p.xz;
    float sand=-2.02+0.63*gradientNoise(x*0.35)-9.7*smoothstep(2.0,19.0,-x.y);
    if(x.y < -33.0 || abs(x.x)>31.0)return p.y-sand;
    vec2 q=x+0.37*vec2(gradientNoise(x*0.54),gradientNoise(x*0.79+14.0));
    // A resistant pale cap over recessive ochre beds. The same dipping
    // boundary controls both the cut into the wall and its mineral colour.
    float dip=p.y+0.24*p.x+0.11*p.z;
    float erode=gradientNoise(vec2(0.77*x.x-0.36*x.y,min(dip,2.4)*1.58));
    float hard=smoothstep(-0.17,0.08,dip+0.26*erode);
    float flute=gradientNoise(vec2(1.73*x.x+0.38*x.y,0.39*min(dip,2.4)));
    vec2 u=q+vec2(7.7,10.0);
    u.y+=0.51*u.x-0.36*hard-0.40*erode-0.50*flute;
    u.y-=1.12*exp(-0.91*(u.x+1.74)*(u.x+1.74));
    u.y+=0.72*exp(-1.5*(u.x+3.55)*(u.x+3.55));
    u.y+=0.24*exp(-5.0*abs(p.y-0.26));
    u.x+=0.32*erode-0.41*hard;
    float r=max(abs(u.y)*1.76,u.x);
    float spur=min(5.28-0.18*u.x-0.09*u.y*u.y, (5.95-r)*3.05);
    spur=min(spur,2.7*(u.x+9.0));
    float high=gradientNoise(q*0.44)*1.05+0.44*gradientNoise(q*1.17);
    spur+=high;
    vec2 b=q-vec2(11.8,-19.0);
    b.x+=0.43*b.y;
    float stack=min(4.3-0.79*abs(b.x+0.78)-0.47*b.y,3.0*(2.75-length(b*vec2(0.74,1.0))))+high;
    stack=max(stack,min(2.7-0.8*b.y,3.4*(1.08-length(b-vec2(2.6,0.48))))+high);
    float rock=max(spur,stack);
    rock=max(rock,min(1.33+0.4*high,2.0*(1.24-length(q-vec2(7.4,-17.2)))));
    // Wave-cut platforms and detached blocks dip toward the channel.
    vec2 v=q+vec2(5.3,4.7);
    float toe=min(0.43-0.10*v.x+0.48*high,1.95*(1.16-length(v*vec2(0.29,0.87))));
    float platform=min(0.64+0.12*x.x,1.7*(1.04-length((q-vec2(-3.7,3.9))*vec2(0.62,1.14))))+high*0.52;
    float shelf=min(0.31+0.47*high,2.25*(1.15-length((q-vec2(4.17,2.36))*vec2(0.53,1.0))));
    float talus=min(1.64+0.13*x.x+high,2.55*(1.48-length((q-vec2(-8.82,-3.83))*vec2(0.67,1.12))));
    rock=max(rock,max(max(talus,toe),max(platform,shelf)));
    // Weathering follows tilted beds, with steep joints along strike.
    float joint=gradientNoise(q*vec2(1.35,0.68));
    float relief=0.33*joint+0.134*gradientNoise(x*3.8)+0.049*gradientNoise(x*9.4);
    rock+=relief-0.29*exp(-14.0*abs(joint-0.08));
    float d=p.y-rock;
    float strata=gradientNoise(vec2(x.x+0.51*x.y,dip*4.25));
    d-=smoothstep(-0.5,1.2,p.y)*(1.0-smoothstep(3.2,4.2,p.y))*(0.41*strata+0.15*gradientNoise(p*5.4));
    if(x.x<0.0 && x.y< -2.0) {
        float across=x.x+5.54-0.29*(x.y+10.0)+0.13*p.y;
        float cave=2.02-length(vec2(across,(p.y-0.04)*0.66));
        cave+=0.21*high+0.13*gradientNoise(vec2(across,p.y)*2.4);
        d=max(d,3.0*min(cave,p.y+1.4));
    }
    // Broken shoal oblique to the incoming swell.
    float bar=abs(x.y+1.95-0.42*x.x+0.48*high);
    float shelfTop=-0.63-0.55*bar+0.21*joint+0.12*high-0.74*smoothstep(0.75,3.2,x.x);
    float reef=-1.85+0.71*high+0.49*joint+relief-9.5*smoothstep(1.5,12.0,-x.y);
    return min(d,p.y-max(max(sand,reef),shelfTop));
}

vec3 coastBedNormal(vec3 p,float eps) {
    vec2 e=vec2(eps,0.0);
    vec3 n=vec3(coastField(p+e.xyy)-coastField(p-e.xyy),
                coastField(p+e.yxy)-coastField(p-e.yxy),
                coastField(p+e.yyx)-coastField(p-e.yyx));
    return dot(n,n)>1e-12?normalize(n):vec3(0,1,0);
}

vec4 coastWaves(vec2 p,float footprint) {
    vec4 sum=vec4(0.0);
    // Bend the two longest wave trains. Chain rule keeps the slope
    // consistent with the displaced phase even at grazing incidence.
    vec3 bend=gradientNoiseD(p*0.26);
    vec2 axis=vec2(0.85,0.53);
    for(int i=0;i<WATER_WAVES;i++) {
        float fi=float(i);
        float angle=1.88+fi*2.39996;
        float wavelength=5.9*pow(0.634,fi);
        float amp=0.105*pow(0.526,fi);
        // Fixed reference depth in phase avoids spatially varying frequency drifting out of phase along the shore.
        float warp=i<2?0.92:0.0;
        vec4 wave=waterWaveD(p+warp*axis*bend.x+vec2(fi*1.37,fi*0.79+0.84),iTime,vec2(cos(angle),sin(angle)),wavelength,amp,3.0,footprint);
        wave.yz+=warp*0.26*bend.yz*dot(wave.yz,axis);
        // Second harmonic sharpens the arriving crest. Use the filtered
        // height so distant slopes relax together with their displacement.
        if(i==0){
            float h=wave.x;
            wave.w=(1.0+4.6*h)*wave.w+4.6*dot(wave.yz,wave.yz);
            wave.yz*=1.0+4.6*h;
            float filteredAmp=amp*smoothstep(2.0,6.0,wavelength/max(footprint,1e-6));
            wave.x+=2.3*(h*h-0.5*filteredAmp*filteredAmp);
        }
        sum+=wave;
    }
    // Short wind ripples decorrelate the regular wave fronts. Include the
    // gradient of the displacement and leave the crest cue to the swell.
    float keep=1.0-smoothstep(0.03,0.126,footprint);
    vec3 ripple=simplexNoiseD(p*3.9-vec2(0.52,0.94)*iTime,1.8*iTime);
    sum.xyz+=0.00355*keep*ripple*vec3(1.0,3.9,3.9);
    return sum;
}

vec2 traceCoast(vec3 ro,vec3 rd,bool includeWater,int maxSteps) {
    float t=0.01,previous=0.0,steps=0.0;
    float closing=abs(rd.y)+5.4*length(rd.xz);
    for(int i=0;i<WATER_STEPS;i++) {
        if(i>=maxSteps)break;
        steps=float(i+1);
        vec3 p=ro+rd*t;
        float gap=coastField(p)/closing;
        if(includeWater) {
            float water=p.y-0.25;
            if(p.y<0.28) {
                float fp=2.0*t/(iResolution.y*FOCAL*max(abs(rd.y),0.1));
                water=p.y-coastWaves(p.xz,fp).x;
            }
            gap=min(gap,water/(abs(rd.y)+0.89));
        }
        if(gap<0.0) {
            float lo=previous,hi=t;
            for(int j=0;j<10;j++) {
                float mid=0.5*(lo+hi);
                vec3 q=ro+rd*mid;
                float d=coastField(q);
                if(includeWater && q.y<0.28) {
                    float fp=2.0*mid/(iResolution.y*FOCAL*max(abs(rd.y),0.1));
                    d=min(d,q.y-coastWaves(q.xz,fp).x);
                }
                if(d>0.0)lo=mid;else hi=mid;
            }
            return vec2(0.5*(lo+hi),steps);
        }
        previous=t;
        t+=max(gap,0.012+0.0019*t);
        if(p.y>7.0 && rd.y>=0.0)break;
        if(t>WATER_FAR)break;
    }
    if(includeWater && rd.y < -0.0001) return vec2(max(0.01,-ro.y/rd.y),steps);
    return vec2(-1.0,steps);
}

// Distant headlands live in the environment, shared by direct and reflected rays.
vec3 coastSky(vec3 rd) {
    float y=max(rd.y,0.0);
    float mu=clamp(dot(rd,COAST_SUN),0.0,1.0);
    float glow=pow(mu,8.0);
    vec3 haze=mix(vec3(1.05,1.21,1.4),vec3(2.38,1.26,0.56),glow);
    vec3 c=mix(haze,vec3(0.038,0.162,0.375),1.0-exp(-5.8*y));
    vec2 uv=rd.xz/(y+0.095)*vec2(0.71,1.24)+vec2(0.009*iTime,0.0);
    float mass=fbm(uv*0.66,6)+0.22*fbm(uv*4.5,4);
    float cloud=smoothstep(-0.08,0.28,mass);
    vec3 cloudLight=mix(vec3(2.2,1.69,1.25),vec3(0.44,0.46,0.54),smoothstep(0.04,0.59,mass));
    c=mix(c,cloudLight,cloud*0.69);
    c+=vec3(2.95,1.58,0.78)*(glow+3.0*pow(mu,220.0));
    for(int i=0;i<3;i++){
        float f=float(i);
        float x=rd.x*4.5+f*13.3;
        float ridge=0.114+0.16*fbm(vec2(x,3.1),6)-f*0.058-0.123*exp(-10.0*(rd.x-0.23)*(rd.x-0.23));
        vec3 mountain=mix(vec3(0.085,0.135,0.19),haze,clamp(0.59-0.23*f+0.31*glow-1.2*y,0.0,1.0));
        c=mix(c,mountain,1.0-smoothstep(ridge-0.0015,ridge+0.0015,y));
    }
    return c;
}

// Increasing intervals resolve contact first. Penumbra expands with blocker distance.
float coastLight(vec3 p,vec3 l) {
    float vis=1.0,t=0.055;
    for(int i=0;i<29;i++){
        vec3 q=p+t*l;
        float gap=coastField(q);
        vis=min(vis,clamp(9.0*(gap+0.04)/t,0.0,1.0));
        if(vis<=0.0 || q.y>7.0)break;
        t+=max(0.04+0.138*t,0.19*gap);
    }
    return vis;
}

vec3 shadeCoastBed(vec3 p,vec3 n,bool submerged,float footprint,vec3 view) {
    float dip=p.y+0.24*p.x+0.11*p.z;
    vec2 uv=vec2(p.x-0.52*p.z,dip);
    float pore=fbmLod(uv*6.7,5,footprint*3.4);
    float strata=fbmLod(uv*vec2(0.42,3.5)+0.11*pore,5,footprint*2.9);
    float runoff=fbmLod(uv*vec2(2.3,0.25),4,footprint*1.7);
    float grain=gradientNoise(p*33.0)*(1.0-smoothstep(0.012,0.042,footprint));
    float cap=smoothstep(-0.19,0.10,dip+0.26*gradientNoise(vec2(0.77*p.x-0.36*p.z,dip*1.58))+0.16*pore);
    vec3 stone=mix(vec3(0.29,0.155,0.08),vec3(0.64,0.49,0.33),cap);
    float stain=smoothstep(-0.16,0.33,runoff+0.41*pore+0.14*grain);
    stone*=mix(vec3(0.63,0.60,0.55),vec3(1.2,1.22,1.25),stain);
    stone*=clamp(0.96+strata*0.62+pore*0.48+runoff*0.42+grain*0.35,0.21,1.62);
    float tide=p.y+0.18*pore+0.08*runoff;
    float damp=1.0-smoothstep(0.24,0.55,tide);
    vec3 algae=mix(vec3(0.024,0.021,0.013),vec3(0.063,0.068,0.025),
                   smoothstep(-0.11,0.31,pore+grain*0.4+0.2*n.y));
    stone=mix(stone,algae,damp);
    vec4 colony=voronoi(uv*36.0,0.95);
    float ring=1.0-smoothstep(0.038,0.23,abs(colony.x-0.24));
    float shells=ring*smoothstep(-0.09,0.41,grain+0.62*pore)*(1.0-smoothstep(0.048,0.22,abs(tide-0.29)));
    stone+=vec3(0.32,0.28,0.21)*shells;
    vec4 flake=gradientNoiseD(p*vec3(10.0,22.0,10.0));
    vec3 slope=flake.yzw-n*dot(n,flake.yzw);
    n=normalize(n+0.23*slope*(1.0-smoothstep(0.018,0.065,footprint)));
    float plants=smoothstep(2.25,3.6,p.y)*smoothstep(0.52,0.82,n.y+pore*0.61)
                *smoothstep(-0.26,0.0,runoff+pore);
    vec3 albedo=mix(stone,vec3(0.064,0.091,0.016)*max(0.3,1.0+pore*2.0),plants);
    vec3 light=COAST_SUN;
    float focus=1.0;
    if(submerged){
        float sand=smoothstep(0.41,0.82,n.y)*smoothstep(0.42,1.36,-p.y+grain*0.28);
        albedo=mix(albedo,vec3(0.63,0.55,0.37)*(0.86+0.35*grain),sand);
        light=-refract(-COAST_SUN,vec3(0,1,0),1.0/WATER_IOR);
        vec2 u=p.xz-light.xz*p.y/light.y;
        vec2 warp=vec2(simplexNoiseD(u*1.3,iTime).x,simplexNoiseD(u*1.6+9.0,-iTime).x);
        vec4 cells=voronoi(u*1.95+0.48*warp+0.15*iTime,0.93);
        float edge=cells.y-cells.x;
        focus+= (2.25*exp(-13.0*edge)-0.39)*(1.0-smoothstep(0.018,0.105,footprint));
    }
    float vis=coastLight(p+0.036*n,light);
    vec3 direct=vec3(4.05,3.14,2.05)*max(dot(n,light),0.0)*vis*focus;
    vec3 ambient=hemisphereLight(n,vec3(0.31,0.40,0.57),vec3(0.028,0.065,0.093));
    float cavity=0.0;
    for(int i=0;i<4;i++){
        float a=float(i)*1.570796+0.4;
        cavity+=clamp((-coastField(p+0.42*vec3(cos(a),0.0,sin(a))))/0.42,0.0,1.0);
    }
    vec3 color=albedo*(direct+ambient)*(1.0-0.21*cavity);
    if(!submerged) {
        // Damp rock catches a broad sky reflection with sharp raking facets.
        vec3 mirrorDir=reflect(-view,n);
        float film=damp*(0.66+0.34*exp(-abs(tide)*4.6));
        float f=fresnelDielectric(max(0.0,dot(view,n)),1.0,WATER_IOR);
        color+=film*(vec3(0.22,0.33,0.43)*f*smoothstep(-0.1,0.57,mirrorDir.y)
                    +vis*vec3(2.72,2.04,1.33)*specularGGX(n,view,COAST_SUN,0.32,vec3(0.023)));
    }
    if(submerged)color*=beerTransmittance(EXTINCTION,max(-p.y,0.0)/light.y);
    return color;
}

vec3 renderCoast(vec2 coord) {
    vec2 uv=(2.0*coord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(0.3,2.91,8.3);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(-0.58,0.23,-7.5),0.0),uv,FOCAL);
    // Direct disk only. GGX accounts for the sun on water.
    vec3 sky=coastSky(rd)+vec3(95.0,62.0,29.0)*sunDisk(rd,COAST_SUN,0.012,0.002);
    vec2 hit=traceCoast(ro,rd,true,WATER_STEPS);
#if DEBUG_MODE == 4
    return debugHeat(hit.y/float(WATER_STEPS));
#endif
#if DEBUG_MODE != 0
    if(hit.x<0.0)return vec3(0.0);
#else
    if(hit.x<0.0)return sky;
#endif
    vec3 p=ro+rd*hit.x;
    float footprint=2.0*hit.x/(iResolution.y*FOCAL);
    float bed=p.y-coastField(p);
    vec3 col;
    vec4 waves=coastWaves(p.xz,footprint/max(abs(rd.y),0.1));
    if(p.y-waves.x>=coastField(p)) {
#if DEBUG_MODE != 0
        return vec3(0.0);
#endif
        vec3 n=coastBedNormal(p,max(footprint,0.003));
        col=shadeCoastBed(p,n,false,footprint,-rd);
    } else {
        vec3 n=normalize(vec3(-waves.y,1.0,-waves.z));
        vec3 v=-rd;
        float F=fresnelDielectric(max(dot(n,v),0.0),1.0,WATER_IOR);
        // Integrate toward a rough, unresolved horizon as the footprint grows.
        float distant=smoothstep(14.0,48.0,hit.x);
        vec3 refracted=refract(rd,n,1.0/WATER_IOR);
        vec2 bottomHit=traceCoast(p-n*0.006,refracted,false,WATER_STEPS);
        float path=bottomHit.x>0.0?bottomHit.x:30.0;
        vec3 bottomPoint=p-n*0.006+refracted*path;
        float blur=footprint*(1.0+0.50*min(3.0,path));
        vec3 bottomColor=shadeCoastBed(bottomPoint,coastBedNormal(bottomPoint,max(0.016,blur)),true,blur,-refracted);
        vec3 T=beerTransmittance(EXTINCTION,path);
        vec3 body=bottomColor*T+vec3(0.004,0.054,0.089)*(1.0-T); // approximate in-scattered body light
        vec3 reflected=reflect(rd,n);
        vec3 reflection=coastSky(normalize(vec3(reflected.x,max(reflected.y,0.01),reflected.z)));
#if QUALITY >= 2
        vec2 reflectedHit=traceCoast(p+n*0.015,reflected,false,WATER_STEPS);
        if(reflectedHit.x>0.0) {
            vec3 rp=p+n*0.015+reflected*reflectedHit.x;
            float above=rp.y-coastWaves(rp.xz,footprint+0.012*reflectedHit.x).x;
            if(above>0.0) {
                float blurLand=footprint+0.006*reflectedHit.x;
                vec3 land=shadeCoastBed(rp,coastBedNormal(rp,max(0.014,blurLand)),false,blurLand,-reflected);
                reflection=mix(reflection,land,smoothstep(0.0,0.09+blurLand,above));
            }
        }
#endif
        float unresolved=smoothstep(0.02,0.18,footprint/max(abs(rd.y),0.1));
        reflection=mix(reflection,vec3(0.21,0.38,0.58),0.28*unresolved);
        float rough=mix(0.128,0.174,unresolved);
        vec3 glint=specularGGX(n,v,COAST_SUN,rough,vec3(0.02037))*vec3(1.29,0.94,0.61);
        float lit=coastLight(p+vec3(0,0.025,0),COAST_SUN);
        reflection=mix(reflection,vec3(0.16,0.32,0.46),0.81*distant);
        glint*=lit;
        // Swell drives the surge. Short ripples only modulate the surface
        // normal, so their rapid curvature cannot advect the entire foam field.
        vec2 axis=vec2(cos(1.88),sin(1.88));
        vec2 front=p.xz+vec2(0.0,0.84)+0.92*vec2(0.85,0.53)*gradientNoise(p.xz*0.26);
        vec4 swell=waterWaveD(front,iTime,axis,5.9,0.105,3.0,footprint);
        float surge=smoothstep(-0.093,0.084,swell.x+dot(axis,swell.yz)*0.37);
        float shore=0.0;
        for(int j=0;j<8;j++){
            float a=float(j)*0.785398;
            vec3 q=p+vec3(cos(a),0.0,sin(a))*(0.49+0.26*surge);
            shore+=smoothstep(-0.38,0.42,-coastField(q));
        }
        float shallow=smoothstep(-1.14,-0.09,bed);
        float wash=clamp(0.215*shore+shallow*0.39,0.0,1.0);
        vec2 drift=p.xz+1.46*swell.yz-0.085*iTime*axis;
        vec2 curl=vec2(simplexNoiseD(drift*1.7,iTime*0.7).x,simplexNoiseD(drift*1.8+17.0,-iTime*0.66).x);
        drift+=0.15*curl;
        float bubbles=fbmLod(drift*6.1,4,footprint*3.5);
        vec4 cell=voronoi(drift*6.8,0.94);
        float lace=exp(-9.0*(cell.y-cell.x));
        float resolved=1.0-smoothstep(0.012,0.036,footprint);
        float fizz=gradientNoise((p.xz+0.035*curl+0.6*swell.yz)*32.0-iTime*axis)*resolved;
        lace=mix(0.19,lace,1.0-smoothstep(0.025,0.092,footprint));
        float pulse=wash*(0.25+0.25*surge)+0.10*shallow*surge;
        // White streak on the spilling crest as it crosses the shoal.
        float breaker=smoothstep(-1.85,-0.69,bed)*smoothstep(0.005,0.094,swell.x)
                     *smoothstep(-0.046,0.052,-dot(axis,swell.yz)+0.06*bubbles);
        pulse+=breaker*(1.09+0.64*bubbles+0.28*curl.x)*(1.0-shallow*0.91);
        float foam=smoothstep(0.29,1.04,pulse+wash*(1.08*bubbles+0.54*lace+0.78*fizz));
        foam+=0.25*(1.0-smoothstep(0.01,0.13,p.y-bed));
        foam+=0.42*smoothstep(1.5,4.0,-waves.w)*shallow*surge*(1.0-unresolved);
        foam=clamp(foam,0.0,1.0)*(0.74+0.22*lace);
        float froth=clamp(0.82+0.38*bubbles+0.14*lace+0.58*fizz,0.45,1.16);
        col=mix(body*(1.0-F)+reflection*F+glint,froth*(vec3(0.37,0.45,0.53)+lit*vec3(1.72,1.48,1.26)),foam);
#if DEBUG_MODE == 1
        return vec3(path/12.0);
#elif DEBUG_MODE == 2
        return n*0.5+0.5;
#elif DEBUG_MODE == 3
        return vec3(foam);
#elif DEBUG_MODE == 5
        return vec3(F);
#elif DEBUG_MODE == 6
        return T;
#endif
    }
    return mix(col,vec3(0.44,0.55,0.67),1.0-exp(-hit.x*0.0025-0.52*smoothstep(18.0,86.0,hit.x)));
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
    vec3 col=vec3(0.0);
    for(int i=0;i<WATER_AA;i++) {
        vec3 c=renderCoast(fragCoord+(WATER_AA>1?aaOffset(i):vec2(0.0)));
#if DEBUG_MODE == 0
        c=tonemapAgX(c*0.79);
        c=max(vec3(0.0),mix(vec3(dot(c,vec3(0.2126,0.7152,0.0722))),c,1.17));
#endif
        col+=c/float(WATER_AA);
    }
#if DEBUG_MODE == 0
    col=linearToSrgb(col)+ditherTPDF(fragCoord,iFrame);
#endif
    fragColor=vec4(col,1.0);
}
