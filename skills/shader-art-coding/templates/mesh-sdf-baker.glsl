// Mesh-to-distance-field baking study with an error budget:
// Compares a trilinearly sampled 3D SDF grid (closed torus + hollow thin-walled seed capsule) against exact
// analytic SDFs, alongside an exact closed oriented triangle-mesh calibration octahedron (udTriangle +
// triangleSolidAngle generalized winding number). Supports conservative stepping with zero-crossing bisection
// refinement vs naive sphere tracing, cutaway inspection, and world-space error / missed-wall diagnostics.
// Paste-ready version: python3 scripts/glsl_tools.py bundle templates/mesh-sdf-baker.glsl -o scene.glsl
// @render time=0.0
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=5

#define DEBUG_MODE 0   // 0 final | 1 distance slice | 2 normals | 3 analytic vs sampled & sign | 4 steps | 5 world error & missed wall | 6 lighting terms
#define AA 1           // samples per pixel (4 for stills)

// ---- art and metrology controls (exposed as live sliders in the offline viewer) ----
const float GRID_RES = 64.0;         // discrete 3D SDF grid resolution per axis (16..96)
const float WALL_THICKNESS = 0.068;  // hollow seed-capsule wall thickness in world units (sub-voxel fails!)
const float STEP_MODE = 1.0;         // 1 conservative + bisection refinement | 0 naive unrefined forward trace
const float CUTAWAY = 0.35;          // 0 closed capsule | >0 split-shell cutaway revealing inner wall
const float CAMERA_AZIMUTH = 0.46;   // camera orbit angle (radians)
const float CAMERA_ELEV = 0.38;      // camera elevation angle (radians)
const float LIGHT_ANGLE = 0.78;      // key sun azimuth (radians)
const float EXPOSURE = 1.05;
const float FOCAL = 2.25;

// Tight world-space AABB hugging both the closed torus and hollow seed capsule for finer isotropic voxels.
const vec3 VOL_MIN = vec3(-1.22, -0.02, -0.66);
const vec3 VOL_MAX = vec3(1.22, 1.26, 0.66);

// Subject transforms and dimensions (cleanly separated across x = 0)
const vec3  TORUS_POS = vec3(-0.62, 0.56, 0.04);
const vec2  TORUS_RAD = vec2(0.40, 0.145);
const vec3  CAPSULE_POS = vec3(0.58, 0.66, -0.02);
const float CAPSULE_HALF_H = 0.22;
const float CAPSULE_MID_R = 0.36;
const float CAPSULE_CUT_Y = 0.18;
const vec3  OCTA_POS = vec3(-0.02, 0.20, 0.54);
const float OCTA_RAD = 0.16;

const float MAT_FLOOR = 1.0;
const float MAT_PLINTH = 2.0;
const float MAT_TORUS = 3.0;
const float MAT_CAPSULE = 4.0;
const float MAT_OCTA = 5.0;

// Exact analytic SDF of the open-mouthed hollow seed capsule (matches scripts/bake_mesh_sdf.py).
float sdHollowCapsuleExact(vec3 p, float halfH, float midR, float cutY, float wallThick) {
    vec2 q = vec2(length(p.xz), p.y);
    float dRim = length(q - vec2(midR, cutY));
    float dSide = abs(q.x - midR);
    float dBot = abs(length(vec2(q.x, q.y + halfH)) - midR);
    float dCenter = (q.y >= cutY) ? dRim : ((q.y >= -halfH) ? dSide : dBot);
    return dCenter - 0.5 * wallThick;
}

// Exact signed distance to a closed outward-oriented 8-triangle octahedron via udTriangle + triangleSolidAngle.
float sdOctahedronMesh(vec3 p, float r) {
    float bound = length(p) - r * 1.15;
    if (bound > 0.22) return bound;
    vec3 xp = vec3(r, 0.0, 0.0), xn = vec3(-r, 0.0, 0.0);
    vec3 yp = vec3(0.0, r, 0.0), yn = vec3(0.0, -r, 0.0);
    vec3 zp = vec3(0.0, 0.0, r), zn = vec3(0.0, 0.0, -r);

    float d = 1e9;
    float w = 0.0;
    d = min(d, udTriangle(p, xp, yp, zp)); w += triangleSolidAngle(p, xp, yp, zp);
    d = min(d, udTriangle(p, yp, xn, zp)); w += triangleSolidAngle(p, yp, xn, zp);
    d = min(d, udTriangle(p, xn, yn, zp)); w += triangleSolidAngle(p, xn, yn, zp);
    d = min(d, udTriangle(p, yn, xp, zp)); w += triangleSolidAngle(p, yn, xp, zp);
    d = min(d, udTriangle(p, yp, xp, zn)); w += triangleSolidAngle(p, yp, xp, zn);
    d = min(d, udTriangle(p, xn, yp, zn)); w += triangleSolidAngle(p, xn, yp, zn);
    d = min(d, udTriangle(p, yn, xn, zn)); w += triangleSolidAngle(p, yn, xn, zn);
    d = min(d, udTriangle(p, xp, yn, zn)); w += triangleSolidAngle(p, xp, yn, zn);

    float s = (w / (4.0 * PI) >= 0.5) ? -1.0 : 1.0;
    return s * d;
}

// Smooth maximum for clean slightly-beveled split-shell cutaway edges (avoids C0 trilinear corner collapse).
float smaxCut(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / max(k, 1e-5);
    return max(a, b) + h * h * k * 0.25;
}

// Exact analytic field of the two baked subjects (torus + hollow seed capsule).
vec2 analyticSubjects(vec3 p) {
    vec3 pt = p - TORUS_POS;
    pt.xz = rot2(-0.28) * pt.xz;
    pt.yz = rot2(1.18) * pt.yz;
    float dt = sdTorus(pt, TORUS_RAD);

    vec3 pc = p - CAPSULE_POS;
    pc.xz = rot2(-0.38) * pc.xz;
    float dc = sdHollowCapsuleExact(pc, CAPSULE_HALF_H, CAPSULE_MID_R, CAPSULE_CUT_Y, WALL_THICKNESS);
    if (CUTAWAY > 0.01) {
        // Subtract a front inspection window centered on +Z, stopping smoothly above the intact rounded base pole.
        float angle = mix(0.02, 1.12, clamp(CUTAWAY, 0.0, 1.0));
        float wedge = abs(pc.x) * cos(angle) - pc.z * sin(angle);
        float cutFloor = -0.34 - pc.y;
        float cutRegion = smaxCut(wedge, cutFloor, 0.028);
        dc = smaxCut(dc, -cutRegion, 0.014);
    }
    return (dt < dc) ? vec2(dt, MAT_TORUS) : vec2(dc, MAT_CAPSULE);
}

// Isotropic grid dimensions proportional to [VOL_MIN, VOL_MAX] so X, Y, and Z share the same voxel spacing h.
vec3 volumeGridDims() {
    vec3 bSpan = VOL_MAX - VOL_MIN;
    float minSpan = min(bSpan.x, min(bSpan.y, bSpan.z));
    float baseN = max(floor(GRID_RES + 0.5), 8.0);
    return max(floor(baseN * (bSpan / minSpan) + 0.5), vec3(8.0));
}

// Discrete isotropic trilinearly sampled 3D SDF volume matching a baked float grid over [VOL_MIN, VOL_MAX].
float sampledSubjectsField(vec3 p) {
    vec3 clamped = clamp(p, VOL_MIN, VOL_MAX);
    float outDist = length(p - clamped);
    vec3 dims = volumeGridDims();
    vec3 vc = sdfAtlasWorldToVoxel(clamped, VOL_MIN, VOL_MAX, dims);
    vec3 i0 = floor(vc);
    vec3 i1 = min(i0 + 1.0, dims - 1.0);
    vec3 f = vc - i0;
    vec3 invSpan = 1.0 / max(dims - 1.0, vec3(1.0));
    vec3 bSpan = VOL_MAX - VOL_MIN;

    float c000 = analyticSubjects(VOL_MIN + vec3(i0.x, i0.y, i0.z) * invSpan * bSpan).x;
    float c100 = analyticSubjects(VOL_MIN + vec3(i1.x, i0.y, i0.z) * invSpan * bSpan).x;
    float c010 = analyticSubjects(VOL_MIN + vec3(i0.x, i1.y, i0.z) * invSpan * bSpan).x;
    float c110 = analyticSubjects(VOL_MIN + vec3(i1.x, i1.y, i0.z) * invSpan * bSpan).x;
    float c001 = analyticSubjects(VOL_MIN + vec3(i0.x, i0.y, i1.z) * invSpan * bSpan).x;
    float c101 = analyticSubjects(VOL_MIN + vec3(i1.x, i0.y, i1.z) * invSpan * bSpan).x;
    float c011 = analyticSubjects(VOL_MIN + vec3(i0.x, i1.y, i1.z) * invSpan * bSpan).x;
    float c111 = analyticSubjects(VOL_MIN + vec3(i1.x, i1.y, i1.z) * invSpan * bSpan).x;

    float dBox = mix(
        mix(mix(c000, c100, f.x), mix(c010, c110, f.x), f.y),
        mix(mix(c001, c101, f.x), mix(c011, c111, f.x), f.y),
        f.z
    );
    return (outDist > 0.0) ? length(vec2(outDist, max(dBox, 0.0))) : dBox;
}

float voxelSpacing() {
    vec3 bSpan = VOL_MAX - VOL_MIN;
    vec3 spacing = bSpan / max(volumeGridDims() - 1.0, vec3(1.0));
    return max(spacing.x, max(spacing.y, spacing.z));
}

vec2 mapStage(vec3 p) {
    vec2 res = vec2(p.y + 0.24, MAT_FLOOR);
    float plinth = sdRoundBox(p - vec3(0.0, -0.10, 0.0), vec3(1.42, 0.14, 0.96), 0.025);
    if (plinth < res.x) res = vec2(plinth, MAT_PLINTH);
    vec3 po = p - OCTA_POS;
    po.xz = rot2(0.45) * po.xz;
    float octa = sdOctahedronMesh(po, OCTA_RAD);
    if (octa < res.x) res = vec2(octa, MAT_OCTA);
    return res;
}

vec2 map(vec3 p) {
    vec2 res = mapStage(p);
    float dVol = sampledSubjectsField(p);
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
        float h = voxelSpacing();
        float voxGrid = filteredGrid(p.xz / max(h, 0.01), vec2(footprint / max(h, 0.01)), 18.0);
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
    } else if (id == MAT_CAPSULE) {
        vec3 pc = p - CAPSULE_POS;
        pc.xz = rot2(-0.38) * pc.xz;
        // True signed shell-centerline radius (spherical below -CAPSULE_HALF_H so the outer base never turns dark).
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
    } else {
        albedo = srgbToLinear(vec3(0.24, 0.62, 0.66));
        rough = 0.22;
        metal = 0.75;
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
    float h = voxelSpacing();

#if DEBUG_MODE == 1
    // Vertical cross-section at z = 0 showing baked sampled SDF contours with analytic zero-set overlay.
    vec3 sp = vec3(uv.x * 1.45, uv.y * 0.95 + 0.58, 0.0);
    float dS = sampledSubjectsField(sp);
    float dA = analyticSubjects(sp).x;
    vec3 c = debugDistance(dS);
    float analyticContour = 1.0 - smoothstep(0.0, 0.008, abs(dA));
    c = mix(c, vec3(0.05, 0.95, 0.55), 0.75 * analyticContour);
    return c;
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
    // Analytic vs sampled & sign disagreement diagnostic across the 3D scene and a lower 2D slice band.
    float stripY = 0.22 * iResolution.y;
    if (fragCoord.y < stripY) {
        vec2 suv = vec2((fragCoord.x / iResolution.x - 0.5) * 2.5, (fragCoord.y / stripY) * 1.15 + 0.04);
        vec3 sp3 = vec3(suv.x, suv.y, 0.0);
        float dS3 = sampledSubjectsField(sp3);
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
            vec3 neutral = (hit.y == MAT_PLINTH) ? vec3(0.26, 0.28, 0.31) : (hit.y == MAT_OCTA ? vec3(0.22, 0.38, 0.42) : vec3(0.13, 0.15, 0.18));
            col3 = neutral * lit3;
        }
    }
    float divTop = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - stripY));
    return mix(col3, vec3(0.95), divTop);
#endif

#if DEBUG_MODE == 5
    // Legible dark-slate shaded base; R = world-space surface error, G = missed wall / punch-through, B = sub-voxel wall warning.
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
    // Fixed world-space error scale (0.015 units) so 32^3 -> 64^3 -> 128^3 shows true monotonic world-error decay.
    float errNorm = saturate(worldErr / 0.015);
    float thinWarn = (hit.y == MAT_CAPSULE) ? (1.0 - smoothstep(0.6, 1.5, WALL_THICKNESS / max(h, 1e-4))) : 0.0;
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
        // Warm internal inter-reflection inside the concave hollow seed-capsule cavity.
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
