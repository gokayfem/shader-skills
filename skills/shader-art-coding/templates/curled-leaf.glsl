// Relightable transfer for a curled botanical leaf with self-shadowing, chlorophyll green crease bounce,
// and thin-leaf front/back translucent transmission.
// @render time=1.2
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=6
#define DEBUG_MODE 0 // 1 direct-only, 2 indirect-only, 3 reference, 4 coarse proxy, 5 order-3 SH, 6 error heatmap

const float LAMP_ANGLE = 0.0;
const float LAMP_POWER = 2.2;
const float CAMERA_ARC = 0.72;
const float SH_WINDOW = 1.0;

// ---- Canonical curled-leaf geometry & optics (shared contract) ----

float leafXMid(float u) {
    return 0.035 * sin(u * PI * 1.25 - 0.25);
}

float leafYArch(float u) {
    float du = u - 0.42;
    return -0.20 * du * du + 0.045 * sin(u * PI * 1.4);
}

float leafHalfWidth(float u) {
    float uc = clamp(u, 0.0, 1.0);
    float s = max(sin(pow(max(uc, 1e-6), 0.78) * PI), 0.0);
    return 0.48 * pow(s, 0.80) * (1.0 + 0.03 * sin(uc * 12.0));
}

float leafCurlFactor(float u) {
    return 0.58 + 0.42 * sin(clamp(u, 0.0, 1.0) * PI);
}

float leafYFold(float lx, float u, float v) {
    const float rc = 0.048;
    float curl = leafCurlFactor(u);
    float ax = abs(lx);
    float crease = 0.95 * (sqrt(lx * lx + rc * rc) - rc);
    float involute = 0.28 * pow(max(ax / 0.48, 1e-6), 2.6);
    float asym = 0.045 * (lx / 0.48) * smoothstep(0.0, 0.35, ax);
    float sgn = lx >= 0.0 ? 1.0 : -1.0;
    float wave = 0.016 * sin(u * 13.0 + 0.7 * sgn) * v * v;
    return curl * (crease + involute + asym) + wave;
}

float leafSheetY(vec2 xz, out float u, out float v, out bool inside) {
    u = clamp((xz.y + 0.80) / 1.60, 0.0, 1.0);
    float w = leafHalfWidth(u);
    float lx = xz.x - leafXMid(u);
    v = clamp(lx / max(w, 1e-4), -1.0, 1.0);
    inside = (xz.y >= -0.80) && (xz.y <= 0.80) && (abs(lx) <= w) && (w > 1e-4);
    return leafYArch(u) + leafYFold(lx, u, v);
}

vec3 leafPos(float u, float v) {
    float w = leafHalfWidth(u);
    float lx = v * w;
    return vec3(leafXMid(u) + lx, leafYArch(u) + leafYFold(lx, u, v), -0.80 + 1.60 * u);
}

vec3 leafNormal(float u, float v) {
    const float e = 1e-3;
    vec3 du = leafPos(min(u + e, 1.0), v) - leafPos(max(u - e, 0.0), v);
    vec3 dv = leafPos(u, min(v + e, 1.0)) - leafPos(u, max(v - e, -1.0));
    vec3 n = cross(du, dv);
    return n * inversesqrt(max(dot(n, n), 1e-10));
}

float leafVeinField(float u, float v, out float midrib) {
    float w = leafHalfWidth(u);
    float lx = v * w;
    float q = abs(v);
    float midW = mix(0.030, 0.006, pow(clamp(u, 0.0, 1.0), 0.85));
    midrib = exp(-(lx * lx) / max(midW * midW, 1e-7)) * smoothstep(-0.01, 0.04, u) * (1.0 - smoothstep(0.94, 1.01, u));
    float sgnV = v >= 0.0 ? 1.0 : -1.0;
    float archPhase = u * 11.0 - 0.85 * pow(max(q, 1e-5), 1.35) - 0.14 * sgnV;
    float secDist = abs(fract(archPhase) - 0.5);
    float secW = mix(0.055, 0.032, q);
    float secVein = exp(-(secDist * secDist) / max(secW * secW, 1e-7))
        * smoothstep(0.05, 0.14, u) * (1.0 - smoothstep(0.86, 1.0, u))
        * smoothstep(0.04, 0.14, q) * (1.0 - smoothstep(0.84, 1.0, q));
    return clamp(max(midrib, 0.65 * secVein), 0.0, 1.0);
}

void leafOptics(float u, float v, out vec3 rhoFront, out vec3 rhoBack, out vec3 tau, out float veinMask, out float midrib) {
    float q = abs(v);
    veinMask = leafVeinField(u, v, midrib);
    float marginShade = 1.0 - 0.14 * smoothstep(0.68, 1.0, q);
    float mottle = 0.96 + 0.04 * sin(u * 23.0 + v * 17.0) * cos(u * 13.0 - v * 19.0);
    float micro = 0.975 + 0.025 * gradientNoise(vec2(u * 22.0, v * 14.0));
    float tint = marginShade * mottle * micro;
    rhoFront = mix(vec3(0.095, 0.36, 0.048), vec3(0.22, 0.42, 0.085), veinMask) * tint;
    rhoBack = mix(vec3(0.16, 0.38, 0.11), vec3(0.26, 0.45, 0.14), veinMask) * tint;
    tau = leafBeerTransmittance(vec3(0.16, 0.42, 0.045), vec3(1.6, 1.2, 2.2), veinMask);
}

// ---- Exact AABB-bounded ray-sheet intersection + bisection ----

vec2 leafAABB(vec3 ro, vec3 rd) {
    vec3 inv = 1.0 / (rd + vec3(lessThan(abs(rd), vec3(1e-7))) * 1e-7);
    vec3 t0 = (vec3(-0.55, -0.18, -0.81) - ro) * inv;
    vec3 t1 = (vec3(0.58, 0.82, 0.81) - ro) * inv;
    vec3 tsm = min(t0, t1);
    vec3 tbg = max(t0, t1);
    return vec2(max(max(tsm.x, tsm.y), tsm.z), min(min(tbg.x, tbg.y), tbg.z));
}

bool intersectLeaf(vec3 ro, vec3 rd, float tMin, int steps, out float tHit, out float uHit, out float vHit, out bool isFront) {
    vec2 box = leafAABB(ro, rd);
    float tStart = max(box.x, tMin);
    if (box.y <= tStart + 1e-5) return false;
    float dt = (box.y - tStart) / float(steps);
    float u0, v0;
    bool ins0;
    vec3 pPrev = ro + rd * tStart;
    float gPrev = pPrev.y - leafSheetY(pPrev.xz, u0, v0, ins0);
    float tPrev = tStart;
    for (int i = 1; i <= 48; i++) {
        if (i > steps) break;
        float tCur = tStart + dt * float(i);
        vec3 pCur = ro + rd * tCur;
        float uc, vc;
        bool insc;
        float gCur = pCur.y - leafSheetY(pCur.xz, uc, vc, insc);
        if (gPrev * gCur <= 0.0 || abs(gCur) < 1e-5) {
            float a = tPrev, b = tCur, ga = gPrev;
            float um = uc, vm = vc;
            bool insm = insc;
            for (int k = 0; k < 6; k++) {
                float m = 0.5 * (a + b);
                vec3 pm = ro + rd * m;
                float gm = pm.y - leafSheetY(pm.xz, um, vm, insm);
                if (ga * gm <= 0.0) {
                    b = m;
                } else {
                    a = m;
                    ga = gm;
                }
            }
            float tm = 0.5 * (a + b);
            vec3 pm = ro + rd * tm;
            leafSheetY(pm.xz, um, vm, insm);
            if (insm) {
                tHit = tm;
                uHit = um;
                vHit = vm;
                isFront = dot(rd, leafNormal(um, vm)) < 0.0;
                return true;
            }
        }
        tPrev = tCur;
        gPrev = gCur;
    }
    return false;
}

float leafVisibility(vec3 p, vec3 n, vec3 lDir, int steps) {
    float th, uh, vh;
    bool fr;
    return intersectLeaf(p + n * 0.011, lDir, 0.008, steps, th, uh, vh, fr) ? 0.0 : 1.0;
}

// Graceful curved petiole stem joining the leaf base at z = -0.80
float sdPetiole(vec3 p) {
    vec3 a = vec3(leafXMid(0.0), leafYArch(0.0) - 0.004, -0.78);
    vec3 b = vec3(leafXMid(0.0) - 0.025, leafYArch(0.0) - 0.14, -1.10);
    float s = clamp((-0.78 - p.z) / 0.32, 0.0, 1.0);
    float rad = mix(0.020, 0.015, s) + 0.004 * smoothstep(0.75, 1.0, s);
    return sdCapsule(p, a, b, rad);
}

bool tracePetiole(vec3 ro, vec3 rd, float maxT, out float tHit, out vec3 nHit) {
    float t = 0.05;
    for (int i = 0; i < 36; i++) {
        vec3 p = ro + rd * t;
        float d = sdPetiole(p);
        if (d < 0.0012) {
            tHit = t;
            vec2 e = vec2(0.002, -0.002);
            nHit = normalize(
                e.xyy * sdPetiole(p + e.xyy) + e.yyx * sdPetiole(p + e.yyx) +
                e.yxy * sdPetiole(p + e.yxy) + e.xxx * sdPetiole(p + e.xxx)
            );
            return true;
        }
        t += d;
        if (t > maxT) break;
    }
    return false;
}

vec3 leafLampDir(float phi) {
    return normalize(vec3(sin(phi) * 0.92, 0.52 * cos(phi) + 0.18, 0.38 * cos(phi - 0.85)));
}

void leafTangentBasis(vec3 n, out vec3 t, out vec3 b) {
    vec3 up = abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    t = normalize(cross(up, n));
    b = cross(n, t);
}

// Stratified 24-ray cosine-hemisphere directly integrated physical transport
void leafReferenceTransport(
    vec3 p, vec3 nFront, vec3 rhoFront, vec3 rhoBack, vec3 tau, bool isFront, vec3 lDir, float seed,
    out vec3 directRefl, out vec3 indirectAndTrans
) {
    vec3 nBack = -nFront;
    float ndlF = max(dot(nFront, lDir), 0.0);
    float ndlB = max(dot(nBack, lDir), 0.0);
    float visF = ndlF > 1e-4 ? leafVisibility(p, nFront, lDir, 32) : 0.0;
    float visB = ndlB > 1e-4 ? leafVisibility(p, nBack, lDir, 32) : 0.0;
    float eF0 = ndlF * visF;
    float eB0 = ndlB * visB;

    vec3 dirF = rhoFront * eF0;
    vec3 dirB = rhoBack * eB0;
    vec3 transF = tau * eB0;
    vec3 transB = tau * eF0;

    // Stratified cosine-weighted hemisphere integration (6 rings x 4 azimuths = 24 rays)
    vec3 tF, bF;
    leafTangentBasis(nFront, tF, bF);
    float ang = TAU * seed;
    float ca = cos(ang), sa = sin(ang);
    vec3 tr = tF * ca + bF * sa;
    vec3 br = -tF * sa + bF * ca;

    vec3 eBounceF = vec3(0.0);
    const int N_HEMI = 24;
    const float GOLDEN = 2.39996323;
    for (int i = 0; i < N_HEMI; i++) {
        float u1 = (float(i) + 0.5) / float(N_HEMI);
        float phiH = float(i) * GOLDEN;
        float r = sqrt(u1);
        vec3 rdH = tr * (r * cos(phiH)) + br * (r * sin(phiH)) + nFront * sqrt(max(1.0 - u1, 0.0));
        float th, uh, vh;
        bool hFront;
        if (intersectLeaf(p + nFront * 0.011, rdH, 0.012, 24, th, uh, vh, hFront)) {
            vec3 ph = p + nFront * 0.011 + rdH * th;
            vec3 nh = leafNormal(uh, vh);
            vec3 rfH, rbH, tauH;
            float vmH, mrH;
            leafOptics(uh, vh, rfH, rbH, tauH, vmH, mrH);
            float hNdlF = max(dot(nh, lDir), 0.0);
            float hNdlB = max(dot(-nh, lDir), 0.0);
            float hVisF = hNdlF > 1e-4 ? leafVisibility(ph, nh, lDir, 20) : 0.0;
            float hVisB = hNdlB > 1e-4 ? leafVisibility(ph, -nh, lDir, 20) : 0.0;
            vec3 bOut = hFront
                ? (rfH * (hNdlF * hVisF) + tauH * (hNdlB * hVisB))
                : (rbH * (hNdlB * hVisB) + tauH * (hNdlF * hVisF));
            eBounceF += bOut * 1.16;
        }
    }
    eBounceF /= float(N_HEMI);

    directRefl = isFront ? dirF : dirB;
    indirectAndTrans = isFront
        ? (transF + rhoFront * eBounceF)
        : (transB + tau * eBounceF);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;

    // Camera orbit: slider CAMERA_ARC + pointer drag
    float az = CAMERA_ARC;
    float elev = 0.60;
    if (iMouse.z > 0.0) {
        vec2 m = iMouse.xy / max(iResolution.xy, vec2(1.0));
        az = (m.x - 0.5) * TAU + CAMERA_ARC;
        elev = mix(-0.42, 1.15, clamp(m.y, 0.0, 1.0));
    }
    float dist = 1.62;
    vec3 target = vec3(-0.02, 0.21, -0.02);
    vec3 ro = target + dist * vec3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az));
    vec3 rd = cameraRay(cameraMatrix(ro, target, 0.0), uv, 1.72);

    // Rotating lamp across the fold: 3.0s seamless loop, hero oblique pose at t = 1.2
    float phi = (iTime - 1.2) * (TAU / 3.0) + 0.82 + LAMP_ANGLE;
    vec3 lDir = leafLampDir(phi);
    vec3 lampCol = vec3(1.05, 0.99, 0.89) * LAMP_POWER;
    vec3 skyFill = vec3(0.026, 0.036, 0.034);

    // Clean botanical studio gradient with subtle directional lamp glow
    float vig = vignette(uv, 1.85);
    float lampGlow = pow(max(dot(rd, lDir), 0.0), 18.0);
    vec3 bg = mix(vec3(0.016, 0.022, 0.020), vec3(0.032, 0.044, 0.038), clamp(rd.y * 0.5 + 0.5, 0.0, 1.0)) * (0.55 + 0.45 * vig);
    bg += vec3(0.14, 0.12, 0.09) * lampGlow * (0.20 + 0.08 * LAMP_POWER);

    // Subtle dark slate studio surface below the leaf with soft projected shadow
    float tFloor = (-0.42 - ro.y) / (abs(rd.y) > 1e-5 ? rd.y : 1e-5);
    if (rd.y < -1e-4 && tFloor > 0.0 && tFloor < 10.0) {
        vec3 pf = ro + rd * tFloor;
        float r2 = dot(pf.xz, pf.xz);
        float sh = leafVisibility(pf, vec3(0.0, 1.0, 0.0), lDir, 22);
        vec3 floorCol = vec3(0.019, 0.024, 0.022) * (0.58 + 0.42 * sh);
        bg = mix(bg, floorCol, exp(-r2 * 0.55));
    }

    float tLeaf = 1e9, uHit = 0.0, vHit = 0.0;
    bool isFront = true;
    bool hitLeaf = intersectLeaf(ro, rd, 0.05, 44, tLeaf, uHit, vHit, isFront);

    float tStem = 1e9;
    vec3 nStem = vec3(0.0, 1.0, 0.0);
    bool hitStem = tracePetiole(ro, rd, hitLeaf ? tLeaf : 6.0, tStem, nStem);

    vec3 col = bg;

    if (hitStem && (!hitLeaf || tStem < tLeaf)) {
        vec3 p = ro + rd * tStem;
        float vis = leafVisibility(p, nStem, lDir, 24);
        vec3 stemAlb = vec3(0.14, 0.22, 0.058);
        float ndl = max(dot(nStem, lDir), 0.0) * vis;
        vec3 spec = specularGGX(nStem, -rd, lDir, 0.50, vec3(0.03)) * vis;
        col = stemAlb * (skyFill + lampCol * ndl) + lampCol * spec;
#if DEBUG_MODE == 2
        col = stemAlb * skyFill;
#elif DEBUG_MODE == 6
        col = vec3(0.0);
#endif
    } else if (hitLeaf) {
        vec3 p = ro + rd * tLeaf;
        vec3 nFront = leafNormal(uHit, vHit);
        vec3 rhoFront, rhoBack, tau;
        float veinMask, midrib;
        leafOptics(uHit, vHit, rhoFront, rhoBack, tau, veinMask, midrib);

        // Smooth botanical vein relief slope + gentle waxy cuticle undulation
        float mrDummy;
        float vu = leafVeinField(min(uHit + 0.004, 1.0), vHit, mrDummy) - leafVeinField(max(uHit - 0.004, 0.0), vHit, mrDummy);
        float vv = leafVeinField(uHit, min(vHit + 0.006, 1.0), mrDummy) - leafVeinField(uHit, max(vHit - 0.006, -1.0), mrDummy);
        float nx = (gradientNoise(vec2(uHit * 18.0, vHit * 14.0)) - 0.5) * 0.016 - vv * 0.10;
        float ny = (gradientNoise(vec2(uHit * 18.0 + 9.7, vHit * 14.0 - 5.3)) - 0.5) * 0.016 - vu * 0.08;
        vec3 tV, bV;
        leafTangentBasis(nFront, tV, bV);
        vec3 nShadeFront = normalize(nFront + tV * nx + bV * ny);
        vec3 nSide = isFront ? nShadeFront : -nShadeFront;
        vec3 vDir = -rd;
        float roughness = isFront ? mix(0.32, 0.48, veinMask) : 0.62;
        vec3 f0 = isFront ? vec3(0.032) : vec3(0.018);
        float visSpec = max(dot(isFront ? nFront : -nFront, lDir), 0.0) > 1e-4
            ? leafVisibility(p, isFront ? nFront : -nFront, lDir, 26)
            : 0.0;
        vec3 spec = specularGGX(nSide, vDir, lDir, roughness, f0) * visSpec * lampCol;
        vec3 rim = fresnelSchlick(max(dot(nSide, vDir), 0.0), f0) * skyFill * 1.15;

        // Smooth blue-noise-like per-pixel azimuth seed via interleaved gradient noise
        float seed = interleavedGradientNoise(fragCoord);
        vec3 directRefl = vec3(0.0);
        vec3 indirectAndTrans = vec3(0.0);

#ifdef LEAF_TRANSFER_ATLAS
        // GPU-baked real SH front & back irradiance transfer atlas in iChannel0 (512x64 RGBA16F)
        // Reconstruct arriving irradiance separately on front and back faces, then apply exact procedural
        // reflectance rho and Beer-Lambert transmittance tau so venation stays sharp at full pixel resolution.
        vec3 iFront2 = evalLeafAtlasIrradSH2(uHit, vHit, 0, lDir, SH_WINDOW);
        vec3 iBack2 = evalLeafAtlasIrradSH2(uHit, vHit, 1, lDir, SH_WINDOW);
        vec3 sh2RawFront = rhoFront * iFront2 + tau * iBack2;
        vec3 sh2RawBack = rhoBack * iBack2 + tau * iFront2;
        vec3 sh2Raw = isFront ? sh2RawFront : sh2RawBack;
        vec3 sh2Transfer = shThinLeafTransfer(sh2RawFront, sh2RawBack, isFront, 0.0);
#if DEBUG_MODE == 0
        col = sh2Transfer * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 1
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        col = directRefl * lampCol + spec;
#elif DEBUG_MODE == 2
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        col = indirectAndTrans * lampCol;
#elif DEBUG_MODE == 3
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        col = (directRefl + indirectAndTrans) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 4
        vec3 iFrontC = evalLeafAtlasIrradCoarse(uHit, vHit, 0, lDir, SH_WINDOW);
        vec3 iBackC = evalLeafAtlasIrradCoarse(uHit, vHit, 1, lDir, SH_WINDOW);
        vec3 coarseTransfer = shThinLeafTransfer(rhoFront * iFrontC + tau * iBackC, rhoBack * iBackC + tau * iFrontC, isFront, 0.0);
        col = coarseTransfer * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 5
        vec3 iFront3 = evalLeafAtlasIrradSH3(uHit, vHit, 0, lDir);
        vec3 iBack3 = evalLeafAtlasIrradSH3(uHit, vHit, 1, lDir);
        vec3 sh3Transfer = shThinLeafTransfer(rhoFront * iFront3 + tau * iBack3, rhoBack * iBack3 + tau * iFront3, isFront, 0.0);
        col = sh3Transfer * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 6
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        vec3 refTotal = directRefl + indirectAndTrans;
        vec3 diff = abs(sh2Transfer - refTotal) * LAMP_POWER;
        float errMag = length(diff) * 4.5;
        // Highlight negative SH ringing lobes in magenta so grazing artifacts stand out clearly
        float negLobe = max(-min(min(sh2Raw.r, sh2Raw.g), sh2Raw.b), 0.0) * LAMP_POWER * 12.0;
        col = mix(vec3(0.02, 0.08, 0.16), vec3(1.0, 0.72, 0.12), clamp(errMag, 0.0, 1.0));
        col = mix(col, vec3(1.0, 0.12, 0.65), clamp(negLobe, 0.0, 1.0));
#endif
#else
        // Single-pass template: analytic SH-L2 direct/transmission projection + opposite-lobe reference bounce
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        vec4 c0F, c1F, c0B, c1B;
        float c2F, c2B;
        shProjectLambertL2(nFront, c0F, c1F, c2F);
        shProjectLambertL2(-nFront, c0B, c1B, c2B);
        float shF = max(shEvalL2Windowed(lDir, c0F, c1F, c2F, SH_WINDOW), 0.0) * (0.18 + 0.82 * visSpec);
        float shB = max(shEvalL2Windowed(lDir, c0B, c1B, c2B, SH_WINDOW), 0.0);
        vec3 frontResp = rhoFront * shF + tau * shB + indirectAndTrans;
        vec3 backResp = rhoBack * shB + tau * shF + indirectAndTrans;
        vec3 transferEst = shThinLeafTransfer(frontResp, backResp, isFront, 0.0);
#if DEBUG_MODE == 0
        col = (directRefl + indirectAndTrans) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 1
        col = directRefl * lampCol + spec;
#elif DEBUG_MODE == 2
        col = indirectAndTrans * lampCol;
#elif DEBUG_MODE == 3
        col = (directRefl + indirectAndTrans) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 4
        col = transferEst * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 5
        col = vec3(0.5 + 0.5 * nSide.x, 0.5 + 0.5 * nSide.y, 0.25 + 0.75 * veinMask);
#elif DEBUG_MODE == 6
        vec3 diff = abs(transferEst - (directRefl + indirectAndTrans)) * LAMP_POWER * 5.0;
        col = vec3(diff.r + diff.g * 0.5, length(indirectAndTrans) * LAMP_POWER * 2.2, diff.b + 0.15 * veinMask);
#endif
#endif
    }

    vec3 outCol = linearToSrgb(tonemapAgX(col * 0.96)) + ditherTPDF(fragCoord, 0);
    fragColor = vec4(clamp(outCol, 0.0, 1.0), 1.0);
}
