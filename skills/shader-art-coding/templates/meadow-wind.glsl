// Wind-swept meadow with near bent grass blades, far ground cover, and an analytic recovering contact trail.
// Demonstrates rest-pose wind + contact deformation across a smooth geometry-to-cover LOD transition.
// @render time=2.2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=5

#define DEBUG_MODE 0   // 0 final | 3 LOD & contact mask | 5 contact displacement & weight

// ---- art controls ----
const float WIND_STRENGTH = 0.70;
const float LOD_BOUNDARY = 9.5;
const float SUN_AZIMUTH = 0.78;
const float PROBE_RADIUS = 0.42;

const float MEADOW_CELL = 0.44;
const float MEADOW_BLADE_H = 0.48;
const float MEADOW_MAX_Y = 0.40;
const float CONTACT_RAD = 0.96;

float meadowHeight(vec2 xz) {
    return 0.24 * sin(0.17 * xz.x + 0.30) * cos(0.15 * xz.y - 0.20)
         + 0.16 * (valueNoise(xz * 0.14) - 0.5);
}

vec3 meadowNormal(vec2 xz) {
    float e = 0.06;
    float hx = meadowHeight(xz + vec2(e, 0.0)) - meadowHeight(xz - vec2(e, 0.0));
    float hz = meadowHeight(xz + vec2(0.0, e)) - meadowHeight(xz - vec2(0.0, e));
    return normalize(vec3(-hx, 2.0 * e, -hz));
}

vec2 meadowProbePos(float t) {
    float a = TAU * t / 7.0;
    return vec2(3.2 * sin(a), 9.5 - 5.5 * cos(a));
}

vec3 meadowPushOutOfProbe(vec3 pt, vec3 probeCenter, float collarR, vec2 fallbackDir) {
    vec3 d = pt - probeCenter;
    float dist = length(d);
    if (dist >= collarR) return pt;
    float hLen = length(d.xz);
    vec2 dirXZ = hLen > 1e-4 ? d.xz / hLen : fallbackDir;
    vec3 outDir = normalize(vec3(dirXZ.x, min(d.y / max(collarR, 1e-4), -0.08), dirXZ.y));
    return probeCenter + outDir * collarR;
}

// Analytic critically-damped recovery envelope sampled along recent probe path history.
vec3 meadowContactField(vec2 worldXZ, float t) {
    vec2 disp = vec2(0.0);
    float weight = 0.0;
    for (int i = 0; i < 8; i++) {
        float age = float(i) * 0.22;
        float ts = max(t - age, 0.0);
        vec2 p = meadowProbePos(ts);
        vec2 pPrev = meadowProbePos(max(ts - 0.05, 0.0));
        vec2 move = p - pPrev;
        vec2 moveDir = length(move) > 1e-4 ? normalize(move) : vec2(0.0);
        vec2 delta = worldXZ - p;
        float dist = length(delta);
        float m = 1.0 - smoothstep(0.18 * CONTACT_RAD, CONTACT_RAD, dist);
        if (m > 0.0) {
            float rec = (1.0 + 2.5 * age) * exp(-2.5 * age);
            float wRec = exp(-0.85 * age);
            vec2 radial = dist > 1e-4 ? delta / dist : vec2(0.0);
            vec2 lateral = dot(radial, moveDir) < 0.0 ? (radial - moveDir * dot(radial, moveDir)) : radial;
            vec2 dir = lateral + 1.45 * moveDir;
            float dl = length(dir);
            dir = dl > 1e-4 ? dir / dl : vec2(0.0);
            disp += dir * (0.62 * (0.60 + 0.40 * m) * m * rec);
            weight = max(weight, m * wRec);
        }
    }
    float dLen = length(disp);
    if (dLen > 0.62 && dLen > 1e-5) disp *= 0.62 / dLen;
    return vec3(disp, clamp(weight, 0.0, 1.0));
}

vec2 meadowWind(vec2 worldXZ, float t) {
    vec2 dir = normalize(vec2(0.86, 0.51));
    vec3 g = foliageWindGust(t + dot(worldXZ, -dir) * 0.18, 4.8, clamp(WIND_STRENGTH, 0.0, 1.8) * 0.55, 0.0);
    float swirl = gradientNoise(worldXZ * 0.22 - dir * t * 0.45);
    vec2 perp = vec2(-dir.y, dir.x);
    return (dir * g.x + perp * (0.14 * swirl * WIND_STRENGTH)) * 0.36;
}

vec3 intersectMeadowQuad(vec3 ro, vec3 rd, vec3 A, vec3 B, vec3 side, float wA, float wB, float vMin, float vMax) {
    vec3 ab = B - A;
    vec3 n = cross(ab, side);
    float denom = dot(rd, n);
    if (abs(denom) < 1e-6) return vec3(-1.0);
    float t = dot(A - ro, n) / denom;
    if (t <= 0.01) return vec3(-1.0);
    vec3 rel = (ro + rd * t) - A;
    float v = dot(rel, ab) / max(dot(ab, ab), 1e-7);
    if (v < vMin || v > vMax) return vec3(-1.0);
    float vc = clamp(v, 0.0, 1.0);
    float hw = mix(wA, wB, vc);
    float u = dot(rel, side);
    if (abs(u) > hw) return vec3(-1.0);
    return vec3(t, u / max(hw, 1e-5), vc);
}

bool traceMeadowBlades(vec3 ro, vec3 rd, float tStart, float tEnd, float t,
                       float lodStart, float lodEnd, vec3 probeCenter,
                       out vec4 hitInfo, out vec3 hitNormal, out vec2 bladeDisp) {
    hitInfo = vec4(1e9, 0.0, 0.0, 0.0);
    hitNormal = vec3(0.0, 1.0, 0.0);
    bladeDisp = vec2(0.0);
    if (tEnd <= tStart) return false;

    vec2 pStart = ro.xz + rd.xz * tStart;
    vec2 invDir = vec2(abs(rd.x) > 1e-6 ? 1.0 / rd.x : 1e6,
                       abs(rd.z) > 1e-6 ? 1.0 / rd.z : 1e6);
    ivec2 stepDir = ivec2(rd.x >= 0.0 ? 1 : -1, rd.z >= 0.0 ? 1 : -1);
    ivec2 cell = ivec2(floor(pStart / MEADOW_CELL));
    vec2 nextBoundary = (vec2(cell) + vec2(stepDir.x > 0 ? 1.0 : 0.0, stepDir.y > 0 ? 1.0 : 0.0)) * MEADOW_CELL;
    vec2 tMax = tStart + (nextBoundary - pStart) * invDir;
    vec2 tDelta = abs(invDir) * MEADOW_CELL;

    float bestT = tEnd;
    bool hit = false;
    float tCurr = tStart;
    float collarR = PROBE_RADIUS + 0.10;
    float xzLen2 = max(dot(rd.xz, rd.xz), 1e-6);
    float yCellSpan = abs(rd.y) * MEADOW_CELL * inversesqrt(xzLen2);
    ivec2 prevBase = ivec2(999999);

    for (int stepIdx = 0; stepIdx < 36; stepIdx++) {
        if (tCurr >= bestT || tCurr >= lodEnd) break;
        float tNext = min(min(tMax.x, tMax.y), tEnd);
        vec2 pm = ro.xz + rd.xz * (0.5 * (tCurr + tNext));
        float yCellMax = meadowHeight(pm) + MEADOW_BLADE_H + 0.14;
        float yRayMin = min(ro.y + rd.y * tCurr, ro.y + rd.y * tNext);
        if (yRayMin <= yCellMax) {
            ivec2 base = ivec2(floor(pm / MEADOW_CELL - 0.5));
            for (int oz = 0; oz < 2; oz++) {
                for (int ox = 0; ox < 2; ox++) {
                    ivec2 c = base + ivec2(ox, oz);
                    if (c.x >= prevBase.x && c.x <= prevBase.x + 1 && c.y >= prevBase.y && c.y <= prevBase.y + 1) continue;
                    vec2 center = (vec2(c) + 0.5) * MEADOW_CELL;
                    float cDist = length(center - ro.xz);
                    if (cDist > lodEnd + 0.6) continue;
                    float lodFade = 1.0 - smoothstep(lodStart, lodEnd, cDist);
                    if (lodFade <= 0.01) continue;

                    float cellY = meadowHeight(center);
                    float tAtCell = dot(center - ro.xz, rd.xz) / xzLen2;
                    float yAtCell = ro.y + rd.y * max(tAtCell, 0.0);
                    if (yAtCell - yCellSpan > cellY + MEADOW_BLADE_H + 0.08) continue;
                    vec3 contact = meadowContactField(center, t);
                    bool nearProbe = length(center - probeCenter.xz) < PROBE_RADIUS + 1.05;
                    vec2 windXZ = meadowWind(center, t);
                    int segCount = cDist < 5.6 ? 2 : 1;

                    for (int b = 0; b < 4; b++) {
                        vec3 h = hash33(vec3(vec2(c), float(b) * 13.7 + 1.1));
                        float bladeKeep = smoothstep(0.0, 0.35, lodFade - 0.42 * float(b) / 4.0);
                        if (bladeKeep <= 0.01) continue;

                        vec2 rootXZ = (vec2(c) + 0.08 + 0.84 * h.xy) * MEADOW_CELL;
                        vec3 root = vec3(rootXZ.x, cellY - 0.055, rootXZ.y);
                        float span = mix(0.28, MEADOW_BLADE_H + 0.03, h.z) * mix(0.60, 1.0, bladeKeep);

                        float yaw = TAU * h.z;
                        vec2 facing = vec2(cos(yaw), sin(yaw));
                        vec2 sideXZ = vec2(-facing.y, facing.x);

                        float flutter = 0.09 * sin(t * 3.8 + yaw * 2.0) * (1.0 - 0.85 * contact.z);
                        vec2 localWind = windXZ * mix(0.75, 1.25, h.x) + facing * flutter;
                        vec4 pose4 = foliageCombineWindContact(localWind, 0.0, contact.xy, contact.z);
                        if (nearProbe) {
                            float dpRoot = length(rootXZ - probeCenter.xz);
                            float cw = 1.0 - smoothstep(PROBE_RADIUS * 0.8, collarR + 0.35, dpRoot);
                            pose4.w = max(pose4.w, cw * 0.9);
                        }
                        vec2 dispXZ = pose4.xy + facing * (0.24 * span);
                        mat3 frame = foliageWindFrame(vec3(0.0, 1.0, 0.0), vec3(dispXZ.x, 0.0, dispXZ.y));
                        vec2 pose = vec2(length(dispXZ), 0.0);

                        vec3 p0 = root;
                        vec3 p2 = foliageDeformPoint(root + vec3(0.0, span, 0.0), root, frame, span, pose, pose4.w);
                        if (nearProbe) {
                            vec2 pAway = length(rootXZ - probeCenter.xz) > 1e-4 ? normalize(rootXZ - probeCenter.xz) : facing;
                            p2 = meadowPushOutOfProbe(p2, probeCenter, collarR, pAway);
                        }
                        vec3 side = normalize(vec3(sideXZ.x, 0.0, sideXZ.y));
                        float baseW = 0.023 * mix(0.85, 1.22, h.y) * mix(0.55, 1.0, bladeKeep);

                        if (segCount == 1) {
                            vec3 q = intersectMeadowQuad(ro, rd, p0, p2, side, baseW, 0.05 * baseW, 0.0, 1.0);
                            if (q.x > 0.0 && q.x < bestT) {
                                bestT = q.x;
                                hit = true;
                                vec3 restN = normalize(vec3(facing.x * 0.45, 0.82, facing.y * 0.45) + side * (q.y * 0.36));
                                vec3 defN = foliageDeformNormal(root + vec3(0.0, q.z * span, 0.0),
                                                                restN, root, frame, span, pose, pose4.w);
                                if (dot(defN, rd) > 0.0) defN = normalize(vec3(-defN.x, max(defN.y, 0.35), -defN.z));
                                hitNormal = defN;
                                hitInfo = vec4(bestT, q.z, contact.z, q.y * 0.5 + 0.5 * h.z);
                                bladeDisp = contact.xy;
                            }
                        } else {
                            vec3 p1 = foliageDeformPoint(root + vec3(0.0, 0.48 * span, 0.0), root, frame, span, pose, pose4.w);
                            if (nearProbe) {
                                vec2 pAway = length(rootXZ - probeCenter.xz) > 1e-4 ? normalize(rootXZ - probeCenter.xz) : facing;
                                p1 = meadowPushOutOfProbe(p1, probeCenter, collarR, pAway);
                            }
                            for (int seg = 0; seg < 2; seg++) {
                                vec3 A = (seg == 0) ? p0 : p1;
                                vec3 B = (seg == 0) ? p1 : p2;
                                float wA = (seg == 0) ? baseW : 0.62 * baseW;
                                float wB = (seg == 0) ? 0.62 * baseW : 0.05 * baseW;
                                float vMin = (seg == 0) ? 0.0 : -0.04;
                                float vMax = (seg == 0) ? 1.04 : 1.0;
                                vec3 q = intersectMeadowQuad(ro, rd, A, B, side, wA, wB, vMin, vMax);
                                if (q.x > 0.0 && q.x < bestT) {
                                    bestT = q.x;
                                    hit = true;
                                    float hFrac = (seg == 0) ? 0.48 * q.z : mix(0.48, 1.0, q.z);
                                    vec3 restN = normalize(vec3(facing.x * 0.45, 0.82, facing.y * 0.45) + side * (q.y * 0.36));
                                    vec3 defN = foliageDeformNormal(root + vec3(0.0, hFrac * span, 0.0),
                                                                    restN, root, frame, span, pose, pose4.w);
                                    if (dot(defN, rd) > 0.0) defN = normalize(vec3(-defN.x, max(defN.y, 0.35), -defN.z));
                                    hitNormal = defN;
                                    hitInfo = vec4(bestT, hFrac, contact.z, q.y * 0.5 + 0.5 * h.z);
                                    bladeDisp = contact.xy;
                                }
                            }
                        }
                    }
                }
            }
            prevBase = base;
        }
        if (tMax.x < tMax.y) {
            tCurr = tMax.x;
            tMax.x += tDelta.x;
            cell.x += stepDir.x;
        } else {
            tCurr = tMax.y;
            tMax.y += tDelta.y;
            cell.y += stepDir.y;
        }
    }
    return hit;
}

float traceMeadowGround(vec3 ro, vec3 rd, float tMax) {
    float t = 0.02;
    if (ro.y > MEADOW_MAX_Y + 0.02) {
        if (rd.y >= 0.0) return -1.0;
        t = max(t, (MEADOW_MAX_Y - ro.y) / rd.y);
    }
    float prevT = t;
    for (int i = 0; i < 40; i++) {
        t += clamp(0.18 + 0.055 * t, 0.18, 2.2);
        if (t > tMax) break;
        if ((ro.y + rd.y * t) - meadowHeight(ro.xz + rd.xz * t) <= 0.0) {
            float lo = prevT, hi = t;
            for (int j = 0; j < 5; j++) {
                float mid = 0.5 * (lo + hi);
                if ((ro.y + rd.y * mid) - meadowHeight(ro.xz + rd.xz * mid) > 0.0) lo = mid; else hi = mid;
            }
            return 0.5 * (lo + hi);
        }
        prevT = t;
    }
    return -1.0;
}

vec3 meadowSky(vec3 rd, vec3 sunDir) {
    float up = clamp(rd.y, 0.0, 1.0);
    vec3 sky = mix(vec3(0.58, 0.71, 0.83), vec3(0.14, 0.30, 0.58), pow(up, 0.55));
    sky += vec3(0.45, 0.34, 0.22) * pow(1.0 - up, 5.0);
    float sc = max(dot(rd, sunDir), 0.0);
    return sky + vec3(1.6, 1.15, 0.72) * pow(sc, 64.0) * 0.45
               + vec3(4.5, 3.6, 2.4) * smoothstep(0.9992, 0.99985, sc);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 probeXZ = meadowProbePos(iTime);
    vec3 probeCenter = vec3(probeXZ.x, meadowHeight(probeXZ) + PROBE_RADIUS * 0.88, probeXZ.y);
    vec3 ta = vec3(0.0, meadowHeight(vec2(0.0, 7.6)) + 0.25, 7.6);
    vec3 ro = ta + vec3(0.0, 1.44, -5.85);
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 rd = cameraRay(cam, uv, 1.75);

    vec3 sunDir = normalize(vec3(0.91 * sin(SUN_AZIMUTH), 0.41, 0.91 * cos(SUN_AZIMUTH)));
    vec3 sunColor = vec3(2.85, 2.38, 1.82);
    vec3 skyFill = vec3(0.42, 0.58, 0.78);
    float lodStart = max(LOD_BOUNDARY - 2.4, 0.5);
    float lodEnd = max(LOD_BOUNDARY + 2.4, lodStart + 1.0);

    vec2 hitProbe = iSphere(ro, rd, probeCenter, PROBE_RADIUS);
    float tGround = traceMeadowGround(ro, rd, 85.0);
    if (tGround < 0.0 && hitProbe.x < 0.0) {
        vec3 sky = meadowSky(rd, sunDir);
#if DEBUG_MODE == 3 || DEBUG_MODE == 5
        sky = vec3(0.04, 0.05, 0.07);
#endif
        fragColor = vec4(linearToSrgb(tonemapAgX(sky)), 1.0);
        return;
    }

    float maxT = tGround > 0.0 ? tGround : 85.0;
    if (hitProbe.x > 0.0 && hitProbe.x < maxT) maxT = hitProbe.x;
    float tSlab = ro.y > MEADOW_MAX_Y + MEADOW_BLADE_H
                ? (rd.y < -1e-4 ? max(0.02, (MEADOW_MAX_Y + MEADOW_BLADE_H - ro.y) / rd.y) : 1e9)
                : 0.02;

    vec4 bladeHit;
    vec3 bladeNormal;
    vec2 bladeDisp;
    bool hitBlade = (tSlab < min(maxT, lodEnd))
                  && traceMeadowBlades(ro, rd, tSlab, min(maxT, lodEnd), iTime, lodStart, lodEnd, probeCenter, bladeHit, bladeNormal, bladeDisp);

    vec3 col = vec3(0.0);
    float nearMask = 0.0, coverMask = 0.0, contactVis = 0.0;
    vec3 contactDiag = vec3(0.5, 0.5, 0.0);

    if (hitProbe.x > 0.0 && (!hitBlade || hitProbe.x < bladeHit.x) && (tGround < 0.0 || hitProbe.x < tGround)) {
        vec3 n = normalize((ro + rd * hitProbe.x) - probeCenter);
        float grain = fbm(vec2(atan(n.z, n.x) * 4.5, n.y * 10.0), 3);
        vec3 nb = normalize(n + vec3(0.0, 0.04 * (grain - 0.5), 0.0));
        float collarAO = mix(0.55, 1.0, smoothstep(-0.85, 0.10, n.y));
        vec3 albedo = mix(vec3(0.36, 0.29, 0.21), vec3(0.54, 0.41, 0.25), 0.5 + 0.5 * grain);
        col = (albedo * max(dot(nb, sunDir), 0.0) + specularGGX(nb, -rd, sunDir, mix(0.34, 0.24, 0.5 + 0.5 * grain), vec3(0.75, 0.60, 0.38))) * sunColor * collarAO
            + albedo * hemisphereLight(nb, skyFill, vec3(0.08, 0.13, 0.04)) * 0.78 * collarAO;
    } else {
        vec3 groundCol = meadowSky(rd, sunDir);
        if (tGround > 0.0) {
            vec3 pg = ro + rd * tGround;
            vec3 nGround = meadowNormal(pg.xz);
            vec3 contactG = meadowContactField(pg.xz, iTime);
            vec2 windG = meadowWind(pg.xz, iTime);
            vec4 poseG = foliageCombineWindContact(windG, 0.0, contactG.xy, contactG.z);
            float footprint = (2.0 * tGround / (iResolution.y * 1.75)) / max(abs(dot(nGround, rd)), 0.06);
            float tuft = fbmLod(pg.xz * 3.2, 3, footprint * 3.2);
            vec2 sDir = length(poseG.xy) > 1e-4 ? normalize(poseG.xy) : normalize(vec2(0.86, 0.51));
            vec2 sPerp = vec2(-sDir.y, sDir.x);
            vec2 turfUV = mat2(0.86, -0.51, 0.51, 0.86) * (pg.xz - poseG.xy * 0.45) * vec2(18.0, 6.5);
            float fine = fbmLod(turfUV, 3, footprint * 14.0);
            float micro = fbmLod(turfUV * 1.8 + vec2(3.7, 1.9), 2, footprint * 26.0);
            float thatch = smoothstep(0.28, 0.72, fbmLod(pg.xz * 8.5 + vec2(5.1, 2.3), 2, footprint * 8.5));
            float lodBlend = smoothstep(lodStart, lodEnd, tGround);
            float pocketAO = mix(0.64, 1.04, smoothstep(-0.45, 0.45, fine));
            float probeCollarAO = 1.0 - 0.58 * exp(-3.5 * max(length(pg.xz - probeCenter.xz) - PROBE_RADIUS * 0.65, 0.0));
            vec3 turfN = normalize(nGround + vec3(sPerp.x, 0.0, sPerp.y) * (0.28 * micro) + vec3(sDir.x, 0.0, sDir.y) * (0.14 * fine));
            vec3 nCover = foliageCoverNormal(turfN, poseG.xy, contactG.z, 2.75);
            float coverAO = foliageCoverAO(contactG.z, 0.38) * pocketAO * probeCollarAO * mix(0.76, 0.85, lodBlend);
            vec3 lushCover = mix(vec3(0.056, 0.130, 0.030), vec3(0.145, 0.222, 0.052), 0.5 + 0.5 * tuft);
            lushCover = mix(lushCover, vec3(0.155, 0.165, 0.052), 0.28 * thatch);
            vec3 coverAlbedo = mix(lushCover, vec3(0.095, 0.102, 0.034), 0.48 * contactG.z);
            float rimWake = smoothstep(0.06, 0.42, length(contactG.xy)) * (1.0 - 0.45 * contactG.z);
            float sheen = max(dot(normalize(vec3(sDir.x, 0.22, sDir.y)), sunDir), 0.0)
                        * pow(max(1.0 - max(dot(nCover, -rd), 0.0), 0.0), 2.1);
            groundCol = coverAlbedo * sunColor * (wrapDiffuse(nCover, sunDir, 0.36) + (0.30 + 0.34 * rimWake) * sheen) * coverAO
                      + coverAlbedo * hemisphereLight(nCover, skyFill, vec3(0.05, 0.07, 0.02)) * coverAO * 0.88;
            coverMask = lodBlend;
            contactVis = contactG.z;
            contactDiag = vec3(clamp(0.5 + 0.5 * contactG.xy / 0.62, 0.0, 1.0), contactG.z);
        }
        if (hitBlade) {
            float bladeLOD = smoothstep(lodStart, lodEnd, bladeHit.x);
            float bladeAO = mix(0.46, 1.04, pow(bladeHit.y, 0.55)) * mix(1.0, 0.42, bladeHit.z);
            vec3 bladeAlbedo = mix(vec3(0.058, 0.128, 0.030),
                                   mix(vec3(0.142, 0.226, 0.050), vec3(0.218, 0.260, 0.062), fract(bladeHit.w * 2.0)),
                                   bladeHit.y);
            bladeAlbedo = mix(bladeAlbedo, vec3(0.098, 0.105, 0.034), 0.42 * bladeHit.z);
            float trans = translucency(bladeNormal, -rd, sunDir, 0.38, 2.4, 0.20) * mix(0.45, 1.0, bladeHit.y);
            vec3 bladeCol = bladeAlbedo * sunColor * (wrapDiffuse(bladeNormal, sunDir, 0.55) + 0.72 * trans) * bladeAO
                          + bladeAlbedo * hemisphereLight(bladeNormal, skyFill, vec3(0.06, 0.08, 0.025)) * bladeAO * 0.90;
            col = mix(bladeCol, groundCol, bladeLOD);
            nearMask = 1.0 - bladeLOD;
            coverMask = bladeLOD;
            contactVis = mix(bladeHit.z, contactVis, bladeLOD);
            contactDiag = mix(vec3(clamp(0.5 + 0.5 * bladeDisp / 0.62, 0.0, 1.0), bladeHit.z), contactDiag, bladeLOD);
        } else {
            col = groundCol;
        }
        float fogT = 1.0 - exp(-0.012 * max(maxT - 4.0, 0.0));
        col = mix(col, meadowSky(normalize(vec3(rd.x, max(rd.y, 0.02), rd.z)), sunDir), clamp(fogT, 0.0, 0.85));
    }

#if DEBUG_MODE == 3
    fragColor = vec4(nearMask, coverMask, contactVis, 1.0);
    return;
#elif DEBUG_MODE == 5
    fragColor = vec4(contactDiag, 1.0);
    return;
#endif
    fragColor = vec4(linearToSrgb(tonemapAgX(col * 1.15)) + ditherTPDF(fragCoord, iFrame), 1.0);
}
