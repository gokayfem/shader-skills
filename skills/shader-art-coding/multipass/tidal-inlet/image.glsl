// 3D heightfield + SDF render of the tidal inlet, masonry sluice weir, and liftable steel sluice gate.
// Reads: iChannel0 = state.curr (.r=bed, .g=h, .b=sediment, .a=wetness), iChannel1 = diag.curr (.rg=vel, .ba=ledgers).
#define DEBUG_MODE 0 // 1 Depth & surface, 2 Velocity & speed, 3 Bed elevation & delta, 4 Wetness & sediment, 5 Plan probe & gate

const vec3 SUN_DIR = normalize(vec3(0.58, 0.62, 0.53));
const float DOMAIN_HY_MIN = -1.6;
const float DOMAIN_HY_MAX = 4.4;

vec4 sampleSim(sampler2D ch, vec2 xz) {
    vec2 texSize = vec2(textureSize(ch, 0));
    vec2 uv = clamp(worldToSimUv(xz), vec2(0.0), vec2(1.0));
    vec2 st = uv * texSize - 0.5;
    ivec2 i0 = ivec2(floor(st));
    vec2 f = clamp(st - vec2(i0), 0.0, 1.0);
    ivec2 mx = ivec2(texSize) - 1;
    ivec2 p00 = clamp(i0, ivec2(0), mx);
    ivec2 p10 = clamp(i0 + ivec2(1, 0), ivec2(0), mx);
    ivec2 p01 = clamp(i0 + ivec2(0, 1), ivec2(0), mx);
    ivec2 p11 = clamp(i0 + ivec2(1, 1), ivec2(0), mx);
    vec4 a = mix(texelFetch(ch, p00, 0), texelFetch(ch, p10, 0), f.x);
    vec4 b = mix(texelFetch(ch, p01, 0), texelFetch(ch, p11, 0), f.x);
    return mix(a, b, f.y);
}

float terrainHeight(vec2 xz) {
    float b = sampleSim(iChannel0, xz).r;
    float micro = (inletFbm(xz * 1.9) - 0.5) * 0.025 * smoothstep(2.1, 3.0, abs(xz.x));
    return b + micro;
}

float sdStructure(vec3 p, out int matId) {
    matId = 0;
    // Dressed stone masonry cheek piers & sill apron anchored deep into the earth at x = 0
    float zSide = abs(p.z);
    vec3 qPier = vec3(p.x, p.y - 0.35, zSide - 4.35);
    float pier = sdRoundBox(qPier, vec3(1.22, 1.80, 1.32), 0.05);
    float apron = sdBox(p - vec3(0.0, -0.90, 0.0), vec3(1.25, 0.55, 3.12));
    float stone = min(pier, apron);

    // Steel sluice gantry frame & lift screw
    vec3 qPost = vec3(p.x, p.y - 1.40, zSide - 3.08);
    float post = sdBox(qPost, vec3(0.14, 1.85, 0.14));
    float beam = sdBox(p - vec3(0.0, 3.22, 0.0), vec3(0.22, 0.16, 3.35));
    float screw = sdCylinder(p - vec3(0.0, 2.35, 0.0), 1.35, 0.055);
    float cap = sdCylinder(p - vec3(0.0, 3.46, 0.0), 0.12, 0.24);
    float frame = min(min(post, beam), min(screw, cap));

    // Liftable steel sluice gate leaf
    float gBot = gateLeafBottomY(GATE_OPEN);
    float gMidY = gBot + 0.95;
    vec3 qGate = p - vec3(0.0, gMidY, 0.0);
    float leaf = sdBox(qGate, vec3(0.08, 0.95, 3.02));
    float rib = sdBox(vec3(abs(p.x) - 0.09, mod(p.y - gBot + 0.2, 0.45) - 0.225, p.z), vec3(0.035, 0.035, 2.98));
    rib = max(rib, abs(p.y - gMidY) - 0.88);
    float gate = min(leaf, rib);

    float d = stone;
    matId = 1;
    if (frame < d) { d = frame; matId = 2; }
    if (gate < d)  { d = gate;  matId = 3; }
    return d;
}

vec3 structureNormal(vec3 p) {
    const float e = 0.015;
    int m;
    vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * sdStructure(p + k.xyy * e, m) +
        k.yyx * sdStructure(p + k.yyx * e, m) +
        k.yxy * sdStructure(p + k.yxy * e, m) +
        k.xxx * sdStructure(p + k.xxx * e, m)
    );
}

vec3 terrainNormal(vec2 xz) {
    const float e = 0.16;
    float hL = terrainHeight(xz - vec2(e, 0.0));
    float hR = terrainHeight(xz + vec2(e, 0.0));
    float hB = terrainHeight(xz - vec2(0.0, e));
    float hT = terrainHeight(xz + vec2(0.0, e));
    return normalize(vec3(hL - hR, 2.0 * e, hB - hT));
}

vec3 waterNormal(vec2 xz, vec2 vel, float depth) {
    const float e = 0.18;
    vec4 sC = sampleSim(iChannel0, xz);
    float eC = (sC.g > 0.003) ? sC.r + sC.g : sC.r;
    vec4 sL = sampleSim(iChannel0, xz - vec2(e, 0.0));
    vec4 sR = sampleSim(iChannel0, xz + vec2(e, 0.0));
    vec4 sB = sampleSim(iChannel0, xz - vec2(0.0, e));
    vec4 sT = sampleSim(iChannel0, xz + vec2(0.0, e));
    // Clamp dry neighbors to center surface height to avoid normal spikes along wet-dry banks.
    float eL = (sL.g > 0.004) ? sL.r + sL.g : eC;
    float eR = (sR.g > 0.004) ? sR.r + sR.g : eC;
    float eB = (sB.g > 0.004) ? sB.r + sB.g : eC;
    float eT = (sT.g > 0.004) ? sT.r + sT.g : eC;
    vec3 n = vec3(eL - eR, 2.0 * e, eB - eT);
    float speed = length(vel);
    float rippleAmp = (0.002 + 0.009 * saturate(speed * 0.5)) * smoothstep(0.015, 0.14, depth);
    vec2 flowUv = xz - vel * (0.22 * iTime);
    vec2 warp = vec2(inletFbm(flowUv * 0.55 + 3.1), inletFbm(flowUv * 0.55 + 11.7)) - 0.5;
    vec2 wUv = flowUv + 0.35 * warp;
    vec4 w1 = waterWaveD(wUv, iTime * 1.3, vec2(0.92, 0.39), 1.35, rippleAmp * 0.55, max(depth, 0.08), 0.05);
    vec4 w2 = waterWaveD(wUv, iTime * 1.7, vec2(-0.48, 0.88), 0.78, rippleAmp * 0.45, max(depth, 0.08), 0.05);
    vec4 w3 = waterWaveD(wUv, iTime * 2.1, vec2(0.31, -0.95), 0.52, rippleAmp * 0.30, max(depth, 0.08), 0.05);
    vec4 w4 = waterWaveD(wUv, iTime * 2.5, vec2(-0.85, -0.52), 0.36, rippleAmp * 0.22, max(depth, 0.08), 0.05);
    n.x -= (w1.y + w2.y + w3.y + w4.y) * 0.55 + 0.018 * warp.x * smoothstep(0.02, 0.15, depth);
    n.z -= (w1.z + w2.z + w3.z + w4.z) * 0.55 + 0.018 * warp.y * smoothstep(0.02, 0.15, depth);
    return normalize(n);
}

vec3 shadeBedMaterial(vec3 p, vec3 n, vec4 st, float sunVis) {
    vec2 xz = p.xz;
    float bank = inletBankMask(xz);
    float baseBed = inletBed(xz);
    float delta = st.r - baseBed;
    float wet = st.a;

    vec3 mudCol = srgbToLinear(vec3(0.24, 0.21, 0.16));
    vec3 sandCol = srgbToLinear(vec3(0.56, 0.49, 0.36));
    vec3 marshCol = srgbToLinear(vec3(0.18, 0.27, 0.11));
    vec3 stoneCol = srgbToLinear(vec3(0.38, 0.37, 0.34));

    float grain = inletFbm(xz * 1.3);
    vec3 bedAlb = mix(mudCol, sandCol, smoothstep(0.35, 0.85, grain) * 0.55);
    float grassMask = smoothstep(0.45, 0.90, bank) * smoothstep(0.12, 0.42, st.r) * smoothstep(2.2, 3.5, abs(xz.x));
    bedAlb = mix(bedAlb, marshCol * (0.8 + 0.4 * grain), grassMask);

    // Subtle weir masonry blend
    float weirMask = 1.0 - smoothstep(1.3, 2.3, abs(xz.x));
    bedAlb = mix(bedAlb, stoneCol * (0.88 + 0.22 * inletNoise(xz * 3.0)), weirMask);

    // Erosion/deposition color cue when bed evolved
    bedAlb = mix(bedAlb, srgbToLinear(vec3(0.68, 0.58, 0.38)), smoothstep(0.015, 0.12, delta) * 0.65);
    bedAlb = mix(bedAlb, srgbToLinear(vec3(0.14, 0.13, 0.12)), smoothstep(0.015, 0.12, -delta) * 0.55);

    // Wetness darkens porous sediment and lowers roughness
    bedAlb *= mix(1.0, 0.46, wet);
    float rough = mix(0.88, 0.18, wet);
    rough = mix(rough, 0.92, grassMask * (1.0 - wet));

    vec3 skyFill = hemisphereLight(n, vec3(0.28, 0.42, 0.62), vec3(0.10, 0.09, 0.07));
    vec3 sunCol = vec3(2.4, 2.2, 1.9);
    vec3 direct = shadePBR(n, normalize(vec3(0.0, 1.0, 0.0)), SUN_DIR, bedAlb, rough, 0.0) * sunCol * sunVis;
    return bedAlb * skyFill + direct;
}

vec3 shadeStructure(vec3 p, vec3 rd, int matId) {
    vec3 n = structureNormal(p);
    vec3 v = -rd;
    vec3 alb;
    float rough = 0.65;
    float metal = 0.0;
    if (matId == 1) {
        // Ashlar masonry blocks + subtle tide waterline mark from TIDE_LEVEL
        float joints = smoothstep(0.02, 0.05, abs(fract(p.y * 2.2) - 0.5))
                     * smoothstep(0.02, 0.05, abs(fract((p.x + p.z) * 1.1) - 0.5));
        float blockNoise = inletNoise(p.xz * 3.2 + p.y * 2.0);
        alb = srgbToLinear(vec3(0.42, 0.41, 0.38)) * (0.82 + 0.24 * blockNoise) * (0.72 + 0.28 * joints);
        float tideMark = 1.0 - smoothstep(0.0, 0.04, abs(p.y - TIDE_LEVEL));
        if (p.x < -0.2 && abs(p.z) < 3.4) {
            alb = mix(alb, srgbToLinear(vec3(0.18, 0.48, 0.52)), tideMark * 0.55);
        }
        rough = 0.82;
    } else if (matId == 2) {
        alb = srgbToLinear(vec3(0.14, 0.17, 0.19));
        rough = 0.48;
        metal = 0.72;
    } else {
        alb = srgbToLinear(vec3(0.18, 0.24, 0.27));
        rough = 0.42;
        metal = 0.80;
    }
    vec3 skyFill = hemisphereLight(n, vec3(0.28, 0.42, 0.62), vec3(0.09, 0.09, 0.08));
    vec3 col = alb * (1.0 - metal * 0.6) * skyFill + shadePBR(n, v, SUN_DIR, alb, rough, metal) * vec3(2.3, 2.1, 1.85);
    return col;
}

float marchShadow(vec3 ro, vec3 rd) {
    float t = 0.12;
    float vis = 1.0;
    for (int i = 0; i < 18; i++) {
        vec3 p = ro + rd * t;
        if (abs(p.x) > 24.0 || abs(p.z) > 16.0 || p.y > 4.2) break;
        int m;
        float d = sdStructure(p, m);
        float hb = terrainHeight(p.xz);
        float h = min(d, p.y - hb);
        if (h < 0.01) return 0.15;
        vis = min(vis, 8.0 * h / t);
        t += clamp(h, 0.08, 0.65);
    }
    return clamp(vis, 0.15, 1.0);
}

vec3 debugColor(vec2 xz, vec4 st, vec4 dg) {
#if DEBUG_MODE == 1
    // Water depth & surface contour
    float h = st.g;
    float contour = 1.0 - smoothstep(0.01, 0.04, abs(fract((st.r + h) * 4.0) - 0.5));
    vec3 ramp = mix(vec3(0.06, 0.08, 0.12), vec3(0.05, 0.45, 0.72), smoothstep(0.0, 0.5, h));
    ramp = mix(ramp, vec3(0.25, 0.92, 0.85), smoothstep(0.5, 1.6, h));
    return mix(ramp, vec3(1.0), contour * step(0.005, h) * 0.35);
#elif DEBUG_MODE == 2
    // Velocity & speed
    vec2 v = dg.rg;
    float spd = length(v);
    vec3 dirCol = vec3(0.5 + 0.5 * clamp(v.x / 2.5, -1.0, 1.0),
                       0.5 + 0.5 * clamp(v.y / 2.5, -1.0, 1.0),
                       clamp(spd / 3.0, 0.0, 1.0));
    return mix(vec3(0.05, 0.06, 0.08), dirCol, smoothstep(0.005, 0.02, st.g));
#elif DEBUG_MODE == 3
    // Bed elevation & erosion delta
    float b = st.r;
    float delta = b - inletBed(xz);
    float contour = 1.0 - smoothstep(0.01, 0.04, abs(fract(b * 2.5) - 0.5));
    vec3 base = mix(vec3(0.12, 0.16, 0.24), vec3(0.65, 0.58, 0.42), saturate((b + 1.2) / 2.8));
    base = mix(base, vec3(0.95, 0.22, 0.12), smoothstep(0.01, 0.15, -delta));
    base = mix(base, vec3(0.15, 0.85, 0.95), smoothstep(0.01, 0.15, delta));
    return mix(base, vec3(0.05), contour * 0.35);
#elif DEBUG_MODE == 4
    // Wetness & sediment concentration
    float conc = (st.g > 0.005) ? saturate(st.b / max(st.g, 0.02) * 8.0) : 0.0;
    return vec3(conc * 1.1, 0.25 * st.a + 0.45 * conc, st.a);
#else
    return vec3(0.0);
#endif
}

vec3 renderPlanDiagnostic(vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec2 xz = mix(vec2(INLET_X_MIN, INLET_Z_MIN), vec2(INLET_X_MAX, INLET_Z_MAX), uv);
    vec4 st = sampleSim(iChannel0, xz);
    vec4 dg = sampleSim(iChannel1, xz);
    float zc = inletCenterZ(xz.x);
    vec3 col = mix(vec3(0.12, 0.14, 0.12), vec3(0.05, 0.38, 0.62), smoothstep(0.002, 0.8, st.g));
    col += vec3(0.85, 0.55, 0.15) * saturate(st.b * 25.0);
    // Centerline & weir markers
    float centerLine = 1.0 - smoothstep(0.12, 0.26, abs(xz.y - zc));
    col = mix(col, vec3(0.9, 0.9, 0.2), centerLine * 0.55);
    float gateLine = 1.0 - smoothstep(0.18, 0.35, abs(xz.x));
    vec3 gateCol = mix(vec3(0.95, 0.2, 0.2), vec3(0.2, 0.95, 0.4), GATE_OPEN);
    col = mix(col, gateCol, gateLine * step(abs(xz.y), 3.5));
    // 3 probes at x = 3, 10, 18
    for (int i = 0; i < 3; i++) {
        float px = (i == 0) ? 3.0 : ((i == 1) ? 10.0 : 18.0);
        float d = length(xz - vec2(px, inletCenterZ(px)));
        col = mix(col, vec3(1.0, 0.95, 0.95), 1.0 - smoothstep(0.45, 0.70, d));
    }
    // Top bar telemetry encoding GATE_OPEN, TIDE_LEVEL, BOUNDARY_MODE, SEDIMENT_RATE, INIT_MODE
    if (uv.y > 0.95) {
        float slot = uv.x * 5.0;
        float val = (slot < 1.0) ? GATE_OPEN
                  : (slot < 2.0) ? saturate((TIDE_LEVEL + 0.1) / 1.2)
                  : (slot < 3.0) ? BOUNDARY_MODE / 2.0
                  : (slot < 4.0) ? saturate(SEDIMENT_RATE / 2.0)
                  : INIT_MODE / 3.0;
        col = mix(vec3(0.08), vec3(0.3, 0.85, 0.7), step(fract(slot), val));
    }
    float spd = length(dg.rg);
    col += vec3(0.05, 0.12, 0.16) * saturate(spd * 0.25);
    return col;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
#if DEBUG_MODE == 5
    fragColor = vec4(linearToSrgb(tonemapAgX(renderPlanDiagnostic(fragCoord))), 1.0);
    return;
#endif
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(-14.5, 5.8, 11.8);
    vec3 ta = vec3(4.5, 0.25, -0.5);
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec3 rd = cameraRay(cam, uv, 1.85);

    vec3 horizonCol = simpleSky(normalize(vec3(rd.x, max(rd.y, 0.02), rd.z)), SUN_DIR);
    vec3 col = simpleSky(rd, SUN_DIR);
    // Exterior coastal marsh horizon for grazing downward rays beyond the sim domain
    if (rd.y < -0.002) {
        float tFlat = (0.55 - ro.y) / rd.y;
        if (tFlat > 0.0) {
            vec2 extXZ = ro.xz + rd.xz * tFlat;
            float grass = 0.75 + 0.35 * inletFbm(extXZ * 0.35);
            vec3 extMarsh = srgbToLinear(vec3(0.16, 0.23, 0.10)) * grass * 0.65;
            float distFade = exp(-0.012 * tFlat);
            col = mix(horizonCol, extMarsh, distFade);
        }
    }

    vec3 boxCenter = vec3(0.0, 0.5 * (DOMAIN_HY_MIN + DOMAIN_HY_MAX), 0.0);
    vec3 boxHalf = vec3(24.0, 0.5 * (DOMAIN_HY_MAX - DOMAIN_HY_MIN), 16.0);
    vec2 tb = iBox(ro - boxCenter, rd, boxHalf);
    if (tb.y > 0.0) {
        float tStart = max(tb.x, 0.001);
        float tEnd = tb.y;
        float t = tStart;
        int hitKind = 0; // 0=none, 1=terrain, 2=water, 3=structure, 4=cutaway wall
        int hitMat = 0;

        vec3 pEntry = ro + rd * tStart;
        vec4 stEntry = sampleSim(iChannel0, pEntry.xz);
        if (tb.x > 0.0 && pEntry.y < stEntry.r) {
            hitKind = 4;
        } else {
            for (int i = 0; i < 128; i++) {
                if (t > tEnd) break;
                vec3 p = ro + rd * t;
                vec4 st = sampleSim(iChannel0, p.xz);
                float hb = terrainHeight(p.xz);
                float dTerr = p.y - hb;
                float dWat = (st.g > 0.004) ? (p.y - (st.r + st.g)) : 1e5;
                int sm;
                float dStr = sdStructure(p, sm);

                float dMin = min(min(dTerr * 0.65, dWat * 0.72), dStr);
                if (dMin < 0.018) {
                    if (dStr <= dTerr * 0.65 && dStr <= dWat * 0.72) {
                        hitKind = 3; hitMat = sm;
                    } else if (dWat < dTerr) {
                        hitKind = 2;
                    } else {
                        hitKind = 1;
                    }
                    break;
                }
                t += clamp(dMin, 0.025, 0.90);
            }
            if (hitKind == 1 || hitKind == 2) {
                float tLo = max(tStart, t - 0.35), tHi = t;
                for (int j = 0; j < 5; j++) {
                    float tMid = 0.5 * (tLo + tHi);
                    vec3 pm = ro + rd * tMid;
                    vec4 stm = sampleSim(iChannel0, pm.xz);
                    float surf = (hitKind == 2 && stm.g > 0.004) ? (stm.r + stm.g) : terrainHeight(pm.xz);
                    if (pm.y > surf) tLo = tMid; else tHi = tMid;
                }
                t = 0.5 * (tLo + tHi);
            }
        }

        vec3 p = ro + rd * t;
        vec4 st = sampleSim(iChannel0, p.xz);
        vec4 dg = sampleSim(iChannel1, p.xz);

        if (hitKind == 4) {
            float strata = 0.85 + 0.15 * inletNoise(p.xz * 2.0 + p.y * 4.0);
            vec3 earth = srgbToLinear(vec3(0.11, 0.10, 0.09)) * strata;
            col = earth * (0.45 + 0.55 * max(dot(normalize(vec3(-sign(p.x) * step(23.9, abs(p.x)), 0.1, -sign(p.z) * step(15.9, abs(p.z)))), SUN_DIR), 0.0));
        } else if (hitKind == 1) {
#if DEBUG_MODE >= 1 && DEBUG_MODE <= 4
            col = debugColor(p.xz, st, dg);
#else
            vec3 n = terrainNormal(p.xz);
            float vis = marchShadow(p + n * 0.04, SUN_DIR);
            col = shadeBedMaterial(p, n, st, vis);
#endif
        } else if (hitKind == 3) {
#if DEBUG_MODE >= 1 && DEBUG_MODE <= 4
            col = shadeStructure(p, rd, hitMat) * 0.65;
#else
            col = shadeStructure(p, rd, hitMat);
#endif
        } else if (hitKind == 2) {
#if DEBUG_MODE >= 1 && DEBUG_MODE <= 4
            col = debugColor(p.xz, st, dg);
#else
            vec3 nw = waterNormal(p.xz, dg.rg, st.g);
            float cosI = max(dot(-rd, nw), 0.02);
            float F = fresnelDielectric(cosI, 1.0, 1.333);
            vec3 reflDir = reflect(rd, nw);
            vec3 reflCol = simpleSky(reflDir, SUN_DIR)
                         + specularGGX(nw, -rd, SUN_DIR, 0.04, vec3(0.02)) * vec3(2.8, 2.5, 2.1);

            vec3 refrDir = refract(rd, nw, 1.0 / 1.333);
            float pathLen = st.g / max(-refrDir.y, 0.22);
            vec3 bedPos = p + refrDir * pathLen;
            vec4 bedSt = sampleSim(iChannel0, bedPos.xz);
            vec3 bedN = terrainNormal(bedPos.xz);
            vec3 bedCol = shadeBedMaterial(bedPos, bedN, bedSt, 0.85);
            float caust = causticLace(bedPos.xz * 1.4, iTime * 1.2, 0.06);
            bedCol *= 1.0 + 0.45 * caust * exp(-0.8 * pathLen);

            float sedConc = (st.g > 0.005) ? saturate(st.b / max(st.g, 0.02) * (1.2 + 0.8 * SEDIMENT_RATE)) : 0.0;
            vec3 ext = mix(vec3(0.75, 0.28, 0.22), vec3(1.4, 1.5, 2.2), sedConc);
            vec3 trans = beerTransmittance(ext, pathLen);
            vec3 inScatter = mix(vec3(0.04, 0.16, 0.19), vec3(0.36, 0.28, 0.17), sedConc) * (1.0 - trans);
            vec3 refrCol = bedCol * trans + inScatter;

            // Bore & turbulence foam (fade cleanly at shoreline)
            float spd = length(dg.rg);
            float shoreAlpha = smoothstep(0.003, 0.032, st.g);
            float slopeFoam = smoothstep(0.22, 0.60, length(nw.xz));
            float velFoam = smoothstep(1.3, 2.8, spd) * smoothstep(0.015, 0.12, st.g);
            float foamTex = smoothstep(0.35, 0.72, inletFbm(p.xz * 2.2 - dg.rg * iTime * 0.4));
            float foam = saturate((0.55 * velFoam + 0.65 * slopeFoam) * (0.45 + 0.55 * foamTex)) * shoreAlpha;

            vec3 watCol = mix(refrCol, reflCol, F);
            watCol = mix(watCol, vec3(0.86, 0.90, 0.92), foam * 0.75);
            col = mix(bedCol, watCol, shoreAlpha);
#endif
        }

        if (hitKind != 0) {
            float fog = 1.0 - exp(-0.00025 * t * t);
            col = mix(col, horizonCol, fog * 0.55);
        }
    }

    // Keep discrete mode uniforms active across DEBUG_MODE 0 without visual shift.
    col += vec3(1e-6 * (BOUNDARY_MODE + INIT_MODE + SEDIMENT_RATE));

    col *= 1.05;
    col = tonemapAgX(col);
    col = linearToSrgb(col);
    fragColor = vec4(col, 1.0);
}
