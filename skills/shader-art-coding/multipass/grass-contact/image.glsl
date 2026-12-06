// Image: near individual bent grass blades + far ground cover reading the same toroidal contact field.
#define DEBUG_MODE 0 // 0 final | 2 normals | 3 LOD & contact mask | 5 contact field | 6 lighting & AO

const float BLADE_CELL = 0.44;
const float BLADE_MAX_H = 0.48;
const float TERRAIN_MAX_Y = 0.40;

vec2 grassWindVector(vec2 worldXZ, float simTime) {
    vec2 dir = normalize(vec2(0.86, 0.51));
    vec3 g0 = foliageWindGust(simTime + dot(worldXZ, -dir) * 0.18, 4.8, clamp(WIND_STRENGTH, 0.0, 1.8) * 0.55, 0.0);
    float swirl = gradientNoise(worldXZ * 0.22 - dir * simTime * 0.45);
    vec2 perp = vec2(-dir.y, dir.x);
    return (dir * g0.x + perp * (0.14 * swirl * WIND_STRENGTH)) * 0.36;
}

float sphereShadow(vec3 p, vec3 l, vec3 center, float radius) {
    vec3 oc = p - center;
    float b = dot(oc, l);
    if (b > 0.0) return 1.0;
    vec3 closest = oc - l * b;
    float d = length(closest) - radius;
    return smoothstep(-0.06, 0.24, d);
}

vec3 pushOutOfProbe(vec3 pt, vec3 probeCenter, float collarR, vec2 fallbackDir) {
    vec3 d = pt - probeCenter;
    float dist = length(d);
    if (dist >= collarR) return pt;
    float hLen = length(d.xz);
    vec2 dirXZ = hLen > 1e-4 ? d.xz / hLen : fallbackDir;
    vec3 outDir = normalize(vec3(dirXZ.x, min(d.y / max(collarR, 1e-4), -0.08), dirXZ.y));
    return probeCenter + outDir * collarR;
}

// Intersect ray (ro, rd) with one quad segment [A, B] of width direction `side` and half-widths (wA, wB).
// [vMin, vMax] allows a small overlap at interior bend joints to eliminate hairline slit gaps.
vec3 intersectBladeQuad(vec3 ro, vec3 rd, vec3 A, vec3 B, vec3 side, float wA, float wB, float vMin, float vMax) {
    vec3 ab = B - A;
    vec3 n = cross(ab, side);
    float denom = dot(rd, n);
    if (abs(denom) < 1e-6) return vec3(-1.0);
    float t = dot(A - ro, n) / denom;
    if (t <= 0.01) return vec3(-1.0);
    vec3 rel = (ro + rd * t) - A;
    float ab2 = max(dot(ab, ab), 1e-7);
    float v = dot(rel, ab) / ab2;
    if (v < vMin || v > vMax) return vec3(-1.0);
    float vc = clamp(v, 0.0, 1.0);
    float u = dot(rel, side);
    float hw = mix(wA, wB, vc);
    if (abs(u) > hw) return vec3(-1.0);
    return vec3(t, u / max(hw, 1e-5), vc);
}

// Trace curved grass blades inside 2D DDA cells over [tStart, tEnd].
bool traceNearBlades(vec3 ro, vec3 rd, float tStart, float tEnd, float simTime,
                     ivec2 originCell, ivec2 gridDim, float lodStart, float lodEnd, vec3 probeCenter,
                     out vec4 hitInfo, out vec3 hitNormal, out vec2 bladeDisp) {
    hitInfo = vec4(1e9, 0.0, 0.0, 0.0);
    hitNormal = vec3(0.0, 1.0, 0.0);
    bladeDisp = vec2(0.0);
    if (tEnd <= tStart) return false;

    vec2 pStart = ro.xz + rd.xz * tStart;
    vec2 rDir = rd.xz;
    vec2 invDir = vec2(abs(rDir.x) > 1e-6 ? 1.0 / rDir.x : 1e6,
                       abs(rDir.y) > 1e-6 ? 1.0 / rDir.y : 1e6);
    ivec2 stepDir = ivec2(rDir.x >= 0.0 ? 1 : -1, rDir.y >= 0.0 ? 1 : -1);
    ivec2 cell = ivec2(floor(pStart / BLADE_CELL));

    vec2 nextBoundary = (vec2(cell) + vec2(stepDir.x > 0 ? 1.0 : 0.0, stepDir.y > 0 ? 1.0 : 0.0)) * BLADE_CELL;
    vec2 tMax = tStart + (nextBoundary - pStart) * invDir;
    vec2 tDelta = abs(invDir) * BLADE_CELL;

    float bestT = tEnd;
    bool hit = false;
    float tCurr = tStart;
    float collarR = PROBE_RADIUS + 0.10;
    float xzLen2 = max(dot(rd.xz, rd.xz), 1e-6);
    float yCellSpan = abs(rd.y) * BLADE_CELL * inversesqrt(xzLen2);
    ivec2 prevBase = ivec2(999999);

    for (int stepIdx = 0; stepIdx < 36; stepIdx++) {
        if (tCurr >= bestT || tCurr >= lodEnd) break;
        float tNext = min(min(tMax.x, tMax.y), tEnd);
        float tMid = 0.5 * (tCurr + tNext);
        vec2 pm = ro.xz + rd.xz * tMid;
        float cellMidY = grassTerrainHeight(pm);
        float yRayMin = min(ro.y + rd.y * tCurr, ro.y + rd.y * tNext);
        if (yRayMin <= cellMidY + BLADE_MAX_H + 0.14) {
            ivec2 base = ivec2(floor(pm / BLADE_CELL - 0.5));
            for (int oz = 0; oz < 2; oz++) {
                for (int ox = 0; ox < 2; ox++) {
                    ivec2 c = base + ivec2(ox, oz);
                    if (c.x >= prevBase.x && c.x <= prevBase.x + 1 && c.y >= prevBase.y && c.y <= prevBase.y + 1) continue;
                    vec2 cellCenter = (vec2(c) + 0.5) * BLADE_CELL;
                    float cellDist = length(cellCenter - ro.xz);
                    if (cellDist > lodEnd + 0.6) continue;

                    float lodFade = 1.0 - smoothstep(lodStart, lodEnd, cellDist);
                    if (lodFade <= 0.01) continue;

                    float cellY = grassTerrainHeight(cellCenter);
                    float tAtCell = dot(cellCenter - ro.xz, rd.xz) / xzLen2;
                    float yAtCell = ro.y + rd.y * max(tAtCell, 0.0);
                    if (yAtCell - yCellSpan > cellY + BLADE_MAX_H + 0.08) continue;
                    vec3 cellContact = foliageSampleContact(iChannel0, cellCenter, originCell, CONTACT_CELL_SIZE, gridDim);
                    bool nearProbe = length(cellCenter - probeCenter.xz) < PROBE_RADIUS + 1.05;
                    vec2 windXZ = grassWindVector(cellCenter, simTime);
                    int segCount = cellDist < 5.6 ? 2 : 1;

                    for (int b = 0; b < 4; b++) {
                        vec3 h = hash33(vec3(vec2(c), float(b) * 13.7 + 1.1));
                        float bladeKeep = smoothstep(0.0, 0.35, lodFade - 0.42 * float(b) / 4.0);
                        if (bladeKeep <= 0.01) continue;

                        vec2 rootXZ = (vec2(c) + 0.08 + 0.84 * h.xy) * BLADE_CELL;
                        vec3 root = vec3(rootXZ.x, cellY - 0.055, rootXZ.y);
                        float span = mix(0.28, BLADE_MAX_H + 0.03, h.z) * mix(0.60, 1.0, bladeKeep);
                        vec3 contact = cellContact;

                        float yaw = TAU * h.z;
                        vec2 facing = vec2(cos(yaw), sin(yaw));
                        vec2 sideXZ = vec2(-facing.y, facing.x);

                        float bladeFlutter = 0.09 * sin(simTime * 3.8 + yaw * 2.0) * (1.0 - 0.85 * contact.z);
                        vec2 localWind = windXZ * mix(0.75, 1.25, h.x) + facing * bladeFlutter;
                        vec4 pose4 = foliageCombineWindContact(localWind, 0.0, contact.xy, contact.z);
                        if (nearProbe) {
                            float dpRoot = length(rootXZ - probeCenter.xz);
                            float collarWeight = 1.0 - smoothstep(PROBE_RADIUS * 0.8, collarR + 0.35, dpRoot);
                            pose4.w = max(pose4.w, collarWeight * 0.9);
                        }
                        vec2 dispXZ = pose4.xy + facing * (0.24 * span);
                        mat3 frame = foliageWindFrame(vec3(0.0, 1.0, 0.0), vec3(dispXZ.x, 0.0, dispXZ.y));
                        vec2 pose = vec2(length(dispXZ), 0.0);

                        vec3 p0 = root;
                        vec3 p2 = foliageDeformPoint(root + vec3(0.0, span, 0.0), root, frame, span, pose, pose4.w);
                        if (nearProbe) {
                            vec2 pAway = length(rootXZ - probeCenter.xz) > 1e-4
                                       ? normalize(rootXZ - probeCenter.xz) : facing;
                            p2 = pushOutOfProbe(p2, probeCenter, collarR, pAway);
                        }
                        vec3 side = normalize(vec3(sideXZ.x, 0.0, sideXZ.y));
                        float baseW = 0.023 * mix(0.85, 1.22, h.y) * mix(0.55, 1.0, bladeKeep);

                        if (segCount == 1) {
                            vec3 q = intersectBladeQuad(ro, rd, p0, p2, side, baseW, 0.05 * baseW, 0.0, 1.0);
                            if (q.x > 0.0 && q.x < bestT) {
                                bestT = q.x;
                                hit = true;
                                float hFrac = q.z;
                                vec3 restN = normalize(vec3(facing.x * 0.45, 0.82, facing.y * 0.45) + side * (q.y * 0.36));
                                vec3 defN = foliageDeformNormal(root + vec3(0.0, hFrac * span, 0.0),
                                                                restN, root, frame, span, pose, pose4.w);
                                if (dot(defN, rd) > 0.0) defN = normalize(vec3(-defN.x, max(defN.y, 0.35), -defN.z));
                                hitNormal = defN;
                                hitInfo = vec4(bestT, hFrac, contact.z, q.y * 0.5 + 0.5 * h.z);
                                bladeDisp = contact.xy;
                            }
                        } else {
                            vec3 p1 = foliageDeformPoint(root + vec3(0.0, 0.48 * span, 0.0), root, frame, span, pose, pose4.w);
                            if (nearProbe) {
                                vec2 pAway = length(rootXZ - probeCenter.xz) > 1e-4
                                           ? normalize(rootXZ - probeCenter.xz) : facing;
                                p1 = pushOutOfProbe(p1, probeCenter, collarR, pAway);
                            }
                            for (int seg = 0; seg < 2; seg++) {
                                vec3 A = (seg == 0) ? p0 : p1;
                                vec3 B = (seg == 0) ? p1 : p2;
                                float wA = (seg == 0) ? baseW : 0.62 * baseW;
                                float wB = (seg == 0) ? 0.62 * baseW : 0.05 * baseW;
                                float vMin = (seg == 0) ? 0.0 : -0.04;
                                float vMax = (seg == 0) ? 1.04 : 1.0;
                                vec3 q = intersectBladeQuad(ro, rd, A, B, side, wA, wB, vMin, vMax);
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

float traceGround(vec3 ro, vec3 rd, float tMax) {
    float t = 0.02;
    if (ro.y > TERRAIN_MAX_Y + 0.02) {
        if (rd.y >= 0.0) return -1.0;
        t = max(t, (TERRAIN_MAX_Y - ro.y) / rd.y);
    }
    if (t > tMax) return -1.0;
    float prevT = t;
    for (int i = 0; i < 42; i++) {
        float dt = clamp(0.18 + 0.055 * t, 0.18, 2.2);
        t += dt;
        if (t > tMax) break;
        float h = (ro.y + rd.y * t) - grassTerrainHeight(ro.xz + rd.xz * t);
        if (h <= 0.0) {
            float lo = prevT, hi = t;
            for (int j = 0; j < 5; j++) {
                float mid = 0.5 * (lo + hi);
                float hm = (ro.y + rd.y * mid) - grassTerrainHeight(ro.xz + rd.xz * mid);
                if (hm > 0.0) lo = mid; else hi = mid;
            }
            return 0.5 * (lo + hi);
        }
        prevT = t;
    }
    return -1.0;
}

vec3 shadeSky(vec3 rd, vec3 sunDir) {
    float up = clamp(rd.y, 0.0, 1.0);
    vec3 sky = mix(vec3(0.58, 0.71, 0.83), vec3(0.14, 0.30, 0.58), pow(up, 0.55));
    sky += vec3(0.45, 0.34, 0.22) * pow(1.0 - up, 5.0);
    float sunCos = max(dot(rd, sunDir), 0.0);
    sky += vec3(1.6, 1.15, 0.72) * pow(sunCos, 64.0) * 0.45;
    sky += vec3(4.5, 3.6, 2.4) * smoothstep(0.9992, 0.99985, sunCos);
    return sky;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 size = textureSize(iChannel0, 0);
    ivec2 gridDim = min(max(size - ivec2(0, 1), ivec2(1)), ivec2(CONTACT_RES));
    vec4 meta0 = texelFetch(iChannel0, ivec2(0, gridDim.y), 0);
    vec4 meta1 = texelFetch(iChannel0, ivec2(1, gridDim.y), 0);
    ivec2 originCell = ivec2(floor(meta0.xy + 0.5));
    float simTime = meta1.z;

    vec2 probeXZ = grassProbeXZ(simTime);
    vec3 probeCenter = vec3(probeXZ.x, grassTerrainHeight(probeXZ) + PROBE_RADIUS * 0.88, probeXZ.y);

    vec2 anchorXZ = mix(vec2(0.0, 7.6), probeXZ, step(0.5, PROBE_MODE));
    vec3 ta = vec3(anchorXZ.x, grassTerrainHeight(anchorXZ) + 0.25, anchorXZ.y);
    float cp = cos(clamp(CAM_PITCH, 0.04, 1.1));
    float sp = sin(clamp(CAM_PITCH, 0.04, 1.1));
    vec3 camOffset = vec3(sin(CAM_YAW) * cp, sp, -cos(CAM_YAW) * cp) * clamp(CAM_DIST, 1.5, 25.0);
    vec3 ro = ta + camOffset;
    float minCamY = grassTerrainHeight(ro.xz) + 0.55;
    if (ro.y < minCamY) ro.y = minCamY;

    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 rd = cameraRay(cam, uv, 1.75);

    vec3 sunDir = normalize(vec3(
        cos(SUN_ELEVATION) * sin(SUN_AZIMUTH),
        sin(SUN_ELEVATION),
        cos(SUN_ELEVATION) * cos(SUN_AZIMUTH)
    ));
    vec3 sunColor = vec3(2.85, 2.38, 1.82);
    vec3 skyFill = vec3(0.42, 0.58, 0.78);

    float lodStart = max(LOD_BOUNDARY - 2.4, 0.5);
    float lodEnd = max(LOD_BOUNDARY + 2.4, lodStart + 1.0);

    vec2 hitProbe = iSphere(ro, rd, probeCenter, PROBE_RADIUS);
    float tGround = traceGround(ro, rd, 85.0);

    if (tGround < 0.0 && hitProbe.x < 0.0) {
        vec3 sky = shadeSky(rd, sunDir);
#if DEBUG_MODE == 2
        sky = debugNormal(vec3(0.0, 1.0, 0.0));
#elif DEBUG_MODE == 3 || DEBUG_MODE == 5 || DEBUG_MODE == 6
        sky = vec3(0.04, 0.05, 0.07);
#endif
        fragColor = vec4(linearToSrgb(tonemapAgX(sky)), 1.0);
        return;
    }

    float maxSurfaceT = tGround > 0.0 ? tGround : 85.0;
    if (hitProbe.x > 0.0 && hitProbe.x < maxSurfaceT) maxSurfaceT = hitProbe.x;

    float tSlabEnter = 0.02;
    if (ro.y > TERRAIN_MAX_Y + BLADE_MAX_H) {
        tSlabEnter = rd.y < -1e-4 ? max(0.02, (TERRAIN_MAX_Y + BLADE_MAX_H - ro.y) / rd.y) : 1e9;
    }
    vec4 bladeHit;
    vec3 bladeNormal;
    vec2 bladeDisp;
    bool hitBlade = false;
    if (tSlabEnter < min(maxSurfaceT, lodEnd)) {
        hitBlade = traceNearBlades(ro, rd, tSlabEnter, min(maxSurfaceT, lodEnd), simTime,
                                   originCell, gridDim, lodStart, lodEnd, probeCenter,
                                   bladeHit, bladeNormal, bladeDisp);
    }

    vec3 col = vec3(0.0);
    vec3 outNormal = vec3(0.0, 1.0, 0.0);
    vec3 outKey = vec3(0.0), outFill = vec3(0.0);
    float outAO = 1.0;
    float nearMask = 0.0, coverMask = 0.0, contactVis = 0.0;
    vec3 contactDiag = vec3(0.5, 0.5, 0.0);

    if (hitProbe.x > 0.0 && (!hitBlade || hitProbe.x < bladeHit.x) && (tGround < 0.0 || hitProbe.x < tGround)) {
        vec3 p = ro + rd * hitProbe.x;
        vec3 n = normalize(p - probeCenter);
        // Subtle brushed bronze/stone sphere grain + basal collar occlusion near grass
        float grain = fbm(vec2(atan(n.z, n.x) * 4.5, n.y * 10.0), 3);
        vec3 nBrush = normalize(n + vec3(0.0, 0.04 * (grain - 0.5), 0.0));
        outNormal = nBrush;
        float NoL = max(dot(nBrush, sunDir), 0.0);
        float grassCollarAO = mix(0.55, 1.0, smoothstep(-0.85, 0.10, n.y));
        vec3 albedo = mix(vec3(0.36, 0.29, 0.21), vec3(0.54, 0.41, 0.25), 0.5 + 0.5 * grain);
        vec3 spec = specularGGX(nBrush, -rd, sunDir, mix(0.34, 0.24, 0.5 + 0.5 * grain), vec3(0.75, 0.60, 0.38));
        vec3 key = (albedo * NoL + spec) * sunColor * grassCollarAO;
        vec3 fill = albedo * hemisphereLight(nBrush, skyFill, vec3(0.08, 0.13, 0.04)) * 0.78 * grassCollarAO;
        col = key + fill;
        outKey = key; outFill = fill; outAO = grassCollarAO;
    } else {
        vec3 groundCol = shadeSky(rd, sunDir);
        vec3 nCover = vec3(0.0, 1.0, 0.0);
        vec3 keyG = groundCol;
        vec3 fillG = vec3(0.0);
        float coverAO = 1.0;

        if (tGround > 0.0) {
            vec3 pg = ro + rd * tGround;
            vec3 nGround = grassTerrainNormal(pg.xz);
            vec3 contactG = foliageSampleContact(iChannel0, pg.xz, originCell, CONTACT_CELL_SIZE, gridDim);
            vec2 windG = grassWindVector(pg.xz, simTime);
            vec4 poseG = foliageCombineWindContact(windG, 0.0, contactG.xy, contactG.z);

            float footprint = (2.0 * tGround / (iResolution.y * 1.75)) / max(abs(dot(nGround, rd)), 0.06);
            float tuftNoise = fbmLod(pg.xz * 3.2, 3, footprint * 3.2);
            // World-anchored anisotropic turf streaks (no rotating-frame UV swirls) + dry thatch flecks
            vec2 strandDir = length(poseG.xy) > 1e-4 ? normalize(poseG.xy) : normalize(vec2(0.86, 0.51));
            vec2 strandPerp = vec2(-strandDir.y, strandDir.x);
            vec2 turfUV = mat2(0.86, -0.51, 0.51, 0.86) * (pg.xz - poseG.xy * 0.45) * vec2(18.0, 6.5);
            float fineTurf = fbmLod(turfUV, 3, footprint * 14.0);
            float microClump = fbmLod(turfUV * 1.8 + vec2(3.7, 1.9), 2, footprint * 26.0);
            float thatch = smoothstep(0.28, 0.72, fbmLod(pg.xz * 8.5 + vec2(5.1, 2.3), 2, footprint * 8.5));
            float lodBlend = smoothstep(lodStart, lodEnd, tGround);

            // Basal turf pocket AO & probe contact shadow collar on ground
            float pocketAO = mix(0.64, 1.04, smoothstep(-0.45, 0.45, fineTurf));
            float probeCollarAO = 1.0 - 0.58 * exp(-3.5 * max(length(pg.xz - probeCenter.xz) - PROBE_RADIUS * 0.65, 0.0));

            vec3 turfNormal = normalize(nGround + vec3(strandPerp.x, 0.0, strandPerp.y) * (0.28 * microClump)
                                                + vec3(strandDir.x, 0.0, strandDir.y) * (0.14 * fineTurf));
            nCover = foliageCoverNormal(turfNormal, poseG.xy, contactG.z, 2.75);
            coverAO = foliageCoverAO(contactG.z, 0.38) * pocketAO * probeCollarAO * mix(0.76, 0.85, lodBlend);
            float probeShaG = sphereShadow(pg, sunDir, probeCenter, PROBE_RADIUS);

            vec3 lushCover = mix(vec3(0.056, 0.130, 0.030), vec3(0.145, 0.222, 0.052), 0.5 + 0.5 * tuftNoise);
            lushCover = mix(lushCover, vec3(0.155, 0.165, 0.052), 0.28 * thatch);
            vec3 crushedSoil = vec3(0.095, 0.102, 0.034);
            vec3 coverAlbedo = mix(lushCover, crushedSoil, 0.48 * contactG.z);

            float sheenAlign = max(dot(normalize(vec3(strandDir.x, 0.22, strandDir.y)), sunDir), 0.0);
            float grazingSheen = pow(max(1.0 - max(dot(nCover, -rd), 0.0), 0.0), 2.1);
            float rimWake = smoothstep(0.06, 0.42, length(contactG.xy)) * (1.0 - 0.45 * contactG.z);
            float wrapNoL = wrapDiffuse(nCover, sunDir, 0.36);

            keyG = coverAlbedo * sunColor * (wrapNoL + (0.30 + 0.34 * rimWake) * sheenAlign * grazingSheen) * probeShaG * coverAO;
            fillG = coverAlbedo * hemisphereLight(nCover, skyFill, vec3(0.05, 0.07, 0.02)) * coverAO * 0.88;
            groundCol = keyG + fillG;

            outNormal = nCover;
            outKey = keyG; outFill = fillG; outAO = coverAO;
            coverMask = lodBlend;
            contactVis = contactG.z;
            contactDiag = vec3(clamp(0.5 + 0.5 * contactG.xy / CONTACT_MAX_DISP, 0.0, 1.0), contactG.z);
        }

        if (hitBlade) {
            vec3 pb = ro + rd * bladeHit.x;
            float hFrac = bladeHit.y;
            float cWeight = bladeHit.z;
            float seed = bladeHit.w;
            float bladeLOD = smoothstep(lodStart, lodEnd, bladeHit.x);

            float probeShaB = sphereShadow(pb, sunDir, probeCenter, PROBE_RADIUS);
            // Smooth basal root shading without dark-notch discontinuity against understory
            float rootShadow = mix(0.46, 1.04, pow(hFrac, 0.55));
            float bladeAO = rootShadow * mix(1.0, 0.42, cWeight);

            vec3 rootCol = vec3(0.058, 0.128, 0.030);
            vec3 tipCol = mix(vec3(0.142, 0.226, 0.050), vec3(0.218, 0.260, 0.062), fract(seed * 2.0));
            vec3 bladeAlbedo = mix(rootCol, tipCol, hFrac);
            bladeAlbedo = mix(bladeAlbedo, vec3(0.098, 0.105, 0.034), 0.42 * cWeight);

            float wrapB = wrapDiffuse(bladeNormal, sunDir, 0.55);
            float trans = translucency(bladeNormal, -rd, sunDir, 0.38, 2.4, 0.20) * mix(0.45, 1.0, hFrac);
            vec3 keyB = bladeAlbedo * sunColor * (wrapB + 0.72 * trans) * probeShaB * bladeAO;
            vec3 fillB = bladeAlbedo * hemisphereLight(bladeNormal, skyFill, vec3(0.06, 0.08, 0.025)) * bladeAO * 0.90;
            vec3 bladeCol = keyB + fillB;

            col = mix(bladeCol, groundCol, bladeLOD);
            outNormal = normalize(mix(bladeNormal, nCover, bladeLOD));
            outKey = mix(keyB, keyG, bladeLOD);
            outFill = mix(fillB, fillG, bladeLOD);
            outAO = mix(bladeAO, coverAO, bladeLOD);
            nearMask = 1.0 - bladeLOD;
            coverMask = bladeLOD;
            contactVis = mix(cWeight, contactVis, bladeLOD);
            contactDiag = mix(vec3(clamp(0.5 + 0.5 * bladeDisp / CONTACT_MAX_DISP, 0.0, 1.0), cWeight),
                              contactDiag, bladeLOD);
        } else {
            col = groundCol;
        }

        float fogT = 1.0 - exp(-0.012 * max(maxSurfaceT - 4.0, 0.0));
        vec3 fogSky = shadeSky(normalize(vec3(rd.x, max(rd.y, 0.02), rd.z)), sunDir);
        col = mix(col, fogSky, clamp(fogT, 0.0, 0.85));
    }

#if DEBUG_MODE == 2
    col = debugNormal(outNormal);
    fragColor = vec4(col, 1.0);
    return;
#elif DEBUG_MODE == 3
    fragColor = vec4(nearMask, coverMask, contactVis, 1.0);
    return;
#elif DEBUG_MODE == 5
    fragColor = vec4(contactDiag, 1.0);
    return;
#elif DEBUG_MODE == 6
    fragColor = vec4(luminance(outKey), luminance(outFill), outAO, 1.0);
    return;
#endif

    fragColor = vec4(linearToSrgb(tonemapAgX(col * 1.15)) + ditherTPDF(fragCoord, iFrame), 1.0);
}
