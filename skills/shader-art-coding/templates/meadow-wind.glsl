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
const float MEADOW_BLADE_H = 0.50;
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
            float rec = (1.0 + 3.2 * age) * exp(-3.2 * age);
            float wRec = exp(-0.95 * age);
            vec2 radial = dist > 1e-4 ? delta / dist : vec2(0.0);
            vec2 dir = radial + 0.60 * moveDir;
            float dl = length(dir);
            dir = dl > 1e-4 ? dir / dl : vec2(0.0);
            disp += dir * (0.58 * (0.55 + 0.45 * m) * m * rec);
            weight = max(weight, m * wRec);
        }
    }
    float dLen = length(disp);
    if (dLen > 0.58 && dLen > 1e-5) disp *= 0.58 / dLen;
    return vec3(disp, clamp(weight, 0.0, 1.0));
}

vec2 meadowWind(vec2 worldXZ, float t) {
    vec2 dir = normalize(vec2(0.86, 0.51));
    vec3 g = foliageWindGust(t + dot(worldXZ, -dir) * 0.18, 4.8, clamp(WIND_STRENGTH, 0.0, 1.8) * 0.55, 0.0);
    float swirl = gradientNoise(worldXZ * 0.22 - dir * t * 0.45);
    vec2 perp = vec2(-dir.y, dir.x);
    return (dir * g.x + perp * (0.14 * swirl * WIND_STRENGTH)) * 0.36;
}

vec3 intersectMeadowQuad(vec3 ro, vec3 rd, vec3 A, vec3 B, vec3 side, float wA, float wB) {
    vec3 ab = B - A;
    vec3 n = cross(ab, side);
    float denom = dot(rd, n);
    if (abs(denom) < 1e-6) return vec3(-1.0);
    float t = dot(A - ro, n) / denom;
    if (t <= 0.01) return vec3(-1.0);
    vec3 rel = (ro + rd * t) - A;
    float v = dot(rel, ab) / max(dot(ab, ab), 1e-7);
    if (v < 0.0 || v > 1.0) return vec3(-1.0);
    float hw = mix(wA, wB, v);
    float u = dot(rel, side);
    if (abs(u) > hw) return vec3(-1.0);
    return vec3(t, u / max(hw, 1e-5), v);
}

bool traceMeadowBlades(vec3 ro, vec3 rd, float tStart, float tEnd, float t,
                       float lodStart, float lodEnd,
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

    for (int stepIdx = 0; stepIdx < 36; stepIdx++) {
        if (tCurr >= bestT || tCurr >= lodEnd) break;
        float tNext = min(min(tMax.x, tMax.y), tEnd);
        vec2 pm = ro.xz + rd.xz * (0.5 * (tCurr + tNext));
        float yCellMax = meadowHeight(pm) + MEADOW_BLADE_H + 0.16;
        float yRayMin = min(ro.y + rd.y * tCurr, ro.y + rd.y * tNext);
        if (yRayMin <= yCellMax) {
            ivec2 base = ivec2(floor(pm / MEADOW_CELL - 0.5));
            for (int oz = 0; oz < 2; oz++) {
                for (int ox = 0; ox < 2; ox++) {
                    ivec2 c = base + ivec2(ox, oz);
                    vec2 center = (vec2(c) + 0.5) * MEADOW_CELL;
                    float cDist = length(center - ro.xz);
                    if (cDist > lodEnd + 0.7) continue;
                    float lodFade = 1.0 - smoothstep(lodStart, lodEnd, cDist);
                    if (lodFade <= 0.01) continue;

                    float cellY = meadowHeight(center);
                    if (yRayMin > cellY + MEADOW_BLADE_H + 0.10) continue;
                    vec3 contact = meadowContactField(center, t);
                    vec2 windXZ = meadowWind(center, t);
                    int segCount = cDist < 7.0 ? 2 : 1;

                    for (int b = 0; b < 4; b++) {
                        vec3 h = hash33(vec3(vec2(c), float(b) * 13.7 + 1.1));
                        float bladeKeep = smoothstep(0.0, 0.35, lodFade - 0.42 * float(b) / 4.0);
                        if (bladeKeep <= 0.01) continue;

                        vec2 rootXZ = (vec2(c) + 0.08 + 0.84 * h.xy) * MEADOW_CELL;
                        vec3 root = vec3(rootXZ.x, cellY - 0.02, rootXZ.y);
                        float span = mix(0.28, MEADOW_BLADE_H, h.z) * mix(0.60, 1.0, bladeKeep);

                        float yaw = TAU * h.z;
                        vec2 facing = vec2(cos(yaw), sin(yaw));
                        vec2 sideXZ = vec2(-facing.y, facing.x);

                        float flutter = 0.09 * sin(t * 3.8 + yaw * 2.0) * (1.0 - 0.8 * contact.z);
                        vec2 localWind = windXZ * mix(0.75, 1.25, h.x) + facing * flutter;
                        vec4 pose4 = foliageCombineWindContact(localWind, 0.0, contact.xy, contact.z);
                        vec2 dispXZ = pose4.xy + facing * (0.22 * span);
                        mat3 frame = foliageWindFrame(vec3(0.0, 1.0, 0.0), vec3(dispXZ.x, 0.0, dispXZ.y));
                        vec2 pose = vec2(length(dispXZ), 0.0);

                        vec3 p0 = root;
                        vec3 p2 = foliageDeformPoint(root + vec3(0.0, span, 0.0), root, frame, span, pose, pose4.w);
                        vec3 side = normalize(vec3(sideXZ.x, 0.0, sideXZ.y));
                        float baseW = 0.024 * mix(0.85, 1.25, h.y) * mix(0.55, 1.0, bladeKeep);
                        vec3 restN = normalize(vec3(facing.x * 0.48, 0.84, facing.y * 0.48));

                        if (segCount == 1) {
                            vec3 q = intersectMeadowQuad(ro, rd, p0, p2, side, baseW, 0.05 * baseW);
                            if (q.x > 0.0 && q.x < bestT) {
                                bestT = q.x;
                                hit = true;
                                vec3 defN = foliageDeformNormal(root + vec3(0.0, q.z * span, 0.0),
                                                                restN, root, frame, span, pose, pose4.w);
                                if (dot(defN, rd) > 0.0) defN = normalize(vec3(-defN.x, max(defN.y, 0.35), -defN.z));
                                hitNormal = defN;
                                hitInfo = vec4(bestT, q.z, contact.z, h.z);
                                bladeDisp = contact.xy;
                            }
                        } else {
                            vec3 p1 = foliageDeformPoint(root + vec3(0.0, 0.46 * span, 0.0), root, frame, span, pose, pose4.w);
                            for (int seg = 0; seg < 2; seg++) {
                                vec3 A = (seg == 0) ? p0 : p1;
                                vec3 B = (seg == 0) ? p1 : p2;
                                float wA = (seg == 0) ? baseW : 0.62 * baseW;
                                float wB = (seg == 0) ? 0.62 * baseW : 0.05 * baseW;
                                vec3 q = intersectMeadowQuad(ro, rd, A, B, side, wA, wB);
                                if (q.x > 0.0 && q.x < bestT) {
                                    bestT = q.x;
                                    hit = true;
                                    float hFrac = (seg == 0) ? 0.46 * q.z : mix(0.46, 1.0, q.z);
                                    vec3 defN = foliageDeformNormal(root + vec3(0.0, hFrac * span, 0.0),
                                                                    restN, root, frame, span, pose, pose4.w);
                                    if (dot(defN, rd) > 0.0) defN = normalize(vec3(-defN.x, max(defN.y, 0.35), -defN.z));
                                    hitNormal = defN;
                                    hitInfo = vec4(bestT, hFrac, contact.z, h.z);
                                    bladeDisp = contact.xy;
                                }
                            }
                        }
                    }
                }
            }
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
    vec3 sky = mix(vec3(0.54, 0.68, 0.80), vec3(0.14, 0.30, 0.58), pow(up, 0.55));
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
                  && traceMeadowBlades(ro, rd, tSlab, min(maxT, lodEnd), iTime, lodStart, lodEnd, bladeHit, bladeNormal, bladeDisp);

    vec3 col = vec3(0.0);
    float nearMask = 0.0, coverMask = 0.0, contactVis = 0.0;
    vec3 contactDiag = vec3(0.5, 0.5, 0.0);

    if (hitProbe.x > 0.0 && (!hitBlade || hitProbe.x < bladeHit.x) && (tGround < 0.0 || hitProbe.x < tGround)) {
        vec3 n = normalize((ro + rd * hitProbe.x) - probeCenter);
        vec3 albedo = vec3(0.62, 0.44, 0.22);
        col = (albedo * max(dot(n, sunDir), 0.0) + specularGGX(n, -rd, sunDir, 0.28, vec3(0.85, 0.65, 0.35))) * sunColor
            + albedo * hemisphereLight(n, skyFill, vec3(0.10, 0.13, 0.06)) * 0.75;
    } else {
        vec3 groundCol = meadowSky(rd, sunDir);
        if (tGround > 0.0) {
            vec3 pg = ro + rd * tGround;
            vec3 nGround = meadowNormal(pg.xz);
            vec3 contactG = meadowContactField(pg.xz, iTime);
            vec2 windG = meadowWind(pg.xz, iTime);
            vec4 poseG = foliageCombineWindContact(windG, 0.0, contactG.xy, contactG.z);
            float footprint = (2.0 * tGround / (iResolution.y * 1.75)) / max(abs(dot(nGround, rd)), 0.06);
            float tuft = fbmLod(pg.xz * 3.5, 3, footprint * 3.5);
            vec2 sDir = length(poseG.xy) > 1e-4 ? normalize(poseG.xy) : normalize(vec2(0.86, 0.51));
            vec2 sPerp = vec2(-sDir.y, sDir.x);
            vec2 strandUV = vec2(dot(pg.xz, sPerp) * 24.0, dot(pg.xz, sDir) * 6.5);
            float fine = fbmLod(strandUV, 3, footprint * 16.0);
            float micro = fbmLod(strandUV * 1.9 + vec2(3.7, 1.9), 2, footprint * 28.0);
            float lodBlend = smoothstep(lodStart, lodEnd, tGround);
            vec3 turfN = normalize(nGround + vec3(sPerp.x, 0.0, sPerp.y) * (0.28 * micro));
            vec3 nCover = foliageCoverNormal(turfN, poseG.xy, contactG.z, 2.55);
            float coverAO = foliageCoverAO(contactG.z, 0.38) * mix(0.66, 1.04, 0.5 + 0.5 * fine) * mix(0.78, 0.86, lodBlend);
            vec3 coverAlbedo = mix(mix(vec3(0.064, 0.142, 0.034), vec3(0.148, 0.226, 0.054), 0.5 + 0.5 * tuft),
                                   vec3(0.105, 0.108, 0.036), 0.46 * contactG.z);
            float rimWake = smoothstep(0.06, 0.42, length(contactG.xy)) * (1.0 - 0.45 * contactG.z);
            float sheen = max(dot(normalize(vec3(sDir.x, 0.22, sDir.y)), sunDir), 0.0)
                        * pow(max(1.0 - max(dot(nCover, -rd), 0.0), 0.0), 2.1);
            groundCol = coverAlbedo * sunColor * (wrapDiffuse(nCover, sunDir, 0.36) + (0.30 + 0.32 * rimWake) * sheen) * coverAO
                      + coverAlbedo * hemisphereLight(nCover, skyFill, vec3(0.05, 0.07, 0.02)) * coverAO * 0.88;
            coverMask = lodBlend;
            contactVis = contactG.z;
            contactDiag = vec3(clamp(0.5 + 0.5 * contactG.xy / 0.58, 0.0, 1.0), contactG.z);
        }
        if (hitBlade) {
            float bladeLOD = smoothstep(lodStart, lodEnd, bladeHit.x);
            float bladeAO = mix(0.56, 1.04, pow(bladeHit.y, 0.52)) * mix(1.0, 0.42, bladeHit.z);
            vec3 bladeAlbedo = mix(vec3(0.060, 0.132, 0.032),
                                   mix(vec3(0.145, 0.228, 0.052), vec3(0.215, 0.258, 0.062), bladeHit.w),
                                   bladeHit.y);
            bladeAlbedo = mix(bladeAlbedo, vec3(0.105, 0.108, 0.036), 0.42 * bladeHit.z);
            float trans = translucency(bladeNormal, -rd, sunDir, 0.38, 2.4, 0.20) * mix(0.50, 1.0, bladeHit.y);
            vec3 bladeCol = bladeAlbedo * sunColor * (wrapDiffuse(bladeNormal, sunDir, 0.55) + 0.72 * trans) * bladeAO
                          + bladeAlbedo * hemisphereLight(bladeNormal, skyFill, vec3(0.06, 0.08, 0.025)) * bladeAO * 0.90;
            col = mix(bladeCol, groundCol, bladeLOD);
            nearMask = 1.0 - bladeLOD;
            coverMask = bladeLOD;
            contactVis = mix(bladeHit.z, contactVis, bladeLOD);
            contactDiag = mix(vec3(clamp(0.5 + 0.5 * bladeDisp / 0.58, 0.0, 1.0), bladeHit.z), contactDiag, bladeLOD);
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
