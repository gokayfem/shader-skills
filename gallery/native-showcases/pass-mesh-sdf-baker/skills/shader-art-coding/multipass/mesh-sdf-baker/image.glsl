// Image pass: Raymarches the baked 128 x 64 x 64 3D SDF slice atlas stored in iChannel0 using sampleSdfAtlas() and
// conservative stepping with zero-crossing bisection refinement (raymarchRefined vs naive raymarch).
// Bind Buffer A to iChannel0 with linear filtering, clamp wrapping, floating-point storage, no mipmaps.

#define DEBUG_MODE 0   // 0 final | 1 atlas slice contours | 2 normals | 3 sign disagreement | 4 steps | 5 world error & missed wall | 6 lighting terms
#define AA 2

const float STEP_MODE = 1.0;         // 1 conservative + bisection refinement | 0 naive sphere trace
const float CAMERA_AZIMUTH = 0.46;   // camera orbit angle (radians)
const float CAMERA_ELEV = 0.38;      // camera elevation angle (radians)
const float LIGHT_ANGLE = 0.78;      // key sun azimuth (radians)
const float EXPOSURE = 1.05;
const float FOCAL = 4.38;

vec2 mapStage(vec3 p) {
    vec2 res = vec2(p.y + 0.24, MAT_FLOOR);
    float plinth = sdRoundBox(p - vec3(0.0, -0.10, 0.0), vec3(1.42, 0.14, 0.96), 0.025);
    if (plinth < res.x) res = vec2(plinth, MAT_PLINTH);
    return res;
}

vec2 map(vec3 p) {
    vec2 res = mapStage(p);
    float dVol = sampleSdfAtlas(iChannel0, p, VOL_MIN, VOL_MAX, VOL_DIMS, VOL_TILES_PER_ROW);
    if (dVol < res.x) {
        float id = (p.x < 0.0) ? MAT_TORUS : MAT_CAPSULE;
        res = vec2(dVol, id);
    }
    return res;
}

vec2 mapAnalytic(vec3 p) {
    vec2 res = mapStage(p);
    vec2 subj = analyticSubjects(p);
    if (subj.x < res.x) res = subj;
    return res;
}

vec3 traceAnalytic(vec3 ro, vec3 rd, float tmin, float tmax) {
    float t = tmin;
    for (int i = ZERO; i < 160; i++) {
        vec2 h = mapAnalytic(ro + rd * t);
        if (abs(h.x) < max(0.0002 * t, 1e-5)) return vec3(t, h.y, float(i));
        t += h.x;
        if (t > tmax) break;
    }
    return vec3(-1.0, -1.0, 160.0);
}

// Naive forward unrefined sampled-SDF stepper: no narrow-band sub-voxel cap and no zero-crossing bisection.
vec3 raymarchNaiveSampled(vec3 ro, vec3 rd, float tmin, float tmax, float voxelSize) {
    float t = tmin;
    for (int i = ZERO; i < RAYMARCH_MAX_STEPS; i++) {
        vec2 h = map(ro + rd * t);
        float hitEps = max(0.0002 * t, 1e-5);
        if (h.x <= hitEps) return vec3(t, h.y, float(i));
        bool inVol = (h.y == MAT_TORUS || h.y == MAT_CAPSULE);
        float minStep = inVol ? max(0.60 * voxelSize, hitEps) : hitEps;
        t += max(h.x, minStep);
        if (t > tmax) break;
    }
    return vec3(-1.0, -1.0, float(RAYMARCH_MAX_STEPS));
}

// Clearance-to-travel soft shadow immune to slight Lipschitz > 1 gradients in trilinearly sampled 3D SDFs.
float sampledSoftShadow(vec3 ro, vec3 rd, float tmin, float tmax, float k) {
    float res = 1.0;
    float t = tmin;
    for (int i = ZERO; i < 64; i++) {
        float d = map(ro + rd * t).x;
        if (d < 0.0002) return 0.0;
        res = min(res, k * d / t);
        t += clamp(d * 0.8, 0.008, 0.4);
        if (res < 0.005 || t > tmax) break;
    }
    res = clamp(res, 0.0, 1.0);
    return res * res * (3.0 - 2.0 * res);
}

// Symmetric differences across approximately one voxel suppress the stair
// pattern of sub-cell gradients. Contract the stencil for thin walls.
vec3 fieldNormal(vec3 p, float id, float h, vec3 fallback) {
    float r = id == MAT_TORUS ? h : min(0.91*h,0.30*WALL_THICKNESS);
    vec2 e = vec2(r,0);
    vec3 g = vec3(map(p+e.xyy).x-map(p-e.xyy).x,
                  map(p+e.yxy).x-map(p-e.yxy).x,
                  map(p+e.yyx).x-map(p-e.yyx).x);
    return dot(g,g)>1e-10 ? normalize(g) : fallback;
}

float stripe(float d, float width, float px) {
    return 1.0-smoothstep(width-px,width+px,abs(d));
}

void material(float id, vec3 p, float px, out vec3 albedo, out float rough, out float metal, inout vec3 n) {
    float clouds = fbm(p*8.0,5,2.02,0.51);
    float pore = gradientNoise(p*245.0);
    float pits = smoothstep(0.32,0.63,pore+clouds*0.18);
    rough = 0.53;
    metal = 0.0;
    albedo = vec3(0.012,0.021,0.033)*(1.0+0.52*clouds+0.29*pore);
    if (id == MAT_PLINTH) {
        float grid = filteredGrid(p.xz/(5.0*sdfVoxelSpacing()),vec2(px*17.0),55.0);
        albedo = vec3(0.022,0.038,0.05)*(1.0+0.48*clouds+0.27*pore+0.21*grid);
        float scratch = gradientNoise(rot2(0.42)*p.xz*vec2(5,265));
        albedo *= 1.0+0.24*scratch;
    }
    if (id == MAT_TORUS) {
        vec3 q = p-TORUS_POS;
        q.xz = rot2(-0.28)*q.xz;
        q.yz = rot2(1.18)*q.yz;
        float v = atan(q.y,length(q.xz)-TORUS_RAD.x);
        vec2 radial = vec2(cos(v),sin(v))*TORUS_RAD.y;
        vec3 tangent = vec3(normalize(q.xz)*(-sin(v)),cos(v)).xzy;
        tangent.yz = rot2(-1.18)*tangent.yz;
        tangent.xz = rot2(0.28)*tangent.xz;
        float machining = gradientNoise(radial*245.0 + q.xz*3.0);
        float scuff = gradientNoise(radial*86.0 + q.xz*6.0);
        float grooves = stripe(abs(v-1.32)*0.145-0.024,0.002,px);
        float oxide = smoothstep(0.22,0.64,clouds+0.27*pore);
        albedo = mix(vec3(0.94,0.345,0.118),vec3(0.41,0.093,0.025),oxide);
        albedo *= 1.0+0.26*machining+0.12*scuff-0.48*grooves-0.35*pits;
        rough = clamp(0.285+0.14*machining+0.11*oxide+0.06*pore,0.18,0.52);
        metal = 0.98-0.29*oxide;
        n = normalize(n+tangent*(0.045*machining+0.025*scuff)+0.011*vec3(pore,clouds,scuff));
    }
    if (id == MAT_CAPSULE) {
        vec3 q = p-CAPSULE_POS;
        q.xz = rot2(-0.38)*q.xz;
        float r = length(vec3(q.x,min(q.y+CAPSULE_HALF_H,0.0),q.z));
        float inner = 1.0-smoothstep(-0.008,0.008,r-CAPSULE_MID_R);
        float lip = q.y-CAPSULE_CUT_Y;
        float gold = max(stripe(lip+0.042,0.004,px),stripe(lip+0.057,0.0015,px));
        float angle = mix(0.02,1.12,clamp(CUTAWAY,0.0,1.0));
        float wedge = abs(q.x)*cos(angle)-q.z*sin(angle);
        float cut = CUTAWAY>0.01 ? 1.0-smoothstep(0.003,0.011,abs(smaxCut(wedge,-0.34-q.y,0.028))) : 0.0;
        gold = max(gold,max(cut,smoothstep(-0.006,0.0,lip)));
        // Cobalt slip pooled under a translucent ivory glaze.
        float wash = fbm(q*vec3(5,28,5)+clouds*0.92,5,2.07,0.55);
        float level = q.y+0.18+0.089*wash+0.063*clouds;
        float ink = (1.0-smoothstep(-0.085,0.028,level))*(1.0-inner);
        vec3 ivory = vec3(0.89,0.775,0.57)*(1.0+0.15*clouds+0.09*pore);
        vec3 cobalt = mix(vec3(0.007,0.022,0.088),vec3(0.022,0.21,0.30),saturate(0.44+wash+0.32*clouds));
        albedo = mix(ivory,cobalt,ink);
        albedo *= 1.0-0.53*pits-0.22*inner;
        albedo = mix(albedo,vec3(0.98,0.55,0.145)*(1.0+0.27*pore),gold);
        rough = 0.245+0.06*pore+0.14*inner;
        metal = gold;
        n = normalize(n+0.012*vec3(wash,pore,clouds));
    }
}

// Studio cards with angular penumbra driven by microsurface roughness.
vec3 studio(vec3 r,float rough) {
    float w = rough*rough*1.6;
    float high = smoothstep(-0.4,0.06,r.y);
    float left = stripe(r.x+0.64,0.155,w)*high;
    float top = smoothstep(0.68-w,0.68+w,r.y)*smoothstep(-0.4,0.4,-r.z);
    float right = smoothstep(0.83-w,0.83+w,r.x)*high;
    float rim = stripe(r.y-0.22,0.083,w)*smoothstep(0.31,0.78,-r.z);
    return vec3(0.032,0.043,0.056)+vec3(0.24,0.30,0.42)*high
         + vec3(4.2,5.2,6.4)*left+vec3(6.2,5.4,4.5)*top
         + vec3(3.6,2.7,1.9)*right+vec3(9.1,7.6,6.3)*rim;
}

// Cone clearance gives soft boundaries to reflected silhouettes.
vec3 reflectedLight(vec3 p,vec3 r,float rough,vec3 env) {
    float t = 0.016;
    float best = 1.0;
    vec3 radiance = env;
    vec3 nearest = p;
    float id = 0.0;
    for (int i=ZERO; i<34; ++i) {
        vec3 q = p+r*t;
        vec2 hit = map(q);
        float cone = max(0.002,t*rough*rough*0.83);
        float gap = hit.x/cone;
        if (gap<best) {
            best = gap;
            nearest = q;
            id = hit.y;
            radiance = hit.y==MAT_TORUS ? vec3(0.49,0.144,0.046) :
                       hit.y==MAT_CAPSULE ? mix(vec3(0.018,0.05,0.11),vec3(0.66,0.52,0.36),smoothstep(0.36,0.59,q.y)) :
                       vec3(0.045,0.071,0.085);
        }
        if (hit.x<0.001 || t>2.8) break;
        t += max(0.004,hit.x*0.84);
    }
    if (id >= MAT_TORUS) {
        vec3 m = calcNormal(nearest,0.023);
        vec3 rr = reflect(r,m);
        float facing = saturate(dot(m,normalize(vec3(-0.6,0.8,0.5))));
        vec3 card = studio(rr,rough+0.27);
        float openness = smoothstep(-0.32,0.57,rr.y);
        radiance *= 0.12 + 0.66*facing;
        radiance += card*mix(0.07,0.65,openness)*(id==MAT_TORUS ? vec3(0.65,0.22,0.075) : vec3(0.064));
    }
    return mix(radiance,env,smoothstep(0.0,1.0,best));
}

vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float az = CAMERA_AZIMUTH - 0.58 + 0.26 * sin(TAU * iTime / 3.0);
    float el = clamp(CAMERA_ELEV + 0.065 * cos(TAU * iTime / 3.0), 0.10, 1.35);
    float dist = 3.42;
    vec3 ta = vec3(-0.09, 0.52, 0.02);
    vec3 ro = ta + dist * vec3(cos(el) * sin(az), sin(el), cos(el) * cos(az));
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec3 rd = cameraRay(cam, uv, FOCAL);

    float keyAngle = LIGHT_ANGLE + 1.61 + 0.19*cos(TAU*iTime/3.0);
    vec3 sunDir = normalize(vec3(cos(keyAngle) * 0.82, 0.76, sin(keyAngle) * 0.82));
    vec3 sunCol = vec3(4.4, 3.85, 3.1);
    vec3 skyFill = vec3(0.29, 0.38, 0.54);
    vec3 groundFill = vec3(0.055, 0.047, 0.034);
    float h = sdfVoxelSpacing();

#if DEBUG_MODE == 1
    vec3 sp = vec3(uv.x * 1.45, uv.y * 0.95 + 0.58, 0.0);
    float dS = sampleSdfAtlas(iChannel0, sp, VOL_MIN, VOL_MAX, VOL_DIMS, VOL_TILES_PER_ROW);
    float dA = analyticSubjects(sp).x;
    vec3 c = debugDistance(dS);
    float analyticContour = 1.0 - smoothstep(0.0, 0.008, abs(dA));
    return mix(c, vec3(0.05, 0.95, 0.55), 0.75 * analyticContour);
#endif

    vec3 sky = vec3(0.004,0.007,0.012);
    vec3 hit = (STEP_MODE >= 0.5)
        ? raymarchRefined(ro, rd, 0.05, 18.0, 0.75, h, 8)
        : raymarchNaiveSampled(ro, rd, 0.05, 18.0, h);

#if DEBUG_MODE == 4
    return debugHeat(hit.z / float(RAYMARCH_MAX_STEPS));
#endif

#if DEBUG_MODE == 3 || DEBUG_MODE == 5
    vec3 hitA = traceAnalytic(ro, rd, 0.05, 18.0);
#endif

#if DEBUG_MODE == 3
    float stripY = 0.22 * iResolution.y;
    if (fragCoord.y < stripY) {
        vec2 suv = vec2((fragCoord.x / iResolution.x - 0.5) * 2.5, (fragCoord.y / stripY) * 1.15 + 0.04);
        vec3 sp3 = vec3(suv.x, suv.y, 0.0);
        float dS3 = sampleSdfAtlas(iChannel0, sp3, VOL_MIN, VOL_MAX, VOL_DIMS, VOL_TILES_PER_ROW);
        float dA3 = analyticSubjects(sp3).x;
        bool signBad = (dS3 < 0.0) != (dA3 < 0.0);
        vec3 base = (dA3 < 0.0) ? vec3(0.18, 0.45, 0.70) : vec3(0.10, 0.14, 0.17);
        if (signBad) base = vec3(1.0, 0.12, 0.42);
        base = mix(base, vec3(1.0), 1.0 - smoothstep(0.0, 0.008, abs(dA3)));
        float div = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - stripY));
        return mix(base, vec3(0.95), div);
    }
    vec3 col3 = vec3(0.08, 0.10, 0.13);
    if (hitA.x > 0.0 && (hitA.y == MAT_TORUS || hitA.y == MAT_CAPSULE) && (hit.x < 0.0 || abs(hit.x - hitA.x) > 1.8 * h)) {
        col3 = vec3(1.0, 0.12, 0.44);
    } else if (hit.x > 0.0) {
        vec3 p3 = ro + rd * hit.x;
        float eps3 = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * hit.x, 0.48 * h) : max(0.0005 * hit.x, 1e-4);
        vec3 n3 = calcNormal(p3, eps3);
        float lit3 = 0.35 + 0.65 * max(dot(n3, sunDir), 0.0);
        if (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) {
            float dErr3 = mapAnalytic(p3).x;
            float signFlip = (abs(dErr3) > 0.35 * h) ? 1.0 : 0.0;
            vec3 errTint = (dErr3 >= 0.0)
                ? mix(vec3(0.16, 0.72, 0.66), vec3(1.0, 0.66, 0.14), saturate(dErr3 / max(0.6 * h, 1e-4)))
                : mix(vec3(0.16, 0.72, 0.66), vec3(0.24, 0.48, 1.0), saturate(-dErr3 / max(0.6 * h, 1e-4)));
            col3 = mix(errTint * lit3, vec3(1.0, 0.14, 0.42), 0.7 * signFlip);
        } else {
            vec3 neutral = (hit.y == MAT_PLINTH) ? vec3(0.26, 0.28, 0.31) : vec3(0.13, 0.15, 0.18);
            col3 = neutral * lit3;
        }
    }
    float divTop = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - stripY));
    return mix(col3, vec3(0.95), divTop);
#endif

#if DEBUG_MODE == 5
    bool missedWall = (hitA.x > 0.0 && (hitA.y == MAT_TORUS || hitA.y == MAT_CAPSULE))
                   && (hit.x < 0.0 || abs(hit.x - hitA.x) > 1.8 * h);
    if (missedWall) return vec3(0.06, 0.96, 0.26);
    if (hit.x < 0.0) return vec3(0.08, 0.10, 0.14);
    vec3 p5 = ro + rd * hit.x;
    float eps5 = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * hit.x, 0.48 * h) : max(0.0005 * hit.x, 1e-4);
    vec3 n5 = calcNormal(p5, eps5);
    float lit5 = 0.30 + 0.70 * max(dot(n5, sunDir), 0.0);
    if (hit.y != MAT_TORUS && hit.y != MAT_CAPSULE) {
        vec3 stageCol = (hit.y == MAT_PLINTH) ? vec3(0.22, 0.24, 0.27) : vec3(0.12, 0.14, 0.17);
        return stageCol * lit5;
    }
    float worldErr = abs(mapAnalytic(p5).x);
    // Fixed world-space error scale (0.015 units) matching templates/mesh-sdf-baker.glsl.
    float errNorm = saturate(worldErr / 0.015);
    float thinWarn = (hit.y == MAT_CAPSULE) ? (1.0 - smoothstep(0.6, 1.5, WALL_THICKNESS / h)) : 0.0;
    vec3 base5 = vec3(0.16, 0.18, 0.22) * lit5;
    return clamp(base5 + vec3(0.85 * errNorm, 0.12 * errNorm, 0.78 * thinWarn), 0.0, 1.0);
#endif

    if (hit.x < 0.0) return sky;

    float t = hit.x;
    vec3 p = ro + rd * t;
    float normEps = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * t, 0.48 * h) : max(0.0005 * t, 1e-4);
    vec3 n = calcNormal(p, normEps);
    vec3 v = -rd;

    vec3 albedo;
    float rough, metal;
    if (hit.y >= MAT_TORUS) n = fieldNormal(p, hit.y, h, n);
    vec3 surfaceNormal = n;
    material(hit.y, p, t * 2.0 / (iResolution.y * FOCAL), albedo, rough, metal, n);

#if DEBUG_MODE == 2
    return debugNormal(surfaceNormal);
#endif

    bool stage = hit.y<=MAT_PLINTH;
    float sha = sampledSoftShadow(p+n*0.004,sunDir,0.01,3.0,3.8);
    float ao = calcAO(p,n,0.23)*calcAO(p,n,0.52);
    vec3 refl = reflect(rd,n);
    vec3 f0 = mix(vec3(0.04),albedo,metal);
    vec3 key = shadePBR(n,v,sunDir,albedo,rough,metal)*sunCol*sha;
    vec3 fill = albedo*(1.0-metal)*hemisphereLight(n,skyFill,groundFill)*ao;
    vec3 env = stage ? vec3(0.018,0.029,0.041) : studio(refl,rough);
    if (hit.y!=MAT_FLOOR) env = reflectedLight(p+0.005*n,refl,rough,env);
    if (hit.y==MAT_PLINTH) env = mix(vec3(0.027,0.043,0.058),env,0.57);
    vec3 spec = envBRDFApprox(f0,max(dot(n,v),0.0),rough)*env*mix(0.25,1.0,ao);
    vec3 bounce = albedo*(1.0-metal)*vec3(0.52,0.63,0.83)*saturate(dot(n,normalize(vec3(-1,0.6,-0.74))))*ao;
    if (hit.y==MAT_CAPSULE) {
        bounce += albedo*vec3(0.48,0.28,0.125)*(1.0-ao)*saturate(p.y*2.0);
    }
    if (hit.y==MAT_FLOOR) {
        float spill = exp(-0.085*dot(p.xz,p.xz));
        key = spec = bounce = vec3(0.0);
        fill = vec3(0.004,0.007,0.012)+vec3(0.029,0.055,0.086)*spill+albedo*spill*ao;
    }
    else if (stage) {
        float falloff = exp(-0.51*dot(p.xz,p.xz));
        key *= falloff;
        fill *= 0.18+0.82*falloff;
        spec *= falloff;
        bounce *= falloff;
    }
#if DEBUG_MODE == 6
    return vec3(luminance(key), luminance(fill + bounce), luminance(spec));
#endif

    if (hit.y==MAT_FLOOR) return fill;
    vec3 col = key + fill + spec + bounce;
    return mix(col, sky, distanceFog(t, 0.003));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 acc = vec3(0.0);
    for (int i = 0; i < AA; i++) {
        vec3 c = render(fragCoord + (AA > 1 ? aaOffset(i) : vec2(0.0)));
#if DEBUG_MODE == 0
        c = tonemapAgX(c * EXPOSURE);
#endif
        acc += c;
    }
    vec3 col = acc / float(AA);
#if DEBUG_MODE == 0
    col = linearToSrgb(col) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
