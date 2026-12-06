// Shared scene, wind deformation, slate bank, water reflection, and camera uniforms for temporal-slate-reed.
#define FEAT_SKY   0.0
#define FEAT_SLATE 1.0
#define FEAT_WATER 2.0
#define FEAT_REED  3.0

const float WIND_STRENGTH = 0.85;
const float RIPPLE_AMP = 0.22;
const float HISTORY_BLEND = 0.1;

#ifdef VIEWER_HOST
uniform vec3 uCamPos;
uniform vec3 uCamTarget;
uniform mat3 uCamMat;
uniform float uCamFocal;
uniform vec3 uPrevCamPos;
uniform vec3 uPrevCamTarget;
uniform mat3 uPrevCamMat;
uniform float uPrevCamFocal;
uniform float uCut;
uniform float uWindActive;
uniform float uAnimTime;
uniform float uPrevAnimTime;
uniform float uTimeDelta;
uniform int uFrameSeed;
uniform int uPathId;
#endif

struct TemporalCam {
    vec3 ro;
    mat3 mat;
    float focal;
    vec3 prevRo;
    mat3 prevMat;
    float prevFocal;
    float cut;
    float animTime;
    float prevAnimTime;
    int frameSeed;
};

TemporalCam getTemporalCam() {
    TemporalCam tc;
#ifdef VIEWER_HOST
    tc.ro = uCamPos;
    tc.mat = uCamMat;
    tc.focal = uCamFocal;
    tc.prevRo = uPrevCamPos;
    tc.prevMat = uPrevCamMat;
    tc.prevFocal = uPrevCamFocal;
    tc.cut = uCut;
    tc.animTime = uAnimTime;
    tc.prevAnimTime = uPrevAnimTime;
    tc.frameSeed = uFrameSeed;
#else
    float dt = 1.0 / 60.0;
    float t0 = iTime;
    float tp = max(iTime - dt, 0.0);
    vec3 ta = vec3(0.0, 0.24, -0.4);
    tc.ro = vec3(0.75 * sin(t0 * 0.9), 0.72, 3.4);
    tc.prevRo = vec3(0.75 * sin(tp * 0.9), 0.72, 3.4);
    tc.mat = cameraMatrix(tc.ro, ta, 0.0);
    tc.prevMat = cameraMatrix(tc.prevRo, ta, 0.0);
    tc.focal = fovToFocal(44.0);
    tc.prevFocal = tc.focal;
    tc.cut = (iFrame == 0) ? 1.0 : 0.0;
    tc.animTime = t0;
    tc.prevAnimTime = tp;
    tc.frameSeed = iFrame;
#endif
    return tc;
}

// Shared deterministic per-frame subpixel TAA jitter so buffer-a and buffer-b trace identical primary rays.
vec2 temporalFrameJitter(int frameIdx) {
    return aaOffset(max(frameIdx, 0) % 8) * 0.25;
}

// ---- Slate bank heightfield (world y) ----
float slateHeight(vec2 xz) {
    // Bank rises on left and behind the water channel with angular cleaved slate strata.
    float shoreCurve = -0.78 + 0.28 * sin(xz.y * 0.58 - 0.35) + 0.10 * cos(xz.y * 1.35);
    float channel = smoothstep(shoreCurve - 0.55, shoreCurve + 0.75, xz.x);
    float farShore = 1.0 - smoothstep(-2.4, -0.55, xz.y - 0.20 * cos(xz.x * 0.85));
    float leftRise = 1.0 - smoothstep(-1.7, -0.30, xz.x);
    float baseSlope = mix(0.68, -0.24, channel) + 0.94 * farShore + 0.56 * leftRise;

    // Cleaved slate strata: tilted planar slabs with beveled terrace steps (smoothly differentiable)
    vec2 slabUv = mat2(0.92, -0.39, 0.39, 0.92) * xz;
    float tilt = 0.08 * slabUv.x + 0.45 * fbm(slabUv * 0.85 + vec2(2.3, -1.4), 3);
    float tier = tilt * 4.2;
    float tierIdx = floor(tier);
    float tierFrac = tier - tierIdx;
    // Smooth-beveled terrace step (avoids infinite slope while keeping crisp slate slab edges)
    float bevel = smoothstep(0.06, 0.32, tierFrac);
    float cleaved = (tierIdx + bevel) / 4.2;
    float grain = fbm(slabUv * vec2(2.6, 8.5) + vec2(0.0, tierIdx * 1.7), 3) - 0.5;
    float h = baseSlope + 0.22 * cleaved + 0.025 * grain - 0.14;
    // Foreground left shoulder rises smoothly into the bank without leaving a rear trough
    h += 0.14 * smoothstep(1.2, 2.7, xz.y) * leftRise;
    return h;
}

vec3 slateNormal(vec2 xz, float dist) {
    float e = max(0.008, 0.0022 * dist);
    float hx = slateHeight(xz + vec2(e, 0.0)) - slateHeight(xz - vec2(e, 0.0));
    float hz = slateHeight(xz + vec2(0.0, e)) - slateHeight(xz - vec2(0.0, e));
    return normalize(vec3(-hx, 2.0 * e, -hz));
}

// ---- Water ripples ----
vec3 waterNormal(vec2 xz, float animT, out float curvature) {
    float a = RIPPLE_AMP * 0.011;
    float p1 = dot(xz, vec2(3.1, 2.2)) - animT * 1.6;
    float p2 = dot(xz, vec2(-2.3, 4.1)) + animT * 1.3;
    float p3 = dot(xz, vec2(5.2, -2.8)) - animT * 1.9;
    float dx = a * (3.1 * cos(p1) - 2.3 * cos(p2) * 0.65 + 5.2 * cos(p3) * 0.30);
    float dz = a * (2.2 * cos(p1) + 4.1 * cos(p2) * 0.65 - 2.8 * cos(p3) * 0.30);
    curvature = RIPPLE_AMP * 0.032;
    return normalize(vec3(-dx, 1.0, -dz));
}

// ---- Wind-animated reeds (8 clustered stalks with natural arch and tapered plumes) ----
void reedSpecs(int id, out vec3 root, out float height, out float baseRad, out float phase) {
    vec3 h = hash32(vec2(float(id) + 17.0, 41.0));
    // Two organic clumps crossing the reflected sky patch
    float cluster = (id < 4) ? mix(-0.46, -0.08, float(id) / 3.0)
                             : mix(0.06, 0.54, float(id - 4) / 3.0);
    float x = cluster + (h.x - 0.5) * 0.07;
    float z = mix(0.48, 1.38, h.y);
    root = vec3(x, -0.06, z);
    height = mix(0.86, 1.38, h.z);
    baseRad = mix(0.0095, 0.0135, h.x);
    phase = 6.28318 * h.y;
}

vec3 reedDeformedPoint(int id, float s, float animT) {
    vec3 root;
    float height, baseRad, phase;
    reedSpecs(id, root, height, baseRad, phase);
    float gust = 0.58 + 0.42 * sin(animT * 0.95 + root.x * 1.5);
    float bendX = currentBend(s, 0.21 * WIND_STRENGTH * gust, animT * 2.0 + phase);
    float bendZ = currentBend(s, 0.07 * WIND_STRENGTH * gust, animT * 1.55 + phase + 1.1);
    // Graceful natural arch across the reflected sky patch
    float archSign = (id == 1 || id == 5) ? -1.0 : 1.0;
    float leanX = (0.12 * archSign * (0.4 + 0.6 * sin(phase)) + 0.03) * s * s;
    float leanZ = -0.06 * cos(phase) * s * s;
    float arcY = height * s - 0.16 * (bendX * bendX + bendZ * bendZ + leanX * leanX * 0.5);
    return root + vec3(bendX + leanX, arcY, bendZ + leanZ);
}

// Exact ray-capsule intersection returning (hitT, segParam s in [0,1]). Returns (-1, 0) on miss.
vec2 intersectCapsule(vec3 ro, vec3 rd, vec3 pa, vec3 pb, float r) {
    vec3 ba = pb - pa;
    vec3 oa = ro - pa;
    float baba = dot(ba, ba);
    float bard = dot(ba, rd);
    float baoa = dot(ba, oa);
    float rdoa = dot(rd, oa);
    float oaoa = dot(oa, oa);
    float a = baba - bard * bard;
    float b = baba * rdoa - baoa * bard;
    float c = baba * oaoa - baoa * baoa - r * r * baba;
    float h = b * b - a * c;
    if (h >= 0.0) {
        float t = (-b - sqrt(h)) / max(a, 1e-8);
        float y = baoa + t * bard;
        if (y > 0.0 && y < baba && t > 0.0) {
            return vec2(t, y / baba);
        }
        vec3 oc = (y <= 0.0) ? oa : ro - pb;
        b = dot(rd, oc);
        c = dot(oc, oc) - r * r;
        h = b * b - c;
        if (h > 0.0) {
            float tc = -b - sqrt(h);
            if (tc > 0.0) return vec2(tc, (y <= 0.0) ? 0.0 : 1.0);
        }
    }
    return vec2(-1.0, 0.0);
}

struct HitInfo {
    float t;
    float feature;
    vec3 pos;
    vec3 normal;
    int reedId;
    float reedS;
    vec3 reedLocalOffset;
};

HitInfo traceReeds(vec3 ro, vec3 rd, float animT, float maxT) {
    HitInfo best;
    best.t = maxT;
    best.feature = FEAT_SKY;
    best.reedId = -1;
    best.reedS = 0.0;
    best.reedLocalOffset = vec3(0.0);

    // Quick slab reject around reed clump
    vec2 boxHit = iBox(ro - vec3(0.0, 0.65, 0.95), rd, vec3(1.15, 0.95, 0.95));
    if (boxHit.y < 0.0 || boxHit.x > maxT) return best;

    for (int id = 0; id < 8; id++) {
        vec3 root;
        float height, baseRad, phase;
        reedSpecs(id, root, height, baseRad, phase);
        vec3 p0 = reedDeformedPoint(id, 0.0, animT);
        for (int k = 0; k < 4; k++) {
            float s0 = float(k) * 0.25;
            float s1 = float(k + 1) * 0.25;
            vec3 p1 = reedDeformedPoint(id, s1, animT);
            float sMid = 0.5 * (s0 + s1);
            float rad = mix(baseRad, baseRad * 0.24, sMid);
            // Smooth feathered reed plume on upper stalks of #2 and #5
            if ((id == 2 || id == 5) && sMid > 0.58) {
                float uPlume = clamp((sMid - 0.58) / 0.36, 0.0, 1.0);
                float env = pow(sin(uPlume * PI), 0.72);
                rad = mix(rad, baseRad * 1.42, env);
            }
            vec2 hit = intersectCapsule(ro, rd, p0, p1, rad);
            if (hit.x > 0.0 && hit.x < best.t) {
                best.t = hit.x;
                best.feature = FEAT_REED;
                best.pos = ro + rd * hit.x;
                float sTot = mix(s0, s1, hit.y);
                vec3 axis = p1 - p0;
                float u = clamp(dot(best.pos - p0, axis) / max(dot(axis, axis), 1e-8), 0.0, 1.0);
                vec3 center = mix(p0, p1, u);
                best.normal = normalize(best.pos - center);
                best.reedId = id;
                best.reedS = sTot;
                best.reedLocalOffset = best.pos - center;
            }
            p0 = p1;
        }
    }
    return best;
}

float traceSlate(vec3 ro, vec3 rd, float maxT) {
    float t = 0.02;
    float tPrev = t;
    for (int i = 0; i < 220; i++) {
        vec3 p = ro + rd * t;
        float h = p.y - slateHeight(p.xz);
        if (h < 0.0012 * t) {
            float lo = tPrev, hi = t;
            for (int j = 0; j < 6; j++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = ro + rd * mid;
                if (pm.y - slateHeight(pm.xz) < 0.0) hi = mid;
                else lo = mid;
            }
            return 0.5 * (lo + hi);
        }
        tPrev = t;
        t += max(0.0005 * t, h * 0.45);
        if (t > maxT) break;
    }
    return -1.0;
}

HitInfo traceScene(vec3 ro, vec3 rd, float animT, bool includeWater) {
    HitInfo hit;
    hit.t = 120.0;
    hit.feature = FEAT_SKY;
    hit.pos = ro + rd * 120.0;
    hit.normal = -rd;
    hit.reedId = -1;
    hit.reedS = 0.0;
    hit.reedLocalOffset = vec3(0.0);

    float tSlate = traceSlate(ro, rd, 80.0);
    if (tSlate > 0.0 && tSlate < hit.t) {
        hit.t = tSlate;
        hit.feature = FEAT_SLATE;
        hit.pos = ro + rd * tSlate;
        hit.normal = slateNormal(hit.pos.xz, tSlate);
    }

    if (includeWater) {
        float tWater = iPlane(ro, rd, vec3(0.0, 1.0, 0.0), 0.0);
        if (tWater > 0.0 && tWater < hit.t) {
            vec3 wp = ro + rd * tWater;
            if (slateHeight(wp.xz) < 0.0) {
                hit.t = tWater;
                hit.feature = FEAT_WATER;
                hit.pos = wp;
                float curv;
                hit.normal = waterNormal(wp.xz, animT, curv);
            }
        }
    }

    HitInfo reed = traceReeds(ro, rd, animT, hit.t);
    if (reed.feature == FEAT_REED && reed.t < hit.t) {
        hit = reed;
    }
    return hit;
}

// ---- Lighting & Sky (linear HDR) ----
vec3 skyRadiance(vec3 rd) {
    vec3 sunDir = normalize(vec3(0.14, 0.23, -0.96));
    float up = clamp(rd.y, 0.0, 1.0);
    vec3 zenith = vec3(0.055, 0.11, 0.23);
    vec3 horizon = vec3(0.24, 0.32, 0.44);
    vec3 sky = mix(horizon, zenith, pow(up, 0.58));
    // Bright clearing sky patch reflected directly in the water channel
    float patchDot = max(dot(rd, sunDir), 0.0);
    float cloudNoise = 0.60 + 0.40 * fbm(rd.xz / max(rd.y + 0.28, 0.15) * 1.4, 3);
    vec3 brightPatch = vec3(1.85, 1.42, 0.96) * pow(patchDot, 7.5) * cloudNoise;
    vec3 sunCore = vec3(3.2, 2.3, 1.35) * pow(patchDot, 64.0);
    return sky + brightPatch + sunCore;
}

vec3 shadeSolid(HitInfo hit, vec3 V, float animT) {
    vec3 sunDir = normalize(vec3(0.14, 0.23, -0.96));
    if (hit.feature == FEAT_SLATE) {
        vec2 slabUv = mat2(0.92, -0.39, 0.39, 0.92) * hit.pos.xz;
        float strata = fbm(slabUv * vec2(1.8, 5.4) + vec2(0.0, hit.pos.y * 10.0), 4);
        float micro = fbm(slabUv * vec2(8.0, 22.0), 3);
        float wet = 1.0 - smoothstep(0.0, 0.16, max(hit.pos.y, 0.0));
        vec3 drySlate = mix(vec3(0.022, 0.026, 0.034), vec3(0.045, 0.052, 0.064), strata);
        vec3 wetSlate = drySlate * 0.42;
        vec3 base = mix(drySlate, wetSlate, wet);
        float detailFade = 1.0 / (1.0 + 0.08 * hit.t);
        vec3 n = normalize(hit.normal + vec3(micro - 0.5, 0.0, strata - 0.5) * mix(0.11, 0.035, wet) * detailFade);
        float ndl = max(dot(n, sunDir), 0.0);
        float ndv = max(dot(n, V), 0.08);
        vec3 H = normalize(sunDir + V);
        float rough = mix(0.64, 0.10, wet);
        float spec = pow(max(dot(n, H), 0.0), mix(16.0, 120.0, wet)) * mix(0.05, 0.70, wet);
        float fres = mix(0.02, 0.20, wet) + mix(0.06, 0.52, wet) * pow(1.0 - ndv, 5.0);
        vec3 envRefl = skyRadiance(reflect(-V, n)) * mix(0.04, 0.50, wet) * fres * smoothstep(0.05, 0.28, ndv);
        vec3 ambient = base * mix(vec3(0.10, 0.15, 0.24), vec3(0.22, 0.24, 0.28), 0.5 + 0.5 * n.y);
        return ambient + base * vec3(1.35, 1.10, 0.85) * ndl + vec3(1.45, 1.18, 0.90) * spec * (1.0 - rough * 0.45) + envRefl;
    }
    if (hit.feature == FEAT_REED) {
        bool plume = (hit.reedId == 2 || hit.reedId == 5) && hit.reedS > 0.56 && hit.reedS < 0.94;
        vec3 stemCol = mix(vec3(0.042, 0.100, 0.036), vec3(0.19, 0.165, 0.068), smoothstep(0.10, 0.90, hit.reedS));
        vec3 plumeCol = mix(vec3(0.11, 0.062, 0.032), vec3(0.18, 0.125, 0.065), smoothstep(0.56, 0.94, hit.reedS));
        vec3 albedo = plume ? plumeCol : stemCol;
        float ndl = max(dot(hit.normal, sunDir), 0.0);
        float rim = pow(1.0 - max(dot(hit.normal, V), 0.0), 2.5);
        float back = pow(max(dot(-V, sunDir), 0.0), 2.8);
        vec3 amb = albedo * vec3(0.16, 0.22, 0.28);
        vec3 diff = albedo * vec3(1.35, 1.12, 0.82) * (0.24 + 0.76 * ndl);
        vec3 trans = albedo * vec3(1.90, 1.42, 0.62) * (back * 0.82 + rim * 0.28 * (plume ? 1.2 : 0.7));
        return amb + diff + trans;
    }
    return skyRadiance(-V);
}

vec4 evalSceneBeauty(vec2 fragCoord, TemporalCam tc, bool useJitter, out HitInfo primaryHit, out HitInfo reflHit, out float waterCurv) {
    vec2 jitter = useJitter ? temporalFrameJitter(iFrame) : vec2(0.0);
    vec2 uv = (2.0 * (fragCoord + jitter) - iResolution.xy) / iResolution.y;
    vec3 rd = cameraRay(tc.mat, uv, tc.focal);
    primaryHit = traceScene(tc.ro, rd, tc.animTime, true);
    waterCurv = 0.0;
    reflHit.t = -1.0;
    reflHit.feature = FEAT_SKY;
    reflHit.reedId = -1;
    reflHit.reedS = 0.0;
    reflHit.reedLocalOffset = vec3(0.0);

    vec3 col;
    if (primaryHit.feature == FEAT_SKY) {
        col = skyRadiance(rd);
    } else if (primaryHit.feature == FEAT_WATER) {
        vec3 n = waterNormal(primaryHit.pos.xz, tc.animTime, waterCurv);
        primaryHit.normal = n;
        vec3 R = reflect(rd, n);
        R.y = max(R.y, 0.015);
        R = normalize(R);
        reflHit = traceScene(primaryHit.pos + vec3(0.0, 0.004, 0.0), R, tc.animTime, false);
        vec3 reflCol = (reflHit.feature == FEAT_SKY) ? skyRadiance(R) : shadeSolid(reflHit, -R, tc.animTime);
        float fres = fresnelDielectric(max(dot(n, -rd), 0.02), 1.0, 1.333);
        vec3 bedCol = vec3(0.018, 0.024, 0.030);
        col = mix(bedCol, reflCol, clamp(fres * 1.15 + 0.08, 0.0, 1.0));
    } else {
        col = shadeSolid(primaryHit, -rd, tc.animTime);
    }
    float depth = (primaryHit.feature == FEAT_SKY) ? -1.0 : dot(primaryHit.pos - tc.ro, tc.mat[2]);
    return vec4(col, depth);
}
