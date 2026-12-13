// Eroded mountains at golden hour under a physically based sky.
// Shows: derivative-damped fBm terrain, heightfield marching as a scaled bound, slope/altitude material masks,
// soft terrain shadows, single-scattering atmosphere (Rayleigh/Mie/ozone), aerial perspective, sun disk, AgX.
// Units are kilometers so the atmosphere constants apply directly.
// @render time=0.0

#define DEBUG_MODE 0   // 0 final | 1 height map | 2 normals | 3 material masks | 4 steps | 5 shadow | 6 light terms

// ---- art controls ----
const vec3  SUN_DIR = normalize(vec3(1.0, 0.135, -0.46));
const float SUN_INTENSITY = 20.0;
const float TERRAIN_SCALE = 0.32;    // horizontal frequency: smaller = broader mountains
const float TERRAIN_HEIGHT = 2.0;    // vertical scale in km
const float SNOW_LINE = 1.05;        // km
const float EXPOSURE = 1.4;
const float FOCAL = 2.37;

// Three intersecting planes form an arete with a long descending buttress.
// The ridge breaks into subsidiary peaks before adding the erosion signal.
float horn(vec2 q, float summit) {
    return summit - max(max(0.96*q.x + 0.46*q.y, -0.68*q.x + 0.47*q.y),
                        -1.05*q.y + 0.15*q.x);
}

// Folded ridges taper into finer spurs. Warp the fold axis at each scale.
float folds(vec2 q) {
    float sum = 0.0, strength = 0.21;
    for (int i=0;i<6;i++) {
        float f = gradientNoise(q);
        float rib = 0.23 - abs(f);
        sum += strength*rib;
        q = mat2(1.72,1.14,-1.14,1.72)*q + 4.1;
        strength *= 0.47;
    }
    return sum;
}

float terrainHeight(vec2 xz) {
    vec2 q = xz * (TERRAIN_SCALE / 0.32);
    float erosion = erodedFbm(q * 0.43 + 3.7, 9);
    vec2 w = q + 0.25 * vec2(gradientNoise(q*1.3), gradientNoise(q*1.45+8.0));
    float flute = folds(vec2(q.x+0.09*q.y,q.y*0.78)*2.3);
    float mass = horn(w + vec2(1.13,0.0), 2.82);
    mass = max(mass, horn(w + vec2(2.85,0.55), 2.35));
    mass = max(mass, horn(w + vec2(0.32,1.1), 1.97));
    mass = max(mass, horn(w - vec2(4.7,0.55), 2.13));
    mass = max(mass, horn(w - vec2(2.56,4.20), 1.79));
    mass = max(mass, horn(w - vec2(-1.68,4.6), 1.35));
    float farRange = smoothstep(5.0,14.0,length(q));
    float base = 0.34 + 0.85*farRange;
    return TERRAIN_HEIGHT * max(0.02, max(base, mass)*0.5 + (0.35+0.61*farRange)*erosion + flute*0.72);
}

vec2 map(vec3 p) {
    // A conservative scale for the main faces. Fine erosion can exceed this slope.
    return vec2(0.26 * (p.y - terrainHeight(p.xz)), 1.0);
}

// Transmittance from a point at heightKm toward dir, through the atmosphere (colors the sunlight).
vec3 sunTransmittance(float heightKm, vec3 dir) {
    vec3 ro = vec3(0.0, ATMOSPHERE_GROUND_KM + heightKm, 0.0);
    if (iSphere(ro, dir, vec3(0.0), ATMOSPHERE_GROUND_KM).x > 0.0) return vec3(0.0);
    float tl = iSphere(ro, dir, vec3(0.0), ATMOSPHERE_TOP_KM).y;
    vec3 depth = vec3(0.0);
    for (int i = 0; i < 12; i++) {
        vec3 q = ro + dir * ((float(i) + 0.5) * tl / 12.0);
        depth += atmosphereExtinction(atmosphereDensity(length(q) - ATMOSPHERE_GROUND_KM)) * tl / 12.0;
    }
    return exp(-depth);
}

// Wind shears two scales of ice cloud across the upper sky.
vec3 skyLight(vec3 rd, float altitude, vec3 sunColor) {
    vec3 dir = normalize(vec3(rd.x,max(rd.y,0.015),rd.z));
    vec3 sky = atmosphereSky(dir,SUN_DIR,altitude,SUN_INTENSITY);
    float angle = length(rd-SUN_DIR);
    vec2 q = rd.xy / max(0.08,-rd.z) * vec2(5.5,21.0);
    q.x -= 0.025*iTime;
    q.y += 0.48*gradientNoise(q*0.65);
    q.y += 0.29*fbmLod(q*1.9,4,27.0/iResolution.y);
    float ice = fbmLod(q+11.0,6,12.0/iResolution.y);
    ice += 0.32*fbmLod(q*vec2(2.6,5.2),4,57.0/iResolution.y);
    float veil = smoothstep(0.035,0.48,ice)*smoothstep(0.01,0.18,rd.y);
    sky *= vec3(0.32,0.43,0.56);
    sky += sunColor*vec3(0.26,0.13,0.08)*exp(-9.0*dir.y)*(0.7+0.5*dir.x);
    sky = mix(sky,sunColor*vec3(1.1,0.66,0.55)*(0.45+ice),0.44*veil);
    sky += sunColor*(40.0*sunDisk(rd,SUN_DIR,0.012,2.0/(iResolution.y*FOCAL))
                     + 1.7*exp(-angle*18.0))*(1.0-0.83*veil);
    return sky;
}

vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;

#if DEBUG_MODE == 1
    return vec3(terrainHeight(uv * 8.0) / TERRAIN_HEIGHT * 0.5 + 0.3);
#endif

    // Long, gently climbing aerial pass along the saddle. Keep the flight inside the valley.
    vec3 ro = vec3(0.62*sin(0.19*iTime),1.65+0.085*sin(0.21*iTime),5.6-0.42*sin(0.16*iTime));
    vec3 ta = vec3(0.0,1.09,0.0);
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec3 rd = cameraRay(cam, uv, FOCAL);

    vec3 sunColor = SUN_INTENSITY * 0.17 * sunTransmittance(ro.y, SUN_DIR);
    vec3 hit = raymarch(ro, rd, 0.01, 40.0, 1.0);
#if DEBUG_MODE == 4
    return debugHeat(hit.z / float(RAYMARCH_MAX_STEPS));
#endif
    if (hit.x < 0.0) {
        return skyLight(rd,ro.y,sunColor);
    }

    float t = hit.x;
    vec3 p = ro + rd * t;
    float pixel = 2.0*t/(iResolution.y*FOCAL);
    vec3 n = calcNormal(p, max(0.001,0.8*pixel));
    float footprint = pixel / max(abs(dot(n,rd)),0.22);

    // Tilted beds carry through vertical faces. Wind scours the convex ribs.
    vec2 bed = vec2(p.x-0.44*p.z,p.y+0.44*p.x+0.19*p.z);
    float crack = fbmLod(bed*vec2(14.0,6.0),5,footprint*12.0);
    vec3 strata = vec3(p.x,bed.y,p.z)*vec3(15.0,41.0,17.0);
    float grain = gradientNoise(strata+crack*0.7)*(1.0-smoothstep(0.26,0.8,footprint*32.0));
    grain += 0.45*gradientNoise(strata*2.3)*(1.0-smoothstep(0.12,0.37,footprint*32.0));
    float drift = fbmLod(p.xz*5.0,5,footprint*5.0);
    float flatness = smoothstep(0.72,0.88,n.y);
    vec3 slope = calcNormal(p,0.035+pixel);
    float snow = smoothstep(SNOW_LINE-0.16,SNOW_LINE+0.24,p.y+0.45*drift)
               * smoothstep(0.54,0.73,mix(n.y,slope.y,0.68)+0.23*crack+0.16*grain+0.29*(p.y-1.65));
    vec3 rock = mix(vec3(0.034,0.029,0.036),vec3(0.24,0.17,0.12),
                    clamp(0.31+grain+0.63*crack,0.0,1.0));
    vec3 grass = mix(vec3(0.032,0.048,0.015),vec3(0.21,0.14,0.038),0.5+drift);
    vec3 albedo = mix(rock,grass,flatness*(1.0-smoothstep(0.6,1.0,p.y)));
    albedo = mix(albedo,vec3(0.84,0.91,0.99),snow);

    n = normalize(mix(n,slope,0.45*snow));
    float sha = softShadow(p + n * 0.009, SUN_DIR, 0.012, 12.0, 32.0);
    float NoL = clamp(dot(n, SUN_DIR), 0.0, 1.0);
    vec3 skyAmbient = atmosphereSky(vec3(0.0, 1.0, 0.0), SUN_DIR, p.y, SUN_INTENSITY);
    // Convex spurs receive more light from the sky than recessed gullies.
    vec2 dx = vec2(0.095,0.0);
    float rim = p.y - 0.25*(terrainHeight(p.xz+dx)+terrainHeight(p.xz-dx)
                            + terrainHeight(p.xz+dx.yx)+terrainHeight(p.xz-dx.yx));
    float skyAccess = smoothstep(-0.105,0.08,rim);
    float powder = snow*pow(max(0.0,1.0-abs(dot(rd,n))),4.0)*smoothstep(0.0,0.18,NoL);
    vec3 key = albedo * sunColor * (NoL+0.12*powder) * sha;
    vec3 fill = albedo * skyAmbient * (0.21 + 0.79 * n.y) * vec3(0.52,0.7,1.05);
    fill *= 0.35+1.42*skyAccess;
    vec3 bounce = albedo * sunColor * 0.022 * skyAccess * clamp(dot(n, normalize(vec3(-SUN_DIR.x, 0.0, -SUN_DIR.z))), 0.0, 1.0);

#if DEBUG_MODE == 2
    return debugNormal(n);
#elif DEBUG_MODE == 3
    return vec3(1.0 - flatness, flatness, snow);
#elif DEBUG_MODE == 5
    return vec3(sha);
#elif DEBUG_MODE == 6
    return vec3(luminance(key), luminance(fill), luminance(bounce)) * 2.0;
#endif

    vec3 col = key + fill + bounce;
    // aerial perspective: attenuate by the air between camera and hit and fill with sky color. Use the sky at the
    // horizon-clamped direction: below the planet's horizon the sky integral jumps, which would print a seam.
    vec3 fogColor = atmosphereSky(normalize(vec3(rd.x, max(rd.y, 0.02), rd.z)), SUN_DIR, ro.y, SUN_INTENSITY);
    vec3 airT = exp(-t * atmosphereExtinction(atmosphereDensity(0.5 * (ro.y + p.y))) * (0.93+1.4*smoothstep(6.0,18.0,t)));
    // Integrate the inversion in world space, including the air in front of ridges.
    float trans = 1.0;
    vec3 inscatter = vec3(0.0);
    vec3 haze = fogColor * vec3(0.33,0.37,0.47);
    // Restrict the integration to the layer. Sample the wind field again
    // towards the sun so that the raised tufts shadow lower ones.
    float fall = max(-rd.y,0.001);
    float endT = min(t,13.0);
    float start = min(endT,max(0.0,(ro.y-1.34)/fall));
    float span = min(endT,(ro.y-0.12)/fall)-start;
    if(span>0.0) {
        for(int i=0;i<48;i++) {
            vec3 v = ro+rd*(start+(float(i)+0.5)*span/48.0);
            vec2 wind = v.xz - vec2(0.024*iTime,0.0);
            float distanceKm = length(v-ro);
            float base = 0.54 + 0.23*smoothstep(1.4,4.6,length(v.xz-vec2(0.0,5.6)));
            float detail = 1.0-smoothstep(6.0,12.0,distanceKm);
            float cloud = fbmLod(wind*1.6,6,0.012+0.09*(1.0-detail));
            float cap = base+0.58*cloud+detail*0.12*gradientNoise(v*8.0-vec3(0.16*iTime,0.0,0.0));
            float density = smoothstep(-0.08,0.16,cap-v.y);
            float cover = base+0.58*fbmLod((wind+SUN_DIR.xz*0.22)*1.6,4,0.02);
            float light = smoothstep(-0.24,0.14,v.y+SUN_DIR.y*0.22-cover);
            float alpha = 1.0-exp(-density*span*1.7/48.0);
            inscatter += trans*alpha*(haze*0.73+sunColor*vec3(0.23,0.19,0.16)*light);
            trans *= 1.0-alpha;
        }
    }
    return inscatter+mix(haze,col,airT)*trans;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
#if DEBUG_MODE == 0
    // Rotated grid for the skyline and thin sunlit snow ridges.
    vec3 col = vec3(0.0);
    vec2 offset = vec2(0.375,0.125);
    for(int i=0;i<4;i++) {
        col += 0.25*tonemapAgX(render(fragCoord+offset)*EXPOSURE);
        offset = vec2(-offset.y,offset.x);
    }
    col = linearToSrgb(col) + ditherTPDF(fragCoord, iFrame);
#else
    vec3 col = render(fragCoord);
#endif
    fragColor = vec4(col, 1.0);
}
