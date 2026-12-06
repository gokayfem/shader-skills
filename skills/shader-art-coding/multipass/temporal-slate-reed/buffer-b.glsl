// Buffer B: Per-feature ID (R), expected previous forward depth (G), and reprojected previous UV (BA).
// iChannel0 = current Buffer A, iChannel1 = previous Buffer A (for water surface disocclusion check).
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    TemporalCam tc = getTemporalCam();
    ivec2 size = ivec2(iResolution.xy);
    float aspect = iResolution.x / max(iResolution.y, 1.0);
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 rd = cameraRay(tc.mat, uv, tc.focal);
    HitInfo hit = traceScene(tc.ro, rd, tc.animTime, true);

    vec2 prevTexUv = vec2(-1.0);
    float expectedPrevDepth = -1.0;

    if (hit.feature == FEAT_SKY) {
        vec3 proj = temporalProjectDirection(rd, tc.prevMat, tc.prevFocal, aspect);
        prevTexUv = proj.xy;
        expectedPrevDepth = -1.0;
    } else if (hit.feature == FEAT_SLATE) {
        vec3 proj = temporalProjectUV(hit.pos, tc.prevRo, tc.prevMat, tc.prevFocal, aspect);
        prevTexUv = proj.xy;
        expectedPrevDepth = proj.z;
    } else if (hit.feature == FEAT_REED && hit.reedId >= 0) {
        // Foliage reprojection: evaluate previous-frame deformed world position.
        vec3 prevCenter = reedDeformedPoint(hit.reedId, hit.reedS, tc.prevAnimTime);
        vec3 prevPos = prevCenter + hit.reedLocalOffset;
        vec3 proj = temporalProjectUV(prevPos, tc.prevRo, tc.prevMat, tc.prevFocal, aspect);
        prevTexUv = proj.xy;
        expectedPrevDepth = proj.z;
    } else if (hit.feature == FEAT_WATER) {
        vec3 surfProj = temporalProjectUV(hit.pos, tc.prevRo, tc.prevMat, tc.prevFocal, aspect);
        bool surfValid = temporalInBounds(surfProj.xy);
        if (surfValid) {
            // Reject water pixel if it was occluded by a foreground reed or bank last frame.
            ivec2 sp = clamp(ivec2(floor(surfProj.xy * vec2(size))), ivec2(0), size - 1);
            float prevSurfDepth = texelFetch(iChannel1, sp, 0).a;
            surfValid = temporalDepthValid(surfProj.z, prevSurfDepth, 0.06, 0.04);
        }
        if (surfValid) {
            float curv;
            vec3 n = waterNormal(hit.pos.xz, tc.animTime, curv);
            vec3 R = reflect(rd, n);
            R.y = max(R.y, 0.015);
            R = normalize(R);
            HitInfo refl = traceScene(hit.pos + vec3(0.0, 0.004, 0.0), R, tc.animTime, false);
            if (refl.feature == FEAT_SKY) {
                prevTexUv = temporalReflectionValid(curv, 10.0, 0.08)
                    ? temporalProjectDirection(rd, tc.prevMat, tc.prevFocal, aspect).xy
                    : surfProj.xy;
            } else if (refl.feature == FEAT_REED && refl.reedId >= 0 && temporalReflectionValid(curv, refl.t, 0.08)) {
                vec3 prevReed = reedDeformedPoint(refl.reedId, refl.reedS, tc.prevAnimTime) + refl.reedLocalOffset;
                vec3 virtPrev = vec3(prevReed.x, -prevReed.y, prevReed.z);
                prevTexUv = temporalProjectUV(virtPrev, tc.prevRo, tc.prevMat, tc.prevFocal, aspect).xy;
            } else if (temporalReflectionValid(curv, refl.t, 0.08)) {
                vec3 virt = temporalVirtualReflectionHit(tc.ro, hit.pos, refl.t);
                prevTexUv = temporalProjectUV(virt, tc.prevRo, tc.prevMat, tc.prevFocal, aspect).xy;
            } else {
                prevTexUv = surfProj.xy;
            }
            // Validate that prevTexUv in the previous frame actually sampled the water plane (not foreground reed/bank/sky).
            vec2 prevScreenUv = (prevTexUv * 2.0 - 1.0) * vec2(aspect, 1.0);
            vec3 prevRd = cameraRay(tc.prevMat, prevScreenUv, tc.prevFocal);
            if (prevRd.y < -1e-4) {
                float tW = -tc.prevRo.y / prevRd.y;
                expectedPrevDepth = (tW > 0.0) ? (tW * dot(prevRd, tc.prevMat[2])) : -1.0;
            } else {
                prevTexUv = vec2(-1.0);
                expectedPrevDepth = -1.0;
            }
        }
    }

    fragColor = vec4(hit.feature, expectedPrevDepth, prevTexUv);
}
