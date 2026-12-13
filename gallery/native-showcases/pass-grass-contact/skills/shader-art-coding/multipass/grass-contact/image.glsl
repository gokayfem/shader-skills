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
    // Dual basis for an oblique ribbon. side is unit length.
    vec3 along = ab - side * dot(ab, side);
    float v = dot(rel, along) / max(dot(along, along), 1e-10);
    if (v < vMin || v > vMax) return vec3(-1.0);
    float vc = clamp(v, 0.0, 1.0);
    float u = dot(rel - v * ab, side);
    float hw = mix(wA, wB, vc);
    if (abs(u) > hw) return vec3(-1.0);
    return vec3(t, u / max(hw, 1e-5), vc);
}

// Trace curved grass blades inside 2D DDA cells over [tStart, tEnd].
bool traceNearBlades(vec3 ro, vec3 rd, float tStart, float tEnd, float simTime,
                     ivec2 originCell, ivec2 gridDim, float lodStart, float lodEnd, vec3 probeCenter,
                     out vec4 hitInfo, out vec3 hitNormal, out vec2 bladeDisp, out float vein) {
    hitInfo = vec4(1e9, 0.0, 0.0, 0.0);
    hitNormal = vec3(0.0, 1.0, 0.0);
    bladeDisp = vec2(0.0);
    vein = 0.0;
    if (tEnd <= tStart) return false;

    vec2 pStart = ro.xz + rd.xz * tStart;
    vec2 rDir = rd.xz;
    vec2 invDir = vec2(abs(rDir.x) > 1e-6 ? 1.0 / rDir.x : 1e6,
                       abs(rDir.y) > 1e-6 ? 1.0 / rDir.y : 1e6);
    ivec2 stepDir = ivec2(rDir.x >= 0.0 ? 1 : -1, rDir.y >= 0.0 ? 1 : -1);
    ivec2 cell = ivec2(floor(pStart / BLADE_CELL));

    vec2 nextBoundary = (vec2(cell) + vec2(stepDir.x > 0 ? 1.0 : 0.0, stepDir.y > 0 ? 1.0 : 0.0)) * BLADE_CELL;
    vec2 tMax = tStart + (nextBoundary - pStart) * invDir;
    if (abs(rDir.x)<1e-6) tMax.x = 1e9;
    if (abs(rDir.y)<1e-6) tMax.y = 1e9;
    vec2 tDelta = abs(invDir) * BLADE_CELL;

    float bestT = tEnd;
    bool hit = false;
    float tCurr = tStart;
    float collarR = PROBE_RADIUS + 0.10;
    float xzLen2 = max(dot(rd.xz, rd.xz), 1e-6);
    vec2 across = vec2(-rd.z,rd.x)*inversesqrt(xzLen2);
    float yCellSpan = abs(rd.y) * 1.55 * BLADE_CELL * inversesqrt(xzLen2);
    // Deduplicate overlapping 3x3 neighborhoods. This includes roots in the
    // next cell even when a bowed tip crosses the current cell boundary.
    ivec2 prevBase = ivec2(999999);

    for (int stepIdx = 0; stepIdx < 72; stepIdx++) {
        if (tCurr >= bestT || tCurr >= lodEnd) break;
        float tNext = min(min(tMax.x, tMax.y), tEnd);
        float tMid = 0.5 * (tCurr + tNext);
        vec2 pm = ro.xz + rd.xz * tMid;
        float cellMidY = grassTerrainHeight(pm);
        float yRayMin = min(ro.y + rd.y * tCurr, ro.y + rd.y * tNext);
        if (yRayMin <= cellMidY + BLADE_MAX_H + 0.14) {
            ivec2 base = cell - ivec2(1);
            for (int oz = 0; oz < 3; oz++) {
                for (int ox = 0; ox < 3; ox++) {
                    ivec2 c = base + ivec2(ox, oz);
                    if (c.x >= prevBase.x && c.x <= prevBase.x + 2 && c.y >= prevBase.y && c.y <= prevBase.y + 2) continue;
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
                    float cellOffset = dot(cellCenter-ro.xz,across);
                    vec2 windXZ = grassWindVector(cellCenter, simTime);
                    float reach = .31 + 1.25*length(windXZ) + length(cellContact.xy);
                    if (!nearProbe && abs(cellOffset) > .30+reach) continue;
                    int segCount = cellDist < 5.6 ? 3 : (cellDist < 8.0 ? 2 : 1);

                    for (int b = 0; b < 28; b++) {
                        vec3 h = hash33(vec3(vec2(c), float(b) * 13.7 + 1.1));
                        float bladeKeep = smoothstep(0.0, 0.35, lodFade - 0.42 * float(b) / 28.0);
                        if (bladeKeep <= 0.01) continue;

                        vec2 rootXZ = (vec2(c) + 0.08 + 0.84 * h.xy) * BLADE_CELL;
                        vec3 root = vec3(rootXZ.x, cellY - 0.055, rootXZ.y);
                        float span = mix(0.17, BLADE_MAX_H + 0.03, h.z*(.35+.65*h.z)) * mix(0.60, 1.0, bladeKeep);
                        vec3 contact = cellContact;
                        if (nearProbe || contact.z > .001)
                            contact = foliageSampleContact(iChannel0, rootXZ, originCell, CONTACT_CELL_SIZE, gridDim);

                        float yaw = TAU * fract(h.z * 7.3 + h.y);
                        vec2 facing = vec2(cos(yaw), sin(yaw));
                        vec2 sideXZ = vec2(-facing.y, facing.x);

                        float bladeFlutter = 0.037 * sin(simTime * 3.8 + yaw * 2.0) * (1.0 - 0.85 * contact.z);
                        vec2 localWind = windXZ * mix(0.75, 1.25, h.x) + facing * bladeFlutter;
                        vec4 pose4 = foliageCombineWindContact(localWind, 0.0, contact.xy, contact.z);
                        if (nearProbe) {
                            float dpRoot = length(rootXZ - probeCenter.xz);
                            float collarWeight = 1.0 - smoothstep(PROBE_RADIUS * 0.8, collarR + 0.35, dpRoot);
                            pose4.w = max(pose4.w, collarWeight * 0.9);
                        }
                        vec2 dispXZ = pose4.xy + facing * ((0.31+.18*h.x) * span);
                        float rootOffset = dot(rootXZ-ro.xz,across);
                        float tipOffset = rootOffset+dot(dispXZ,across);
                        if (!nearProbe && min(abs(rootOffset),abs(tipOffset)) > .08 && rootOffset*tipOffset > 0.) continue;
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
                        float baseW = 0.018 * mix(0.85, 1.22, h.y) * mix(0.55, 1.0, bladeKeep);

                        // Follow the original contact deformation with a bowed leaf.
                        // Reuse the preceding endpoint so adjacent ribbons share an edge.
                        vec3 A = p0;
                        float wA = baseW;
                        for(int seg=0; seg<3; ++seg) {
                            if(seg>=segCount) break;
                            float u = float(seg+1)/float(segCount);
                            vec3 B = p2;
                            if(seg+1<segCount) {
                                B = foliageDeformPoint(root+vec3(0.,u*span,0.),root,frame,span,pose,pose4.w);
                                B.xz -= facing*(.40*u*(1.-u)*span*(1.-contact.z));
                                if(nearProbe) {
                                    vec2 offset = rootXZ-probeCenter.xz;
                                    B = pushOutOfProbe(B,probeCenter,collarR,length(offset)>.0001 ? normalize(offset) : facing);
                                }
                            }
                            float wB = baseW*(1.-.98*u*u);
                            vec3 q = intersectBladeQuad(ro,rd,A,B,side,wA,wB,0.,1.);
                            if(q.x>0. && q.x<bestT && q.x>=tStart) {
                                bestT = q.x;
                                hit = true;
                                float hFrac = (float(seg)+q.z)/float(segCount);
                                vec3 restN = normalize(vec3(facing.x*.45,.82,facing.y*.45)+side*(q.y*.36));
                                vec3 defN = foliageDeformNormal(root+vec3(0.,hFrac*span,0.),restN,root,frame,span,pose,pose4.w);
                                if(dot(defN,rd)>0.) defN = normalize(vec3(-defN.x,max(defN.y,.35),-defN.z));
                                hitNormal = defN;
                                hitInfo = vec4(bestT,hFrac,contact.z,fract(h.x*7.5+h.y));
                                vein = q.y;
                                bladeDisp = contact.xy;
                            }
                            A = B;
                            wA = wB;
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
    float up = clamp(rd.y,0.,1.);
    float sun = clamp(dot(rd,sunDir),0.,1.);
    float glow = pow(sun,8.);
    vec3 amber = vec3(1.,.57,.19);
    vec3 sky = mix(vec3(.94,.81,.61),vec3(.15,.39,.61),smoothstep(.0,.68,up));
    sky += amber*(3.5*glow + 9.*pow(sun,80.) + 24.*smoothstep(.9995,.99995,sun));
    for(int i=0;i<2;i++){
        vec2 q = rd.xz*(4.+float(i)*2.)+float(i)*5.;
        // Periodic angular bins prevent a seam at the back of the sky.
        float az = atan(rd.x,rd.z+1e-7)/TAU+.5;
        float bins = 324.+float(i)*146.;
        float tree = 0.;
        for(int k=-1;k<=1;k++) {
            float id = floor(az*bins)+float(k);
            vec2 shape = hash22(vec2(mod(id,bins),float(i)));
            float dx = abs(az*bins-id-.2-.6*shape.x);
            float branch = valueNoise(vec2(mod(id,bins)+abs(dx)*3.,rd.y*380.));
            tree = max(tree,(.010+.071*shape.y*shape.y)*max(0.,1.-dx*(.73+.87*branch)));
        }
        float line = .088-.060*float(i)+.135*fbm(q,4)+tree;
        vec3 hill = mix(vec3(.25,.36,.37),vec3(.045,.12,.103),float(i));
        hill += amber*(.16+2.2*glow)*(1.-.43*float(i));
        sky = mix(sky,hill,1.-smoothstep(line-.013,line+.013,rd.y));
    }
    return sky + vec3(1.,.59,.24)*(.12+glow)*exp(-9.*abs(rd.y));

}

void meadowSample(out vec4 fragColor, vec2 fragCoord, vec2 lens) {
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

    vec3 focalPoint = ro + rd * (length(ro-ta) / max(.1,dot(rd,cam[2])));
    ro += cam[0]*lens.x + cam[1]*lens.y;
    rd = normalize(focalPoint-ro);
    vec3 sunDir = normalize(vec3(
        cos(SUN_ELEVATION) * sin(SUN_AZIMUTH),
        sin(SUN_ELEVATION),
        cos(SUN_ELEVATION) * cos(SUN_AZIMUTH)
    ));
    vec3 sunColor = vec3(4.9,3.45,1.56);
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
        fragColor = vec4(tonemapAgX(sky), 1.0);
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
    float vein;
    bool hitBlade = false;
    if (tSlabEnter < min(maxSurfaceT, lodEnd)) {
        hitBlade = traceNearBlades(ro, rd, tSlabEnter, min(maxSurfaceT, lodEnd), simTime,
                                   originCell, gridDim, lodStart, lodEnd, probeCenter,
                                   bladeHit, bladeNormal, bladeDisp, vein);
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
        // Lathed bronze. Meridional scoring rotates with the probe about the
        // rolling axis. Environment uses a rough local canopy and distant sky.
        float phase = TAU*mod(simTime,7.)/7.;
        vec2 path = normalize(vec2(3.2*cos(phase),5.5*sin(phase)));
        float rotation = 10.*phase-1.25*sin(2.*phase);
        vec3 axis = vec3(path.x*sin(rotation),cos(rotation),path.y*sin(rotation));
        if(PROBE_MODE>.5) axis = normalize(vec3(.4,.89,.21));
        float h = dot(n,axis);
        float grain = valueNoise(n*80.0) - .5;
        float score = sin(h*319.0+grain*.55)*smoothstep(35.,105.,iResolution.y*PROBE_RADIUS/hitProbe.x);
        float cut = abs(abs(h)-.39);
        float groove = 1.-smoothstep(.005,.017,cut);
        groove += .57*(1.-smoothstep(.002,.008,abs(cut-.039)));
        float patina = smoothstep(.37,.71,valueNoise(n*6.)+.18*grain);
        vec3 m = normalize(n + (axis-n*h)*(.004*score+.012*grain+.045*groove*sign(h)));
        vec3 r = reflect(rd,m);
        float grassCollarAO = .12+.88*smoothstep(-.81,.24,n.y);
        float trees = fbm(r.xz*4.,4);
        float line = smoothstep(-.23,.20,r.y-.16*trees);
        float glitter = .54+.42*fbm(6.*r.xz+.67*probeXZ,4);
        vec3 field = mix(vec3(.021,.035,.016),vec3(.29,.39,.076),pow(max(glitter,0.),3.0));
        vec3 env = mix(field,shadeSky(r,sunDir)*1.21,line);
        // Broad anisotropic highlight from grass just below the horizon.
        env += vec3(.32,.21,.05)*exp(-28.*r.y*r.y)*(.33+.67*glitter);
        vec3 bronze = mix(vec3(.96,.445,.095),vec3(.38,.099,.016),patina*.42);
        bronze *= (1.+.07*score+.26*grain)*(1.-.75*groove);
        vec3 F = mix(bronze,vec3(1),pow(1.-clamp(dot(-rd,m),0.,1.),5.));
        vec3 key = specularGGX(m,-rd,sunDir,.24+.1*patina,bronze)*sunColor*max(dot(m,sunDir),0.);
        vec3 fill = env*F*grassCollarAO;
        outNormal=m;
        col = key + fill;
        outKey = key; outFill = fill; outAO = grassCollarAO;
    } else {
        vec3 groundCol = tGround>0. ? vec3(0.) : shadeSky(rd, sunDir);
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
            coverAO = foliageCoverAO(contactG.z, 0.38) * pocketAO * probeCollarAO * mix(0.18, 0.85, lodBlend);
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
            // Short broken fibres under the taller ribbons, aligned with
            // the pressed grass and band-limited with the ground footprint.
            vec2 fibreUV = turfUV * vec2(1.8,1.6);
            float fibre = fbmLod(fibreUV,3,footprint*24.);
            vec3 litter = mix(vec3(.018,.034,.007),vec3(.126,.119,.032),
                              smoothstep(-.23,.53,fibre+.18*thatch));
            fillG += litter*(1.-lodBlend)*(.14+.18*contactG.z)*probeCollarAO*(.36+.64*probeShaG);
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
            float exposure = smoothstep(.01,.43,pb.y-grassTerrainHeight(pb.xz));
            float bladeAO = (.06 + .94*exposure)*mix(1.,.54,cWeight);
            float canopy = valueNoise(pb.xz*3.7+sunDir.xz*pb.y);
            bladeAO *= .51+.61*smoothstep(.23,.89,canopy+.33*exposure);
            float patchHue = valueNoise(pb.xz*1.67);
            // Broken sunlight across the canopy, coherent along the shadow ray.
            float glade = valueNoise((pb.xz-sunDir.xz*pb.y/max(sunDir.y,.06))*.84);
            float light = .42+.86*smoothstep(.22,.74,glade);
            float straw = smoothstep(.81,1.15,seed+.37*patchHue);
            vec3 root = vec3(.01,.076,.037);
            vec3 tip = mix(vec3(.021,.27,.13),vec3(.285,.505,.043),patchHue);
            tip = mix(tip,vec3(.73,.47,.13),straw);
            vec3 albedo = mix(root,tip,hFrac)*(.63+.65*seed);
            float edge = smoothstep(.71,.99,abs(vein));
            float ridge = exp(-70.*vein*vein);
            albedo *= .85+.42*edge+.24*ridge+.14*vein;
            float direct = wrapDiffuse(bladeNormal,sunDir,.42);
            float through = pow(max(dot(rd,sunDir),0.),3.);
            vec3 keyB = albedo * sunColor * (direct + (.12+through)*hFrac) * probeShaB * bladeAO * light;
            vec3 fillB = albedo * vec3(.4,.62,.72) * (.39+.56*exposure);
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

        float dist = hitBlade ? bladeHit.x : maxSurfaceT;
        float fogT = 1.0-exp(-.056*max(dist-3.3,0.));
        fogT = mix(fogT,1.,smoothstep(20.,58.,dist));
        vec3 fogSky = fogT>0. ? shadeSky(rd, sunDir) : vec3(0.);
        col = mix(col, fogSky, clamp(fogT, 0.0, 1.0));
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

    fragColor = vec4(tonemapAgX(col * 1.25), 1.0);
}

// Stationary subpixel and aperture samples. All diagnostics use the pinhole ray.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
#if DEBUG_MODE == 0
    vec3 sum = vec3(0.);
    const int samples = 4; // Reduce to 1 for preview on slower hardware.
    for(int j=0;j<samples;j++) {
        float theta = float(j)*2.399963;
        vec2 disk = vec2(cos(theta),sin(theta))*sqrt((float(j)+.5)/float(samples))*step(1.5,float(samples));
        vec4 c;
        meadowSample(c,fragCoord+.57*disk,.005*vec2(-disk.y,disk.x));
        sum += c.rgb;
    }
    fragColor = vec4(linearToSrgb(sum/float(samples))+ditherTPDF(fragCoord,iFrame),1.);
#else
    meadowSample(fragColor,fragCoord,vec2(0.));
#endif
}
