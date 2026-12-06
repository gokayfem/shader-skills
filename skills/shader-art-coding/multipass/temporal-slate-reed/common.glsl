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

// ---- Slate bank heightfield (world y) ----
float slateHeight(vec2 xz) {
    // Bank rises on left and behind the water channel, dipping smoothly below y=0.
    float shoreCurve = -0.75 + 0.30 * sin(xz.y * 0.62 - 0.35) + 0.12 * cos(xz.y * 1.4);
    float channel = smoothstep(shoreCurve - 0.55, shoreCurve + 0.75, xz.x);
    float farShore = 1.0 - smoothstep(-2.4, -0.55, xz.y - 0.22 * cos(xz.x * 0.85));
    float leftRise = 1.0 - smoothstep(-1.8, -0.35, xz.x);
    float baseSlope = mix(0.62, -0.24, channel) + 0.92 * farShore + 0.42 * leftRise;
    float strata = fbm(xz * 1.25 + vec2(3.1, -1.7), 4);
    float ledges = strata + 0.032 * sin(strata * 28.0);
    float h = baseSlope + 0.18 * mix(strata, ledges, 0.65) - 0.10;
    // Foreground left bank shoulder
    h += 0.22 * smoothstep(1.3, 2.8, xz.y) * (1.0 - smoothstep(-1.3, 0.05, xz.x));
    return h;
}

vec3 slateNormal(vec2 xz) {
    float e = 0.012;
    float hx = slateHeight(xz + vec2(e, 0.0)) - slateHeight(xz - vec2(e, 0.0));
    float hz = slateHeight(xz + vec2(0.0, e)) - slateHeight(xz - vec2(0.0, e));
    return normalize(vec3(-hx, 2.0 * e, -hz));
}

// ---- Water ripples ----
vec3 waterNormal(vec2 xz, float animT, out float curvature) {
    float a = RIPPLE_AMP * 0.016;
    float p1 = dot(xz, vec2(4.2, 2.9)) - animT * 1.9;
    float p2 = dot(xz, vec2(-3.1, 5.4)) + animT * 1.5;
    float p3 = dot(xz, vec2(7.5, -4.1)) - animT * 2.3;
    float dx = a * (4.2 * cos(p1) - 3.1 * cos(p2) * 0.7 + 7.5 * cos(p3) * 0.35);
    float dz = a * (2.9 * cos(p1) + 5.4 * cos(p2) * 0.7 - 4.1 * cos(p3) * 0.35);
    curvature = RIPPLE_AMP * 0.045;
    return normalize(vec3(-dx, 1.0, -dz));
}

// ---- Wind-animated reeds (7 analytic articulated stalks) ----
void reedSpecs(int id, out vec3 root, out float height, out float baseRad, out float phase) {
    vec3 h = hash32(vec2(float(id) + 11.0, 29.0));
    float x = mix(-0.52, 0.56, (float(id) + 0.25 + 0.5 * h.x) / 7.0);
    float z = mix(0.45, 1.42, h.y);
    root = vec3(x, -0.06, z);
    height = mix(0.92, 1.38, h.z);
    baseRad = mix(0.009, 0.014, h.x);
    phase = 6.28318 * h.y;
}

vec3 reedDeformedPoint(int id, float s, float animT) {
    vec3 root;
    float height, baseRad, phase;
    reedSpecs(id, root, height, baseRad, phase);
    float gust = 0.55 + 0.45 * sin(animT * 0.9 + root.x * 1.4);
    float bendX = currentBend(s, 0.22 * WIND_STRENGTH * gust, animT * 2.1 + phase);
    float bendZ = currentBend(s, 0.08 * WIND_STRENGTH * gust, animT * 1.65 + phase + 1.1);
    // Natural graceful lean so reeds arch slightly across the reflected sky patch
    float leanX = (0.11 * sin(phase * 1.3) + 0.04) * s * s;
    float leanZ = -0.05 * cos(phase) * s * s;
    float arcY = height * s - 0.14 * (bendX * bendX + bendZ * bendZ);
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

    for (int id = 0; id < 7; id++) {
        vec3 root;
        float height, baseRad, phase;
        reedSpecs(id, root, height, baseRad, phase);
        vec3 p0 = reedDeformedPoint(id, 0.0, animT);
        for (int k = 0; k < 4; k++) {
            float s0 = float(k) * 0.25;
            float s1 = float(k + 1) * 0.25;
            vec3 p1 = reedDeformedPoint(id, s1, animT);
            float rad = mix(baseRad, baseRad * 0.22, 0.5 * (s0 + s1));
            // Subtle seed head only on 2 tallest reeds, tapered
            if (k == 2 && (id == 2 || id == 4)) rad = baseRad * 1.35;
            if (k == 3 && (id == 2 || id == 4)) rad = baseRad * 0.75;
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
    for (int i = 0; i < 160; i++) {
        vec3 p = ro + rd * t;
        float h = p.y - slateHeight(p.xz);
        if (h < 0.0005 * t) {
            float lo = tPrev, hi = t;
            for (int j = 0; j < 5; j++) {
                float mid = 0.5 * (lo + hi);
                vec3 pm = ro + rd * mid;
                if (pm.y - slateHeight(pm.xz) < 0.0) hi = mid;
                else lo = mid;
            }
            return 0.5 * (lo + hi);
        }
        tPrev = t;
        t += max(0.0002 * t, h * 0.42);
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
        hit.normal = slateNormal(hit.pos.xz);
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
        float strata = fbm(hit.pos.xz * 4.8 + vec2(0.0, hit.pos.y * 14.0), 4);
        float micro = fbm(hit.pos.xz * 26.0, 3);
        float wet = 1.0 - smoothstep(0.0, 0.18, max(hit.pos.y, 0.0));
        vec3 base = mix(vec3(0.018, 0.023, 0.031), vec3(0.044, 0.050, 0.060), strata);
        base *= mix(1.0, 0.44, wet);
        vec3 n = normalize(hit.normal + vec3(micro - 0.5, 0.0, strata - 0.5) * mix(0.14, 0.045, wet));
        float ndl = max(dot(n, sunDir), 0.0);
        float ndv = max(dot(n, V), 0.02);
        vec3 H = normalize(sunDir + V);
        float rough = mix(0.58, 0.10, wet);
        float spec = pow(max(dot(n, H), 0.0), mix(14.0, 110.0, wet)) * mix(0.06, 0.72, wet);
        float fres = mix(0.03, 0.24, wet) + (1.0 - mix(0.03, 0.24, wet)) * pow(1.0 - ndv, 5.0);
        vec3 envRefl = skyRadiance(reflect(-V, n)) * mix(0.06, 0.58, wet) * fres;
        vec3 ambient = base * mix(vec3(0.09, 0.14, 0.22), vec3(0.20, 0.22, 0.26), 0.5 + 0.5 * n.y);
        return ambient + base * vec3(1.4, 1.12, 0.85) * ndl + vec3(1.5, 1.20, 0.90) * spec * (1.0 - rough * 0.5) + envRefl;
    }
    if (hit.feature == FEAT_REED) {
        bool spike = (hit.reedId == 2 || hit.reedId == 4) && hit.reedS > 0.52 && hit.reedS < 0.82;
        vec3 stemCol = mix(vec3(0.045, 0.105, 0.038), vec3(0.18, 0.16, 0.065), smoothstep(0.12, 0.92, hit.reedS));
        vec3 headCol = vec3(0.085, 0.042, 0.025);
        vec3 albedo = spike ? headCol : stemCol;
        float ndl = max(dot(hit.normal, sunDir), 0.0);
        float back = pow(max(dot(-V, sunDir), 0.0), 3.0) * (1.0 - float(spike) * 0.7);
        vec3 amb = albedo * vec3(0.16, 0.22, 0.28);
        vec3 diff = albedo * vec3(1.35, 1.12, 0.82) * (0.24 + 0.76 * ndl);
        vec3 trans = albedo * vec3(1.85, 1.38, 0.58) * back * 0.85;
        return amb + diff + trans;
    }
    return skyRadiance(-V);
}

vec4 evalSceneBeauty(vec2 fragCoord, TemporalCam tc, bool useJitter, out HitInfo primaryHit, out HitInfo reflHit, out float waterCurv) {
    vec2 jitter = vec2(0.0);
    if (useJitter) {
        vec2 r = hash22(floor(fragCoord) + vec2(float(tc.frameSeed % 4096) * 17.0, 31.0));
        jitter = (r - 0.5) * 0.75;
    }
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
