// An aperture measured in the plane normal to the shaft. All rays parallel
// to SUN_DIR see the same slit pattern. The moving shutter rotates about that axis.
float aperture(vec3 p, float cycle) {
    vec3 across = normalize(vec3(SUN_DIR.y,-SUN_DIR.x,0.0));
    float roll = 0.06*sin(cycle);
    float h = dot(p-SHAFT_ORIGIN, across*cos(roll)+cross(SUN_DIR,across)*sin(roll));
    float broad = exp(-95.0*(h+0.046)*(h+0.046));
    float slits = exp(-1850.0*(h-0.113)*(h-0.113))
                + 0.58*exp(-8400.0*(h-0.163)*(h-0.163))
                + 0.70*exp(-2850.0*(h+0.205)*(h+0.205));
    return sunShaftProfile(p)*(0.12 + 1.7*broad + 2.2*slits);
}

// Periodic material coordinates: a rising helix, distorted at three scales.
// Only scattering changes. Both shadow and camera extinction use unmodified sigma.
float veil(vec3 p, float cycle) {
    vec2 c = strandCenter1(p.y,TAU*0.4);
    if (p.x>0.0) c = strandCenter2(p.y,TAU*0.4);
    float z = p.z-c.y;
    float x = p.x-c.x + sign(p.x)*0.32*z;
    float y = p.y+0.09*z;
    float a = 5.2*y-cycle + 2.4*x + sign(p.x);
    vec3 q = vec3(x*3.1 + 0.17*sin(3.6*y-cycle), 0.57*cos(a), 0.57*sin(a));
    q += vec3(6.1*sign(p.x),0.43*y,0.35*z);
    float curl = gradientNoise(q*1.55);
    vec3 v = q + vec3(0.52,-0.29,0.42)*curl;
    float roll = gradientNoise(v*3.2);
    v += vec3(0.16,0.15,-0.06)*roll;
    float ridge = gradientNoise(v*2.1) + 0.26*gradientNoise(v*6.4) + 0.10*gradientNoise(v*14.0);
    return 0.015 + 0.24*smoothstep(-0.08,0.18,ridge) + 0.745*exp(-23.0*abs(ridge));
}

// Thin layers of drifting particles. Intersect in world space before projecting
// into cells. Centre offset + orbit + kernel support fit within each cell.
vec3 dust(vec3 ro, vec3 rd, float cycle, float stopT, float firstT, float lastT, float T) {
    vec3 sum = vec3(0.0);
    for (int i=0; i<6; ++i) {
        float layer = float(i);
        float t = (ro.z + 0.38 - 0.16*layer)/max(0.001,-rd.z);
        if (t >= stopT) continue;
        vec3 p = ro + rd*t;
        float size = 0.059 + layer*0.006;
        vec2 pos = p.xy/size;
        vec2 id = floor(pos);
        vec3 r = hash33(vec3(id, layer+29.0));
        float a = cycle + 6.283185*r.z + 2.2*p.z;
        vec2 center = 0.5 + (r.xy-0.5)*0.52 + vec2(0.09*cos(a),0.10*sin(a));
        vec2 delta = (fract(pos)-center)*size;
        float radius = 0.0013 + 0.0019*r.z*r.z;
        float variance = radius*radius + pow(t/(2.93*iResolution.y),2.0);
        float energy = radius*radius/variance*exp(-dot(delta,delta)/variance);
        energy *= 1.0-smoothstep(0.095,0.135,length(delta)/size);
        float visibility = lastT>firstT ? mix(1.0,T,smoothstep(firstT,lastT,t)) : 1.0;
        float lit = aperture(p,cycle)*SHAFT_GAIN;
        sum += energy*visibility*(vec3(0.010,0.023,0.037)*exp(-2.2*abs(p.y))
                           + vec3(2.1,1.15,0.35)*lit)*smoothstep(0.38,0.96,r.x);
    }
    return sum;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float orbit = TAU * fract(iTime / 3.0);
    vec3 ro = vec3(0.46*sin(orbit), 0.63 + 0.09*cos(orbit), 4.05);
    mat3 cam = cameraMatrix(ro, vec3(0.0, 0.22, 0.0), 0.0);
    vec3 rd = cameraRay(cam, uv, 2.93);

    int mode = int(floor(TRANSPORT_MODE + 0.5));
    int cap = clamp(int(floor(WORK_CAP + 0.5)), 8, 256);
    int zero = min(iFrame, 0);

    float haze = exp(-5.0*abs(rd.y+0.08));
    vec3 col = vec3(0.0009,0.0022,0.005) + vec3(0.004,0.014,0.024)*haze;
    col += vec3(0.046,0.014,0.002)*exp(-4.7*length(rd.xy-vec2(-0.60,0.12)));
    float tFloor = iPlane(ro, rd, vec3(0.0,1.0,0.0), -FLOOR_Y);
    float tSceneMax = tFloor > 0.0 ? tFloor : 30.0;
    int evals = 0, randomEvents = 0, boundViolations = 0, capExits = 0, skippedBricks = 0;
    if (tFloor > 0.0) {
        vec3 fp = ro + rd*tFloor;
        vec2 fw = vec2(2.0*tFloor/(2.93*iResolution.y*max(abs(rd.y),0.03)));
        float seam = filteredGrid(fp.xz/0.30,fw/0.30,22.0);
        float tile = mix(hash12(floor(fp.xz/0.30)),0.5,smoothstep(0.025,0.095,fw.y));
        float rough = fbm(fp.xz*vec2(6.0,38.0),4,2.1,0.55);
        float polish = smoothstep(-0.36,0.4,fbm(fp.xz*vec2(3.0,9.0),3,2.2,0.6));
        vec3 stone = vec3(0.006,0.013,0.02)*(0.40+0.46*tile+0.32*rough);
        // Broad rough-surface lobes under the two suspended columns.
        vec3 mirrorDir = reflect(rd,vec3(0.0,1.0,0.0));
        vec3 hit = fp + mirrorDir*(fp.z/max(0.001,-mirrorDir.z));
        float m = abs(hit.x)-1.39+0.14*rough;
        float lobe = exp(-m*m*9.0-2.9*abs(hit.y+0.12))*smoothstep(-0.2,0.3,fp.z);
        vec3 spill = mix(vec3(0.10,0.44,0.74),vec3(1.6,0.54,0.11),smoothstep(0.2,1.8,fp.x));
        stone += spill*lobe*polish*exp(2.4*rough);
        stone += vec3(0.14,0.06,0.018)*exp(-1.6*length(fp.xz-vec2(2.2,0.0)))*SHAFT_GAIN;
        stone *= 1.0-0.80*seam;
        col = mix(col,stone,exp(-0.009*tFloor*tFloor));
    }

    vec2 boxSpan = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tSceneMax);
    vec3 radiance = vec3(0.0);
    vec3 transmittance = vec3(1.0);
    float viewOpticalDepth = 0.0;
    float tFogFirst = 1e9;
    float tFogLast = -1.0;

    if (boxSpan.y > boxSpan.x) {
        ivec3 brick, stepDir;
        vec3 tNext, tDelta;
        brickDdaInit(ro, rd, boxSpan.x, VOL_MIN, VOL_MAX, BRICK_DIMS, brick, stepDir, tNext, tDelta);

        float mu = dot(rd, SUN_DIR);
        float phase = 4.0 * PI * phaseDualHG(mu, 0.72, -0.20, 0.78);
        float jitter = interleavedGradientNoise(floor(fragCoord), 0);
        float t = boxSpan.x;


        for (int bIter = zero; bIter < 32; bIter++) {
            if (!brickInBounds(brick, BRICK_DIMS) || t >= boxSpan.y) break;
            float tExit = min(brickDdaNextT(tNext), boxSpan.y);
            float maj = sparseBrickMajorant(brick);
            if (maj <= 1e-6) {
                skippedBricks += 1;
                t = tExit;
            } else {
                // Stratify inside each segment without losing its prefix at a brick boundary.
                float tCur = t;
                const float pitch = 0.017;
                for (int sIter = zero; sIter < 32; sIter++) {
                    if (tCur >= tExit) break;
                    float stepLen = min(pitch, tExit - tCur);
                    float tMid = tCur + (0.45 + 0.10*jitter)*stepLen;
                    vec3 p = ro + rd * tMid;
                    float sigma = sparseBrickDensity(p, brick);
                    evals += 1;
                    #if DEBUG_MODE == 5 || DEBUG_MODE == 6
                    viewOpticalDepth += sigma * stepLen;
                    #else
                    if (sigma > 0.001) {
                        tFogFirst = min(tFogFirst, tMid);
                        tFogLast = max(tFogLast, tMid);
                        viewOpticalDepth += sigma * stepLen;
                        float shaft = aperture(p,orbit) * SHAFT_GAIN;
                        vec2 fSeed = fragCoord + vec2(float(bIter * 29 + sIter * 7), 19.0);
                        float shadowT = estimateShadow(p, fSeed, mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                        if (mode != 2 && shaft > 0.05) {
                            shadowT = 0.5 * (shadowT + estimateShadow(p, fSeed + vec2(17.0, 31.0),
                                                                      mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks));
                        }
                        float fold = veil(p,orbit);
                        vec3 sunTerm = vec3(14.5,5.2,0.98)*phase*(0.042+2.7*shaft)*shadowT;
                        float flank = p.x < 0.0 ? -1.37-p.x : p.x-1.40;
                        vec3 ambientTerm = vec3(0.27,1.27,2.48)*(0.63+0.48*p.y)*exp(2.4*flank);
                        sunTerm *= fold;
                        ambientTerm *= fold;
                        volumeStep(radiance, transmittance, vec3(sigma), sigma * (sunTerm + ambientTerm), stepLen);
                        if (transmittance.x < 0.015) break;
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

#if DEBUG_MODE == 0
    // Decoupled smooth multi-substep crepuscular sun shaft across the beam cylinder (zero brick-grid lines).
    vec2 cylSpan = shaftCylinderBounds(ro, rd);
    if (cylSpan.y > cylSpan.x) {
        float tB0 = max(cylSpan.x, 0.0);
        float tB1 = min(cylSpan.y, tSceneMax);
        if (tB1 > tB0) {
            const int BEAM_STEPS = 24;
            float dsBeam = (tB1 - tB0) / float(BEAM_STEPS);
            float beamJitter = interleavedGradientNoise(floor(fragCoord) + vec2(11.0, 29.0), 0);
            float mu = dot(rd, SUN_DIR);
            float beamPhase = 4.0 * PI * phaseDualHG(mu, 0.72, -0.20, 0.78);
            int bE = 0, bR = 0, bB = 0, bC = 0, bS = 0;
            for (int k = zero; k < BEAM_STEPS; k++) {
                float tb = tB0 + (float(k) + 0.5 + 0.25 * (beamJitter - 0.5)) * dsBeam;
                vec3 pb = ro + rd * tb;
                float shaft = aperture(pb,orbit) * SHAFT_GAIN;
                if (shaft > 0.004) {
                    vec2 bSeed = fragCoord + vec2(float(k) * 23.0 + 71.0, 13.0);
                    float s0 = estimateShadow(pb, bSeed, mode, cap, bE, bR, bB, bC, bS);
                    float s1 = (mode == 2) ? s0 : estimateShadow(pb, bSeed + vec2(17.0, 31.0), mode, cap, bE, bR, bB, bC, bS);
                    float beamShadow = 0.5 * (s0 + s1);
                    // Low-order indirect fill in the air behind a strand.
                    beamShadow = 0.12 + 0.88*beamShadow;
                    float viewT = (tFogLast > tFogFirst)
                        ? mix(1.0, transmittance.x, smoothstep(tFogFirst, tFogLast, tb))
                        : 1.0;
                    vec3 airScatter = vec3(9.2,3.1,0.57) * (0.069 * shaft * beamShadow * (0.4 + 0.6 * beamPhase));
                    radiance += viewT * airScatter * dsBeam;
                }
            }
        }
    }
#elif DEBUG_MODE == 4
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
    float tRef = traceQuadrature(ro, rd, 30.0, 64, odRef, eRef);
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

    radiance += dust(ro,rd,orbit,tSceneMax,tFogFirst,tFogLast,transmittance.x);
    return col * transmittance + radiance;
}
