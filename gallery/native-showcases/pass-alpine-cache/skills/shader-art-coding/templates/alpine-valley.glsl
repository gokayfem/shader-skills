// Alpine valley: designed lowland corridor, multiscale ridges, snow accumulation, strata and aerial depth.
// A heightfield cannot make overhangs. The controlled valley is not a drainage/erosion simulation.
// @render time=0.0
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=4
#define DEBUG_MODE 0 // 0 beauty | 1 elevation | 2 normal | 3 grass/rock/snow | 4 steps
const vec3 ALPINE_SUN=normalize(vec3(-0.43,0.302,-1.0));
const float SNOW_ALTITUDE=1.72;
const float FAR_DISTANCE=70.0;
const int ALPINE_TRACE_STEPS=320;

float alpineValleyMask(float x) { return 1.0-exp(-0.085*x*x); }

// For each axis, quintic corner weights give mean squared offset <= f*(1-f) <= 1/4.
// Unit gradients thus bound |gradientNoise| by sqrt(1/2). Six eroded octaves sum to
// at most 1.393, while |fbm| and ridgedFbm stay below 1. Round bounds outward.
float alpineCeiling(float x) { return 0.25 + 13.2 * alpineValleyMask(x); }

bool alpineMayHit(vec3 p) {
#ifdef ALPINE_CACHE
    // A bilinear height lookup is cheap and can span either side of the procedural bound.
    return true;
#else
    if (p.y > alpineCeiling(p.x)) return false;
    // The last four eroded octaves contribute at most sqrt(1/2) * (1/4 + ... + 1/32).
    // Reject air after two bands, before computing the 17-band terrain.
    float low = erodedFbm(p.xz * vec2(0.30, 0.25) + vec2(2.0, 7.0), 2);
    return p.y <= 0.25 + (7.3 + 5.58 * low) * alpineValleyMask(p.x);
#endif
}

float alpineHeight(vec2 p) {
    float valley=alpineValleyMask(p.x);
    float peaks=0.65+1.8*erodedFbm(p*vec2(0.30,0.25)+vec2(2.0,7.0),6)
                +0.35*ridgedFbm(p*0.2,4);
    float broad=0.5+0.5*fbm(p*0.12,4);
    float detail=0.06*fbm(p*1.8,3);
    return 0.18+(1.3+3.1*peaks+1.0*broad)*valley+detail;
}

vec2 map(vec3 p) {return vec2((p.y-alpineHeight(p.xz))*0.12,1.0);}

// Coarse-to-fine heightfield intersection. Distance-proportional sampling avoids the asymptotic
// slowdown of a small globally scaled gap near the horizon; crossings are refined by bisection.
vec3 traceAlpine(vec3 ro,vec3 rd) {
    float t=0.02,previous=0.0;
    for(int i=0;i<ALPINE_TRACE_STEPS;i++) {
        vec3 p=ro+rd*t;
        if (rd.y >= 0.0 && p.y > 13.45) break;
        if (alpineMayHit(p) && p.y < alpineHeight(p.xz)) {
            float lo=previous,hi=t;
            for(int j=0;j<10;j++) {
                float mid=0.5*(lo+hi);
                vec3 q=ro+rd*mid;
                if(q.y>alpineHeight(q.xz))lo=mid;else hi=mid;
            }
            return vec3(0.5*(lo+hi),1.0,float(i));
        }
        previous=t;
        t+=0.04+0.015*t;
        if(t>FAR_DISTANCE)break;
    }
    return vec3(-1.0,0.0,float(ALPINE_TRACE_STEPS));
}

// A high cloud deck and forward scattering around the setting sun.
vec3 alpineSky(vec3 rd) {
    float d=length(rd-ALPINE_SUN);
    vec2 q=rd.xz/max(0.055,rd.y+0.055);
    float drift=iTime*2.09439510239;
    q+=vec2(0.034*sin(drift),0.012*cos(drift));
    q*=vec2(1.3,1.9);
    q+=0.43*fbm(q,4);
    float cirrus=fbm(q,6)+0.13*fbm(q*5.7,3);
    float cloud=smoothstep(-0.11,0.34,cirrus)*smoothstep(0.01,0.17,rd.y);
    vec3 sky=mix(vec3(2.45,1.26,0.65),vec3(0.075,0.19,0.42),smoothstep(0.0,0.53,rd.y));
    vec3 vapor=mix(vec3(2.6,1.06,0.5),vec3(0.32,0.28,0.37),smoothstep(-0.05,0.33,cirrus));
    vec3 sun=vec3(1.0,0.51,0.19)*(0.084/(0.008+d*d)+24.0*exp(-45.0*d));
    return mix(sky,vapor,cloud)+sun*(1.0-cloud*0.6);
}

// Approximate skylight visibility from four opposing horizon pairs.
float alpineOpen(vec3 p) {
    float shade=0.0;
    for(int i=0;i<8;i++) {
        float a=float(i)*0.78539816;
        float r=(i%2==0)?0.26:1.3;
        float h=alpineHeight(p.xz+r*vec2(cos(a),sin(a)))-p.y;
        shade+=max(h,0.0)*inversesqrt(h*h+r*r);
    }
    return clamp(1.0-0.22*shade,0.14,1.0);
}

// Fresnel reflection of a second terrain ray. Use a low-frequency
// shading model in the reflection to avoid subpixel glints on the water.
vec3 alpineLake(vec3 p,vec3 rd,float footprint) {
    float a=iTime*2.09439510239;
    vec2 wind=vec2(cos(a),sin(a));
    vec3 ripples=gradientNoiseD(p.xz*vec2(5.0,22.0)+wind*0.61);
    vec3 capillary=gradientNoiseD(p.xz*vec2(19.0,59.0)-wind.yx*0.85);
    vec2 slope=ripples.yz*vec2(0.004,0.016)+capillary.yz*vec2(0.003,0.009)*
               (1.0-smoothstep(0.006,0.023,footprint));
    vec3 normal=normalize(vec3(slope.x,1.0,slope.y));
    vec3 r=reflect(rd,normal);
    vec3 origin=p+vec3(0,0.004,0);
    vec3 hit=traceAlpine(origin,r);
    vec3 reflected=alpineSky(r);
    if(hit.x>0.0) {
        vec3 q=origin+r*hit.x;
        vec3 n=calcNormal(q,0.054);
        float ice=smoothstep(1.8,2.1,q.y)*smoothstep(0.48,0.8,n.y);
        reflected=mix(vec3(0.033,0.048,0.065),vec3(0.23,0.35,0.5),ice);
        reflected+=vec3(1.0,0.48,0.18)*max(dot(n,ALPINE_SUN),0.0)*smoothstep(1.3,4.0,q.y)*(0.35+ice);
        reflected=mix(reflected,vec3(1.24,0.84,0.56),heightFog(p,r,hit.x,0.028,0.29));
    }
    float depth=max(0.0,p.y-alpineHeight(p.xz));
    vec3 body=mix(vec3(0.064,0.06,0.034),vec3(0.008,0.051,0.058),1.0-exp(-depth*26.0));
    float F=0.02+0.98*pow(1.0-clamp(dot(-rd,normal),0.0,1.0),5.0);
    return mix(body,reflected,F);
}

// March directly toward the light, measuring the minimum tangent
// clearance. The penumbra grows with blocker distance.
float alpineSunlight(vec3 p,vec3 n) {
    float t=0.052;
    float visibility=1.0;
    vec3 origin=p+0.035*n;
    for(int i=0;i<60;i++) {
        vec3 q=origin+t*ALPINE_SUN;
        float gap=q.y-alpineHeight(q.xz);
        visibility=min(visibility,smoothstep(-0.026,0.046,gap/t));
        if(visibility<0.001 || t>26.0)break;
        t+=0.029+0.081*t;
    }
    return visibility;
}

vec3 alpineRender(vec2 coord) {
    vec2 uv=(2.0*coord-iResolution.xy)/iResolution.y;
    vec3 ro=vec3(0.15,2.1,10.0-0.25*iTime);
    ro.y=max(ro.y,alpineHeight(ro.xz)+0.7);
    vec3 rd=cameraRay(cameraMatrix(ro,vec3(0.0,1.9,-15.0),0.0),uv,1.8);
    vec3 hit=traceAlpine(ro,rd);
#if DEBUG_MODE == 4
    return debugHeat(hit.z/float(ALPINE_TRACE_STEPS));
#endif
    if(hit.x<0.0)return alpineSky(rd);
#if defined(ALPINE_CACHE) && DEBUG_MODE == 0
    // The atlas brackets the first crossing cheaply. Recover short wavelengths
    // for nearby material coordinates, staying close to that surface.
    if(hit.x<30.0) {
        float a=max(0.0,hit.x-0.082),b=hit.x+0.082;
        vec3 u=ro+a*rd,v=ro+b*rd;
        if(u.y>alpineHeightExact(u.xz) && v.y<alpineHeightExact(v.xz)) {
            for(int j=0;j<6;j++) {
                float mid=0.5*(a+b);
                vec3 x=ro+mid*rd;
                if(x.y>alpineHeightExact(x.xz))a=mid;else b=mid;
            }
            hit.x=mix(0.5*(a+b),hit.x,smoothstep(24.0,30.0,hit.x));
        }
    }
#endif
    vec3 p=ro+rd*hit.x;
    float footprint=hit.x*2.0/(iResolution.y*1.8);
    // A sub-texel stencil tracks the linear sampler's individual facets.
    // Span at least two atlas intervals for the shared macro normal.
#if DEBUG_MODE == 2
    vec3 n=calcNormal(p,max(0.002,footprint*0.5));
#else
    float stepSize=max(0.059,footprint*0.7);
    vec2 dx=vec2(stepSize,0.0);
    vec3 n=normalize(vec3(alpineHeight(p.xz-dx)-alpineHeight(p.xz+dx),
                          2.0*stepSize,
                          alpineHeight(p.xz-dx.yx)-alpineHeight(p.xz+dx.yx)));
#endif
    // Folded bedding in world space, with analytic noise gradients projected
    // onto the tangent plane so the cliff faces retain detail at any slope.
    vec3 q=p*vec3(4.0,7.0,4.0);
    float keep=1.0-smoothstep(0.008,0.045,footprint);
    float patchiness=fbm(p.xz*1.9,4);
    vec4 fold=gradientNoiseD(q);
    vec4 chip=gradientNoiseD(3.7*q+fold.x*1.4);
    vec4 grit=gradientNoiseD(12.4*q);
    float bed=dot(p,vec3(-1.7,6.1,1.1))+0.54*patchiness+0.21*fold.x;
    vec3 lamina=gradientNoiseD(vec2(bed,0.65*p.z));
    float grain=chip.x+0.6*grit.x*keep;
    float seam=smoothstep(0.05,0.24,lamina.x+0.19*grain);
    float snow=smoothstep(-0.09,0.095,min(p.y-SNOW_ALTITUDE+0.85*patchiness,
                 n.y-0.55+0.085*(p.y-2.0))+0.21*fold.x+0.21*grain);
    float grass=smoothstep(0.59,0.82,n.y+0.22*grain+0.18*fold.x)*
                (1.0-smoothstep(1.25,2.0,p.y+patchiness*0.42));
    vec3 bump=fold.yzw*0.16+chip.yzw*0.17+keep*grit.yzw*0.17+lamina.y*vec3(-0.05,0.24,0.05);
    vec3 m=normalize(n-(bump-n*dot(n,bump))*mix(1.0,0.13,snow));
    vec3 rock=mix(vec3(0.055,0.052,0.051),vec3(0.24,0.216,0.182),seam);
    vec3 turf=mix(vec3(0.021,0.035,0.015),vec3(0.2,0.157,0.048),
                  smoothstep(-0.28,0.4,patchiness+0.36*grain));
    // Dark conifer cover broken by sunlit clearings below the tree line.
    float grove=1.0-smoothstep(0.79,1.66,p.y+patchiness*0.85+0.22*grain);
    float crown=ridgedFbm(p.xz*10.0,3);
    turf=mix(turf,vec3(0.013,0.052,0.029)*(0.37+1.45*crown*crown),grove);
    vec3 albedo=mix(rock,turf,grass)*exp2(1.35*grain+0.65*fold.x);
    albedo=mix(albedo,vec3(0.81,0.89,0.99),snow);
#ifdef ALPINE_CACHE
    float weight;
    float openSky=alpineAtlas(p.xz,weight).y;
    if(weight<1.0) openSky=mix(alpineOpen(p),openSky,weight);
#else
    float openSky=alpineOpen(p);
#endif
    float shadow=alpineSunlight(p,n);
    vec3 col=shadePBR(m,-rd,ALPINE_SUN,albedo,0.78,0.0)*vec3(5.7,2.6,1.09)*shadow;
    col+=albedo*openSky*hemisphereLight(m,vec3(0.29,0.46,0.74),vec3(0.082,0.071,0.065));
#if DEBUG_MODE == 1
    return vec3(p.y/6.0);
#elif DEBUG_MODE == 2
    return n*0.5+0.5;
#elif DEBUG_MODE == 3
    return vec3(grass,1.0-grass,snow);
#endif
    // Clip the water plane to the first solid hit. Diagnostics retain the bare DEM.
    if(rd.y < -0.0001) {
        float t=(0.208-ro.y)/rd.y;
        if(t>0.0 && t<hit.x) {
            p=ro+t*rd;
            hit.x=t;
            col=alpineLake(p,rd,t*2.0/(iResolution.y*1.8));
        }
    }
    float d=length(rd-ALPINE_SUN);
    vec3 haze=vec3(0.39,0.54,0.76)+vec3(1.0,0.53,0.21)*0.076/(0.024+d*d);
    float fog=heightFog(ro,rd,hit.x,0.024,0.37);
    return mix(col,haze,fog)+vec3(1.0,0.4,0.13)*0.32*exp(-d*9.0);
}

void mainImage(out vec4 fragColor,in vec2 fragCoord) {
#if DEBUG_MODE != 0
    vec3 col=alpineRender(fragCoord);
#else
    vec3 col=vec3(0);
    for(int i=0;i<4;i++) {
        vec2 offset=vec2(i%2,i/2)-0.5;
        col+=0.25*tonemapAgXPunchy(alpineRender(fragCoord+mat2(0.5,0.25,-0.25,0.5)*offset)*1.1);
    }
    col=linearToSrgb(col)+ditherTPDF(fragCoord,iFrame);
#endif
    fragColor=vec4(col,1.0);
}
