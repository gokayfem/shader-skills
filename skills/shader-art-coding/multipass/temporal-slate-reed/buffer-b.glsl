// Buffer B: Per-feature ID (R), expected previous forward depth (G), and reprojected previous UV (BA).
// iChannel0 = current Buffer A, iChannel1 = previous Buffer A (for water surface disocclusion check).
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    TemporalCam tc = getTemporalCam();
    ivec2 size = ivec2(iResolution.xy);
    vec2 invSize = 1.0 / vec2(size);
    float aspect = iResolution.x / max(iResolution.y, 1.0);
    vec2 curJitter = temporalFrameJitter(iFrame);
    vec2 prevJitter = temporalFrameJitter(max(iFrame - 1, 0));
    vec2 uv = (2.0 * (fragCoord + curJitter) - iResolution.xy) / iResolution.y;
    vec3 rd = cameraRay(tc.mat, uv, tc.focal);
    HitInfo hit = traceScene(tc.ro, rd, tc.animTime, true);

    vec2 prevTexUv = vec2(-1.0);
    float expectedPrevDepth = -1.0;

    if (hit.feature == FEAT_SKY) {
        vec3 proj = temporalProjectDirection(rd, tc.prevMat, tc.prevFocal, aspect);
        prevTexUv = proj.xy - prevJitter * invSize;
        expectedPrevDepth = -1.0;
    } else if (hit.feature == FEAT_SLATE) {
        vec3 proj = temporalProjectUV(hit.pos, tc.prevRo, tc.prevMat, tc.prevFocal, aspect);
        prevTexUv = proj.xy - prevJitter * invSize;
        expectedPrevDepth = proj.z;
    } else if (hit.feature == FEAT_REED && hit.reedId >= 0) {
        // Foliage reprojection: evaluate previous-frame deformed world position.
        vec3 prevCenter = reedDeformedPoint(hit.reedId, hit.reedS, tc.prevAnimTime);
        vec3 prevPos = prevCenter + hit.reedLocalOffset;
        vec3 proj = temporalProjectUV(prevPos, tc.prevRo, tc.prevMat, tc.prevFocal, aspect);
        prevTexUv = proj.xy - prevJitter * invSize;
        expectedPrevDepth = proj.z;
    } else if (hit.feature == FEAT_WATER) {
        vec3 surfProj = temporalProjectUV(hit.pos, tc.prevRo, tc.prevMat, tc.prevFocal, aspect);
        vec2 surfUv = surfProj.xy - prevJitter * invSize;
        bool surfValid = temporalInBounds(surfUv);
        if (surfValid) {
            // Check nearest texel in prevBufferA (exact since buffer-a and buffer-b share curJitter)
            // so newly uncovered water pixels behind moving reeds immediately trigger disocclusion rejection.
            ivec2 sp = clamp(ivec2(floor(surfUv * vec2(size))), ivec2(0), size - 1);
            float pd = texelFetch(iChannel1, sp, 0).a;
            surfValid = temporalDepthValid(surfProj.z, pd, 0.06, 0.04);
        }
        if (surfValid) {
            float curv;
            vec3 n = waterNormal(hit.pos.xz, tc.animTime, curv);
            vec3 R = reflect(rd, n);
            R.y = max(R.y, 0.015);
            R = normalize(R);
            HitInfo refl = traceScene(hit.pos + vec3(0.0, 0.004, 0.0), R, tc.animTime, false);
            vec2 candUnjittered = surfProj.xy;
            bool isReflReed = false;
            if (refl.feature == FEAT_SKY) {
                candUnjittered = temporalReflectionValid(curv, 10.0, 0.08)
                    ? temporalProjectDirection(rd, tc.prevMat, tc.prevFocal, aspect).xy
                    : surfProj.xy;
            } else if (refl.feature == FEAT_REED && refl.reedId >= 0 && temporalReflectionValid(curv, refl.t, 0.08)) {
                vec3 prevReed = reedDeformedPoint(refl.reedId, refl.reedS, tc.prevAnimTime) + refl.reedLocalOffset;
                vec3 virtPrev = vec3(prevReed.x, -prevReed.y, prevReed.z);
                candUnjittered = temporalProjectUV(virtPrev, tc.prevRo, tc.prevMat, tc.prevFocal, aspect).xy;
                isReflReed = true;
            } else if (temporalReflectionValid(curv, refl.t, 0.08)) {
                vec3 virt = temporalVirtualReflectionHit(tc.ro, hit.pos, refl.t);
                candUnjittered = temporalProjectUV(virt, tc.prevRo, tc.prevMat, tc.prevFocal, aspect).xy;
            }
            vec2 candUv = candUnjittered - prevJitter * invSize;

            // Validate that candUv in the previous frame sampled the water plane (not a foreground reed/bank/sky).
            bool candOk = false;
            if (temporalInBounds(candUv)) {
                vec2 prevScreenUv = (candUnjittered * 2.0 - 1.0) * vec2(aspect, 1.0);
                vec3 prevRd = cameraRay(tc.prevMat, prevScreenUv, tc.prevFocal);
                if (prevRd.y < -1e-4) {
                    float tW = -tc.prevRo.y / prevRd.y;
                    if (tW > 0.0) {
                        float expZ = tW * dot(prevRd, tc.prevMat[2]);
                        ivec2 cp = clamp(ivec2(floor(candUv * vec2(size))), ivec2(0), size - 1);
                        float prevCandDepth = texelFetch(iChannel1, cp, 0).a;
                        if (temporalDepthValid(expZ, prevCandDepth, 0.08, 0.06)) {
                            prevTexUv = candUv;
                            expectedPrevDepth = expZ;
                            candOk = true;
                        }
                    }
                }
            }
            if (!candOk && !isReflReed) {
                prevTexUv = surfUv;
                expectedPrevDepth = surfProj.z;
            }
        }
    }

    fragColor = vec4(hit.feature, expectedPrevDepth, prevTexUv);
}
