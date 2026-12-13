// Cumulus at golden hour. Trace a finite slab with footprint-filtered density,
// a short march toward the sun and Beer-Powder lighting above layered ridges.
// @render time=4.0
// @variant QUALITY=1
// @variant QUALITY=3
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6
#define QUALITY 2      // 1 interactive | 2 balanced | 3 still
#define DEBUG_MODE 0   // 0 final | 4 march cost | 5 opacity / density | 6 direct / ambient

// ---- art controls ----
const vec3  SUN_DIR = normalize(vec3(0.305, 0.102, -1.0));
const vec3  SUN_COLOR = vec3(1.7, 0.49, 0.11);
const float CLOUD_BOTTOM = 1.09;
const float CLOUD_TOP = 4.4;
const float COVERAGE = 0.48;       // 0 = clear, 1 = overcast
const float DENSITY = 22.0;
const float WIND = 0.044;
const float EXPOSURE = 1.0;

#if QUALITY == 1
const int STEPS = 72;
const int LIGHT_STEPS = 3;
const int OCTAVES = 4;
#elif QUALITY == 3
const int STEPS = 320;
const int LIGHT_STEPS = 8;
const int OCTAVES = 6;
#else
const int STEPS = 208;
const int LIGHT_STEPS = 5;
const int OCTAVES = 5;
#endif

// A convergence line feeds a deep cell in the west and shallow scud to the east.
float cloudDensity(vec3 p, int octaves, float footprint) {
    float h = (p.y - CLOUD_BOTTOM) / (CLOUD_TOP - CLOUD_BOTTOM);
    if (h <= 0.0 || h >= 1.0) return 0.0;
    float wind = iTime * WIND;
    vec3 q = p + vec3(wind + 0.46*h, -0.32*wind, 0.13*wind);
    float x = q.x + 1.8;
    float tower = exp(-0.34*x*x - 0.32*(p.z+8.0)*(p.z+8.0));
    float cap = 0.19 + 0.61*tower + 0.08*smoothstep(2.6,4.6,q.x);
    float field = min((h-0.052)*2.5, cap-h);
    field -= 0.14*abs(p.z+8.5) + 0.51*exp(-2.9*(q.x-3.06)*(q.x-3.06));
    field += (COVERAGE-0.48)*2.2;
    float n = fbmVolumeLod(q*0.91, octaves, footprint*0.91);
    field += 0.94*n;
    if(field < -0.24) return 0.0;
    // Fold the fine spectrum to leave rounded lobes between turbulent seams.
    vec3 r = q*2.6 + vec3(n, 0.6*n-0.7*wind, -n);
    // Fade unresolved folds toward their mean, including on long light steps.
    float band = footprint*2.6;
    float erosion = mix(abs(gradientNoise(r)),0.19,smoothstep(0.24,0.54,band));
    erosion += 0.51*mix(abs(gradientNoise(2.13*r+4.8)),0.19,smoothstep(0.24,0.54,band*2.13));
    erosion += 0.30*mix(abs(gradientNoise(4.31*r-1.7)),0.19,smoothstep(0.24,0.54,band*4.31));
    erosion += 0.16*mix(abs(gradientNoise(8.76*r+8.9)),0.19,smoothstep(0.24,0.54,band*8.76));
    field += (min(erosion,1.12)-0.41)*0.23;
    return DENSITY*smoothstep(-0.062,0.13,field)*smoothstep(0.0,0.05,h)*(1.0-smoothstep(0.88,1.0,h));
}

// Alpine ridges. The valley opens toward the setting sun.
float mountain(vec2 p) {
    float west = abs(p.x+0.21*p.y);
    return -3.42 - 2.7*smoothstep(-16.0,-8.0,p.y) + 0.052*(-p.y) + 1.25*smoothstep(0.0,8.0,west)
         + 3.4*(ridgedFbm(p*0.15+2.1,7)-0.42) + 3.3*fbmLod(p*0.09,5,0.002);
}

vec3 horizon(vec3 rd, float pixelAngle) {
    float mu = max(dot(rd,SUN_DIR),0.0);
    float y = max(rd.y,0.0);
    vec3 sky = mix(vec3(0.012,0.064,0.157),vec3(1.12,0.29,0.084),exp(-10.0*y));
    sky += SUN_COLOR*(0.12*pow(mu,14.0)+1.8*pow(mu,172.0)+5.0*pow(mu,1700.0));
    // Wind-stretched ice filaments on a distant, optically thin sheet.
    if (y>0.1 && DENSITY>0.0 && COVERAGE>0.0) {
        vec2 ice = rd.xz/y + vec2(iTime*WIND*0.24,0.0);
        ice.y += 0.32*fbmLod(ice*2.1,5,2.1*pixelAngle/y/y);
        ice.y += 0.09*fbmLod(ice*8.0,4,8.0*pixelAngle/y/y);
        float veil = fbmLod(ice*vec2(2.4,8.1),6,8.1*pixelAngle/y/y);
        sky += vec3(0.12,0.069,0.047)*smoothstep(0.1,0.36,y)*smoothstep(0.04,0.45,veil)*COVERAGE;
    }
    sky += SUN_COLOR*55.0*sunDisk(rd,SUN_DIR,0.013,pixelAngle);
    if(rd.y < 0.15) {
        float t = 7.0;
        for(int i=0; i<340; i++) {
            vec3 p = rd*t;
            float gap = p.y-mountain(p.xz);
            if(gap < 0.0) {
                float lo=t-0.16, hi=t;
                for(int k=0;k<6;k++) {
                    float m=0.5*(lo+hi);
                    if(m*rd.y>mountain(rd.xz*m)) lo=m;
                    else hi=m;
                }
                p=rd*hi;
                vec2 e=vec2(pixelAngle*t,0.0);
                vec3 normal=normalize(vec3(mountain(p.xz-e)-mountain(p.xz+e),
                    2.0*e.x,mountain(p.xz-e.yx)-mountain(p.xz+e.yx)));
                float shade=1.0;
                for(int j=1;j<=18;j++) {
                    float d=0.031*float(j*j);
                    vec3 v=p+SUN_DIR*d;
                    shade=min(shade,smoothstep(-0.07,0.09,(v.y-mountain(v.xz)+0.015)/d));
                }
                float snow=smoothstep(-0.3,0.6,p.y+normal.y-0.5);
                vec3 rock = vec3(0.006,0.012,0.025)*(0.65+normal.y)*(1.0+3.0*snow);
                rock += SUN_COLOR*shade*max(dot(normal,SUN_DIR),0.0)*(0.18+0.7*snow);
                float mist = 0.54+0.85*exp(-abs(p.y+1.8));
                float fog=1.0-exp(-0.0011*mist*(t-10.0)*(t-10.0));
                sky = mix(rock,vec3(0.23,0.114,0.105)+SUN_COLOR*pow(mu,23.0)*0.68,fog);
                break;
            }
            t+=0.16;
            if(t>58.0) break;
        }
    }
    return sky;
}

vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(0.0,0.3,0.0);
    mat3 cam = cameraMatrix(ro,ro+vec3(0.0,0.188,-1.0),0.0);
    vec3 rd = cameraRay(cam,uv,3.25);
    float pixelAngle = 2.0/(iResolution.y*3.25);
    vec3 sky = vec3(0.0);
#if DEBUG_MODE == 0
    // Subpixel terrain samples soften narrow skylines without doubling the volume march.
    sky = horizon(rd,pixelAngle);
#if QUALITY > 1
    if(rd.y < 0.14) {
        vec3 delta = (cam[0]*0.38+cam[1]*0.26)*pixelAngle;
        sky = (sky+horizon(normalize(rd+delta),pixelAngle)+horizon(normalize(rd-delta),pixelAngle))/3.0;
    }
#endif
#endif
    if(rd.y<=0.0 || COVERAGE<=0.0 || DENSITY<=0.0) return sky;
    float t0 = max((CLOUD_BOTTOM-ro.y)/rd.y,3.0/-rd.z);
    float t1 = min((CLOUD_TOP-ro.y)/rd.y,14.0/-rd.z);
    if(t1<=t0) return sky;
    float dt = (t1-t0)/float(STEPS);
    // Fixed screen-space jitter avoids temporal crawling in this single pass.
    float t = t0 + dt*(0.23+0.54*hash12(floor(fragCoord)));
    float mu = dot(rd,SUN_DIR);
    float viewWidth = dt*0.25;
    float phase = 4.0*PI*phaseDualHG(mu,0.72,-0.25,0.65);
    vec3 radiance=vec3(0.0), transmittance=vec3(1.0);
    float lightAcc=0.0,ambientAcc=0.0;
    int steps=0;
    for(int i=0;i<STEPS;i++) {
        vec3 p = ro + rd*t;
        float h = (p.y-CLOUD_BOTTOM)/(CLOUD_TOP-CLOUD_BOTTOM);
        float sigma = cloudDensity(p,OCTAVES,max(viewWidth,t*pixelAngle));
        if(sigma>0.001) {
            // Short segments next to the sample resolve the bright cloud rim.
            float depth=0.0, start=0.0;
            for(int j=0;j<LIGHT_STEPS;j++) {
                float u = float(j+1)/float(LIGHT_STEPS);
                float end = 2.7*u*u;
                float ds = end-start;
                depth += cloudDensity(p+SUN_DIR*(start+0.5*ds),4,ds*0.22)*ds;
                start=end;
            }
            float single = mix(exp(-depth),beerPowder(depth),0.32-0.21*mu);
            vec3 sunlight = SUN_COLOR*(0.48*phase*single+0.88*exp(-depth*0.155));
            vec3 ambient = vec3(0.036,0.052,0.105)*((0.42+2.85*h)*(0.65+0.7*exp(-sigma*0.11)));
            float before=transmittance.x;
            volumeStep(radiance,transmittance,vec3(sigma),sigma*(sunlight+ambient),dt);
            lightAcc += luminance(sunlight)*(before-transmittance.x);
            ambientAcc += luminance(ambient)*(before-transmittance.x);
        }
        steps++;
        if(transmittance.x<0.003) break;
        t+=dt;
    }
#if DEBUG_MODE == 4
    return debugHeat(float(steps) / float(STEPS));
#elif DEBUG_MODE == 5
    float middle = cloudDensity(ro + rd * (t0 + 0.5 * (t1 - t0)), OCTAVES, max(viewWidth, 0.5 * (t0 + t1) * pixelAngle));
    return vec3(1.0 - transmittance.x, middle / max(DENSITY, 1e-4), 0.0);
#elif DEBUG_MODE == 6
    return vec3(lightAcc, 4.0 * ambientAcc, 0.0);
#else
    return sky * transmittance + radiance;
#endif
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = render(fragCoord);
#if DEBUG_MODE == 0
    col = linearToSrgb(tonemapAgX(col * EXPOSURE)) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
