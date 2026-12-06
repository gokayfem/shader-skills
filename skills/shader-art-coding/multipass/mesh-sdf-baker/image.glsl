// Image pass: Raymarches the baked 64^3 3D SDF slice atlas stored in iChannel0 using sampleSdfAtlas() and
// conservative stepping with zero-crossing bisection refinement (raymarchRefined vs naive raymarch).
// Bind Buffer A to iChannel0 with linear filtering, clamp wrapping, floating-point storage, no mipmaps.

#define DEBUG_MODE 0   // 0 final | 1 atlas slice contours | 2 normals | 3 sign disagreement | 4 steps | 5 world error & missed wall | 6 lighting terms
#define AA 1

const float STEP_MODE = 1.0;         // 1 conservative + bisection refinement | 0 naive sphere trace
const float CAMERA_AZIMUTH = 0.46;   // camera orbit angle (radians)
const float CAMERA_ELEV = 0.38;      // camera elevation angle (radians)
const float LIGHT_ANGLE = 0.78;      // key sun azimuth (radians)
const float EXPOSURE = 1.05;
const float FOCAL = 2.25;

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

void material(float id, vec3 p, float footprint, out vec3 albedo, out float rough, out float metal) {
    rough = 0.55;
    metal = 0.0;
    if (id == MAT_FLOOR) {
        float majorG = filteredGrid(p.xz * 1.0, vec2(footprint * 1.0), 40.0);
        float minorG = filteredGrid(p.xz * 4.0, vec2(footprint * 4.0), 28.0);
        vec3 base = srgbToLinear(vec3(0.14, 0.16, 0.19));
        base = mix(base, srgbToLinear(vec3(0.19, 0.22, 0.26)), 0.45 * minorG);
        albedo = mix(base, srgbToLinear(vec3(0.30, 0.34, 0.38)), 0.70 * majorG);
        rough = 0.78;
    } else if (id == MAT_PLINTH) {
        float h = sdfVoxelSpacing();
        float voxGrid = filteredGrid(p.xz / h, vec2(footprint / h), 18.0);
        float topMask = smoothstep(0.02, 0.039, p.y);
        vec3 stone = srgbToLinear(vec3(0.70, 0.68, 0.63));
        vec3 lines = srgbToLinear(vec3(0.46, 0.50, 0.48));
        albedo = mix(stone, lines, 0.32 * voxGrid * topMask);
        rough = 0.72;
    } else if (id == MAT_TORUS) {
        float grainFade = 1.0 - smoothstep(0.004, 0.020, footprint);
        float glazeVar = 0.035 * gradientNoise(p.xz * 14.0 + p.y * 9.0) * grainFade;
        albedo = srgbToLinear(vec3(0.80, 0.37, 0.24)) * (1.0 + glazeVar);
        rough = clamp(0.27 - 0.04 * glazeVar, 0.20, 0.36);
    } else {
        vec3 pc = p - CAPSULE_POS;
        pc.xz = rot2(-0.38) * pc.xz;
        float rShell = (pc.y < -CAPSULE_HALF_H) ? length(pc - vec3(0.0, -CAPSULE_HALF_H, 0.0)) : length(pc.xz);
        float innerMask = 1.0 - smoothstep(CAPSULE_MID_R - 0.006, CAPSULE_MID_R + 0.006, rShell);
        float cutFace = 0.0;
        if (CUTAWAY > 0.01) {
            float angle = mix(0.02, 1.12, clamp(CUTAWAY, 0.0, 1.0));
            float wedge = abs(pc.x) * cos(angle) - pc.z * sin(angle);
            float cutFloor = -0.34 - pc.y;
            float cutRegion = smaxCut(wedge, cutFloor, 0.028);
            cutFace = 1.0 - smoothstep(0.002, 0.010, abs(cutRegion));
        }
        float grainFade = 1.0 - smoothstep(0.004, 0.022, footprint);
        float fineGrain = gradientNoise(pc.xz * 26.0 + vec2(pc.y * 18.0)) * grainFade;
        vec3 outerCol = srgbToLinear(vec3(0.58, 0.50, 0.35)) * (1.0 + 0.045 * fineGrain);
        vec3 innerCol = srgbToLinear(vec3(0.30, 0.26, 0.20)) * (1.0 + 0.055 * fineGrain);
        vec3 cutCol = srgbToLinear(vec3(0.74, 0.68, 0.54)) * (1.0 + 0.03 * fineGrain);
        albedo = mix(mix(outerCol, innerCol, innerMask), cutCol, 0.85 * cutFace);
        rough = mix(mix(0.38, 0.68, innerMask), 0.54, cutFace);
        metal = mix(0.08, 0.0, cutFace);
    }
}

vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float az = CAMERA_AZIMUTH + 0.18 * iTime;
    float el = clamp(CAMERA_ELEV, 0.10, 1.35);
    float dist = 2.68;
    vec3 ta = vec3(-0.02, 0.48, 0.02);
    vec3 ro = ta + dist * vec3(cos(el) * sin(az), sin(el), cos(el) * cos(az));
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec3 rd = cameraRay(cam, uv, FOCAL);

    vec3 sunDir = normalize(vec3(cos(LIGHT_ANGLE) * 0.82, 0.76, sin(LIGHT_ANGLE) * 0.82));
    vec3 sunCol = vec3(3.1, 2.75, 2.35);
    vec3 skyFill = vec3(0.34, 0.44, 0.58);
    vec3 groundFill = vec3(0.18, 0.16, 0.13);
    float h = sdfVoxelSpacing();

#if DEBUG_MODE == 1
    vec3 sp = vec3(uv.x * 1.45, uv.y * 0.95 + 0.58, 0.0);
    float dS = sampleSdfAtlas(iChannel0, sp, VOL_MIN, VOL_MAX, VOL_DIMS, VOL_TILES_PER_ROW);
    float dA = analyticSubjects(sp).x;
    vec3 c = debugDistance(dS);
    float analyticContour = 1.0 - smoothstep(0.0, 0.008, abs(dA));
    return mix(c, vec3(0.05, 0.95, 0.55), 0.75 * analyticContour);
#endif

    vec3 sky = mix(srgbToLinear(vec3(0.12, 0.15, 0.19)), srgbToLinear(vec3(0.28, 0.36, 0.46)), saturate(0.5 + 0.8 * rd.y));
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
    material(hit.y, p, t * 2.0 / (iResolution.y * FOCAL), albedo, rough, metal);

#if DEBUG_MODE == 2
    return debugNormal(n);
#endif

    float sha = sampledSoftShadow(p + n * max(0.012, 0.35 * h), sunDir, max(0.02, 0.45 * h), 7.0, 10.0);
    float ao = calcAO(p, n, 0.18);
    vec3 refl = reflect(rd, n);
    vec3 f0 = mix(vec3(0.04), albedo, metal);

    vec3 key = shadePBR(n, v, sunDir, albedo, rough, metal) * sunCol * sha;
    vec3 fill = albedo * (1.0 - metal) * hemisphereLight(n, skyFill, groundFill) * ao;
    vec3 spec = envBRDFApprox(f0, max(dot(n, v), 0.0), rough)
              * mix(groundFill, skyFill * 1.4, smoothstep(-0.2, 0.4, refl.y)) * ao;
    vec3 bounceDir = normalize(vec3(-sunDir.x, 0.15, -sunDir.z));
    vec3 bounce = albedo * (1.0 - metal) * vec3(0.26, 0.22, 0.17) * clamp(dot(n, bounceDir), 0.0, 1.0) * ao;
    if (hit.y == MAT_CAPSULE) {
        bounce += albedo * vec3(0.28, 0.23, 0.16) * (1.0 - ao) * (0.45 + 0.55 * saturate(n.y * 0.5 + 0.5));
    }

#if DEBUG_MODE == 6
    return vec3(luminance(key), luminance(fill + bounce), luminance(spec));
#endif

    vec3 col = key + fill + spec + bounce;
    return mix(col, sky, distanceFog(t, 0.035));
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
