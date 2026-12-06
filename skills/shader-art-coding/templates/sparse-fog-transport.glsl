// Sparse volumetric transport: a sun shaft crossing two narrow fog strands separated by a wide empty gap.
// Compares brick-DDA ratio tracking, naive global-majorant ratio tracking, and deterministic fine-step quadrature.
// @render time=1.2
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6

#define DEBUG_MODE 0 // 0 final | 4 traversal cost | 5 optical depth | 6 estimator diff vs quadrature

const float TRANSPORT_MODE = 0.0; // 0 brick-DDA ratio tracking, 1 naive majorant ratio tracking, 2 quadrature
const float WORK_CAP = 64.0;      // finite step cap per tracking or quadrature ray
const float SIGMA_SCALE = 1.0;    // extinction scale multiplier
const float SHAFT_GAIN = 1.0;     // sun shaft intensity multiplier

const vec3  VOL_MIN = vec3(-2.4, -0.8, -1.2);
const vec3  VOL_MAX = vec3(2.4, 1.6, 1.2);
const ivec3 BRICK_DIMS = ivec3(16, 8, 8);
const float SIGMA_T_MAX = 6.5;
const vec3  SUN_DIR = normalize(vec3(-0.96, 0.25, -0.08));
const vec3  SHAFT_ORIGIN = vec3(-1.42, 0.62, -0.04);
const float SHAFT_RADIUS = 0.52;
const vec3  SUN_COLOR = vec3(7.2, 5.4, 3.6);
const float FLOOR_Y = -0.84;

vec2 strandCenter1(float y) {
    return vec2(-1.42 + 0.10 * (y - 0.50) + 0.08 * sin(2.1 * y + 0.5),
                -0.04 + 0.10 * sin(1.7 * y - 0.4));
}

vec2 strandCenter2(float y) {
    return vec2(1.42 + 0.10 * (y - 0.25) - 0.08 * sin(2.0 * y + 0.9),
                0.18 + 0.11 * cos(1.8 * y + 0.2));
}

float sparseFogDensityExact(vec3 p, float t) {
    if (any(lessThan(p, VOL_MIN)) || any(greaterThan(p, VOL_MAX))) return 0.0;
    float rad1 = 1.0 - smoothstep(0.04, 0.42, length(p.xz - strandCenter1(p.y)));
    float yWin1 = smoothstep(-0.60, -0.25, p.y) * (1.0 - smoothstep(1.05, 1.45, p.y));
    float rad2 = 1.0 - smoothstep(0.04, 0.42, length(p.xz - strandCenter2(p.y)));
    float yWin2 = smoothstep(-0.65, -0.30, p.y) * (1.0 - smoothstep(0.95, 1.35, p.y));
    float env = max(rad1 * yWin1, rad2 * yWin2);
    if (env <= 0.0) return 0.0;
    float phase = fract(t / 3.0);
    vec3 drift = 0.14 * vec3(cos(TAU * phase), 0.7 * sin(TAU * phase), sin(TAU * phase + 1.1));
    float n = fbm(p * 3.8 + drift, 3, 2.02, 0.5);
    float wisp = smoothstep(0.36, 0.72, 0.5 + 1.05 * n + 0.24 * (env - 0.5));
    return SIGMA_T_MAX * env * wisp;
}

float sparseFogDensity(vec3 p) {
    return sparseFogDensityExact(p, iTime) * SIGMA_SCALE;
}

float sparseBrickMajorant(ivec3 brick) {
    vec3 brickSize = (VOL_MAX - VOL_MIN) / vec3(BRICK_DIMS);
    vec3 bMin = VOL_MIN + vec3(brick) * brickSize;
    vec3 bMax = bMin + brickSize;
    if (bMax.y < -0.65 || bMin.y > 1.45) return 0.0;
    vec3 c = 0.5 * (bMin + bMax);
    float d1 = length(c.xz - strandCenter1(c.y));
    float d2 = length(c.xz - strandCenter2(c.y));
    if (min(d1, d2) > 0.74) return 0.0;
    return SIGMA_T_MAX * SIGMA_SCALE;
}

float sparseBrickDensity(vec3 p, ivec3 brick) {
    return sparseFogDensity(p);
}

// Radial beam profile around the sun shaft axis passing through SHAFT_ORIGIN along -SUN_DIR.
float sunShaftProfile(vec3 p) {
    vec3 rel = p - SHAFT_ORIGIN;
    vec3 perp = rel - dot(rel, SUN_DIR) * SUN_DIR;
    float r = length(perp);
    float edge = smoothstep(VOL_MIN.x, VOL_MIN.x + 0.55, p.x) * (1.0 - smoothstep(VOL_MAX.x - 0.45, VOL_MAX.x, p.x));
    return (1.0 - smoothstep(0.14 * SHAFT_RADIUS, SHAFT_RADIUS, r)) * edge;
}

// Deterministic fine-step quadrature reference for shadow or view transmittance.
float traceQuadrature(vec3 ro, vec3 rd, float tMax, int steps, out float opticalDepth, out int evals) {
    opticalDepth = 0.0;
    evals = 0;
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tMax);
    if (span.y <= span.x) return 1.0;
    float ds = (span.y - span.x) / float(max(steps, 1));
    float T = 1.0;
    for (int i = 0; i < 256; i++) {
        if (i >= steps) break;
        float t = span.x + (float(i) + 0.5) * ds;
        float sigma = sparseFogDensity(ro + rd * t);
        T = quadratureStep(opticalDepth, sigma, ds);
        evals += 1;
    }
    return T;
}

// Ratio tracking using a single global majorant (no empty-brick skipping).
float traceNaiveRatio(vec3 ro, vec3 rd, float tMax, int cap, vec2 seed,
                      out int evals, out int randomEvents, out int boundViolations, out int capExits) {
    evals = 0;
    randomEvents = 0;
    boundViolations = 0;
    capExits = 0;
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tMax);
    if (span.y <= span.x) return 1.0;
    float maj = max(SIGMA_T_MAX * SIGMA_SCALE, 1e-4);
    float t = span.x;
    float T = 1.0;
    for (int i = 0; i < 256; i++) {
        if (i >= cap) {
            capExits += 1;
            break;
        }
        float u = hash44(vec4(seed, float(iFrame % 1024), float(i))).x;
        t += deltaTrackFreeFlight(maj, u);
        if (t >= span.y) break;
        float sigma = sparseFogDensity(ro + rd * t);
        evals += 1;
        ratioTrackStep(T, sigma, maj, randomEvents, boundViolations);
        if (T < 0.002) {
            T = 0.0;
            break;
        }
    }
    return T;
}

// Ratio tracking accelerated with 3D DDA traversal and per-brick majorants.
float traceBrickRatio(vec3 ro, vec3 rd, float tMax, int cap, vec2 seed,
                      out int evals, out int randomEvents, out int boundViolations, out int capExits, out int skippedBricks) {
    evals = 0;
    randomEvents = 0;
    boundViolations = 0;
    capExits = 0;
    skippedBricks = 0;
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tMax);
    if (span.y <= span.x) return 1.0;

    ivec3 brick, stepDir;
    vec3 tNext, tDelta;
    brickDdaInit(ro, rd, span.x, VOL_MIN, VOL_MAX, BRICK_DIMS, brick, stepDir, tNext, tDelta);

    float t = span.x;
    float T = 1.0;
    int budget = cap;
    for (int iter = 0; iter < 64; iter++) {
        if (!brickInBounds(brick, BRICK_DIMS) || t >= span.y) break;
        float tExit = min(brickDdaNextT(tNext), span.y);
        float maj = sparseBrickMajorant(brick);
        if (maj <= 1e-6) {
            skippedBricks += 1;
            t = tExit;
        } else {
            for (int k = 0; k < 256; k++) {
                if (budget <= 0) {
                    capExits += 1;
                    return T;
                }
                budget -= 1;
                float u = hash44(vec4(seed, float(iFrame % 1024), float(iter * 64 + k))).y;
                t += deltaTrackFreeFlight(maj, u);
                if (t >= tExit) {
                    t = tExit;
                    break;
                }
                float sigma = sparseBrickDensity(ro + rd * t, brick);
                evals += 1;
                ratioTrackStep(T, sigma, maj, randomEvents, boundViolations);
                if (T < 0.002) return 0.0;
            }
        }
        brickDdaStep(brick, stepDir, tNext, tDelta);
    }
    return T;
}

float estimateShadow(vec3 p, vec2 seed, int mode, int cap,
                     inout int evals, inout int randomEvents, inout int boundViolations, inout int capExits, inout int skippedBricks) {
    int e = 0, r = 0, b = 0, c = 0, s = 0;
    float T = 1.0;
    if (mode == 2) {
        float od = 0.0;
        T = traceQuadrature(p, SUN_DIR, 12.0, cap, od, e);
    } else if (mode == 1) {
        T = traceNaiveRatio(p, SUN_DIR, 12.0, cap, seed, e, r, b, c);
    } else {
        T = traceBrickRatio(p, SUN_DIR, 12.0, cap, seed, e, r, b, c, s);
    }
    evals += e;
    randomEvents += r;
    boundViolations += b;
    capExits += c;
    skippedBricks += s;
    return T;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(0.08, 0.52, 4.05);
    mat3 cam = cameraMatrix(ro, vec3(0.0, 0.22, 0.0), 0.0);
    vec3 rd = cameraRay(cam, uv, 1.82);

    int mode = int(floor(TRANSPORT_MODE + 0.5));
    int cap = clamp(int(floor(WORK_CAP + 0.5)), 8, 256);

    // Deep twilight background with subtle directional sun scatter.
    float bgGrad = saturate(0.5 + 0.5 * rd.y);
    float sunGlow = pow(max(dot(rd, SUN_DIR), 0.0), 6.0);
    vec3 col = mix(vec3(0.015, 0.022, 0.036), vec3(0.048, 0.068, 0.105), bgGrad)
             + vec3(0.12, 0.08, 0.04) * sunGlow;
    float tFloor = iPlane(ro, rd, vec3(0.0, 1.0, 0.0), -FLOOR_Y);
    float tSceneMax = 30.0;

    int evals = 0, randomEvents = 0, boundViolations = 0, capExits = 0, skippedBricks = 0;

    if (tFloor > 0.0) {
        tSceneMax = tFloor;
        vec3 fp = ro + rd * tFloor;
        float distFade = slabTransmittance(0.022, tFloor);
        vec2 fw = vec2(tFloor * 0.005 / max(abs(rd.y), 0.12));
        float checker = filteredChecker(fp.xz / 0.30, fw);
        float gridLine = filteredGrid(fp.xz / 0.30, fw * 1.2, 14.0);
        vec3 floorAlbedo = mix(vec3(0.045, 0.052, 0.064), vec3(0.075, 0.086, 0.102), checker);
        floorAlbedo = mix(floorAlbedo, vec3(0.12, 0.14, 0.17), 0.35 * gridLine);
        float beam = sunShaftProfile(fp) * SHAFT_GAIN;
        float shadowT = 1.0;
        #if DEBUG_MODE != 5
        if (beam > 0.002) {
            // Average 4 stratified shadow rays inside the floor sun pool to keep stochastic variance low.
            float sSum = 0.0;
            for (int k = 0; k < 4; k++) {
                sSum += estimateShadow(fp + vec3(0.0, 0.01, 0.0), fragCoord + vec2(37.0 + 19.0 * float(k), 91.0 + 23.0 * float(k)),
                                       mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
            }
            shadowT = 0.25 * sSum;
        }
        #endif
        vec3 floorDirect = SUN_COLOR * max(SUN_DIR.y, 0.0) * (0.06 + 3.2 * beam * shadowT);
        vec3 floorAmbient = vec3(0.10, 0.14, 0.21);
        col = mix(col, floorAlbedo * (floorDirect + floorAmbient), distFade);
    }

    vec2 boxSpan = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tSceneMax);
    vec3 radiance = vec3(0.0);
    vec3 transmittance = vec3(1.0);
    float viewOpticalDepth = 0.0;

    if (boxSpan.y > boxSpan.x) {
        ivec3 brick, stepDir;
        vec3 tNext, tDelta;
        brickDdaInit(ro, rd, boxSpan.x, VOL_MIN, VOL_MAX, BRICK_DIMS, brick, stepDir, tNext, tDelta);

        float mu = dot(rd, SUN_DIR);
        float phase = 4.0 * PI * phaseDualHG(mu, 0.72, -0.20, 0.78);
        float jitter = interleavedGradientNoise(floor(fragCoord), iFrame);
        float t = boxSpan.x;
        const float DS = 0.055;

        for (int bIter = 0; bIter < 48; bIter++) {
            if (!brickInBounds(brick, BRICK_DIMS) || t >= boxSpan.y) break;
            float tExit = min(brickDdaNextT(tNext), boxSpan.y);
            float maj = sparseBrickMajorant(brick);
            if (maj <= 1e-6) {
                skippedBricks += 1;
                #if DEBUG_MODE != 5
                float seg = tExit - t;
                if (seg > 0.0) {
                    vec3 pm = ro + rd * (t + 0.5 * seg);
                    float shaft = sunShaftProfile(pm) * SHAFT_GAIN;
                    if (shaft > 0.01) {
                        float g0 = estimateShadow(pm, fragCoord + vec2(float(bIter) * 13.0, 5.0),
                                                  mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                        float g1 = estimateShadow(pm, fragCoord + vec2(float(bIter) * 13.0 + 41.0, 17.0),
                                                  mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                        vec3 airScatter = SUN_COLOR * (0.032 * shaft * 0.5 * (g0 + g1) * (0.4 + 0.6 * phase));
                        radiance += transmittance * airScatter * seg;
                    }
                }
                #endif
                t = tExit;
            } else {
                float tCur = t + jitter * min(DS, 0.5 * (tExit - t));
                for (int sIter = 0; sIter < 24; sIter++) {
                    if (tCur >= tExit) break;
                    float stepLen = min(DS, tExit - tCur);
                    vec3 p = ro + rd * (tCur + 0.5 * stepLen);
                    float sigma = sparseBrickDensity(p, brick);
                    evals += 1;
                    #if DEBUG_MODE == 5
                    viewOpticalDepth += sigma * stepLen;
                    #else
                    float shaft = sunShaftProfile(p) * SHAFT_GAIN;
                    if (sigma > 0.001) {
                        viewOpticalDepth += sigma * stepLen;
                        float shadowT = estimateShadow(p, fragCoord + vec2(float(bIter * 29 + sIter * 7), 19.0),
                                                       mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                        vec3 sunTerm = SUN_COLOR * phase * (0.16 + 2.15 * shaft) * shadowT;
                        vec3 ambientTerm = mix(vec3(0.05, 0.08, 0.13), vec3(0.15, 0.21, 0.30),
                                               saturate((p.y - VOL_MIN.y) / (VOL_MAX.y - VOL_MIN.y)));
                        volumeStep(radiance, transmittance, vec3(sigma), sigma * (sunTerm + ambientTerm), stepLen);
                        if (transmittance.x < 0.015) break;
                    } else if (shaft > 0.01) {
                        float airShadow = estimateShadow(p, fragCoord + vec2(float(bIter * 29 + sIter * 7) + 53.0, 29.0),
                                                         mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                        vec3 airScatter = SUN_COLOR * (0.032 * shaft * airShadow * (0.4 + 0.6 * phase));
                        radiance += transmittance * airScatter * stepLen;
                    }
                    #endif
                    tCur += stepLen;
                }
                t = tExit;
                if (transmittance.x < 0.015) break;
            }
            brickDdaStep(brick, stepDir, tNext, tDelta);
        }
    }

#if DEBUG_MODE == 4
    vec3 heat = debugHeat(float(evals) / 140.0);
    if (boundViolations > 0) heat = vec3(1.0, 0.0, 0.2);
    else if (capExits > 0) heat = mix(heat, vec3(0.2, 0.9, 1.0), 0.55);
    return heat;
#elif DEBUG_MODE == 5
    float opacity = 1.0 - exp(-viewOpticalDepth);
    float depthNorm = 1.0 - exp(-0.45 * viewOpticalDepth);
    vec3 backdrop = mix(vec3(0.03, 0.045, 0.07), vec3(0.05, 0.08, 0.12), saturate(0.5 + 0.5 * rd.y));
    if (boxSpan.y > boxSpan.x) backdrop += vec3(0.03, 0.04, 0.06);
    vec3 odColor = mix(vec3(0.08, 0.45, 0.78), vec3(1.0, 0.88, 0.55), depthNorm);
    return mix(backdrop, odColor, opacity);
#elif DEBUG_MODE == 6
    vec2 shaftHit = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, 30.0);
    if (shaftHit.y <= shaftHit.x) return vec3(0.04, 0.05, 0.08);
    float odRef = 0.0;
    int eRef = 0;
    float tRef = traceQuadrature(ro, rd, 30.0, 96, odRef, eRef);
    float tEst = exp(-viewOpticalDepth);
    if (mode != 2) {
        int eEst = 0, rEst = 0, bEst = 0, cEst = 0, sEst = 0;
        if (mode == 1) tEst = traceNaiveRatio(ro, rd, 30.0, cap, fragCoord + vec2(3.0, 11.0), eEst, rEst, bEst, cEst);
        else tEst = traceBrickRatio(ro, rd, 30.0, cap, fragCoord + vec2(3.0, 11.0), eEst, rEst, bEst, cEst, sEst);
        boundViolations += bEst;
        capExits += cEst;
    }
    float diff = abs(tEst - tRef);
    vec3 vis = mix(vec3(0.05, 0.07, 0.11), vec3(0.95, 0.72, 0.15), saturate(diff * 8.0));
    if (boundViolations > 0) vis = vec3(1.0, 0.05, 0.15);
    return vis;
#endif

    return col * transmittance + radiance;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = renderScene(fragCoord);
#if DEBUG_MODE == 0
    col = linearToSrgb(tonemapAgX(col * 1.15)) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
