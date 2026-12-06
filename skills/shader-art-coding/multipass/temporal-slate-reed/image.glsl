// Image pass: Tonemapped output + DEBUG_MODE inspection for temporal-slate-reed.
// iChannel0 = Buffer C (accumulated HDR RGB, history age)
// iChannel1 = Buffer A (raw HDR RGB, primary depth)
// iChannel2 = Buffer B (featureId, expectedPrevDepth, prevTexUv.xy)
// iChannel3 = previous Buffer A (previous raw HDR RGB, previous depth)
#define DEBUG_MODE 0 // 0=accumulated, 1=raw, 2=motion, 3=featureId, 4=depth+reflDepth, 5=historyAge, 6=rejectionMask

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 px = ivec2(fragCoord);
    vec2 curUv = fragCoord / iResolution.xy;

    vec4 accumData = texelFetch(iChannel0, px, 0);
    vec4 rawData = texelFetch(iChannel1, px, 0);
    vec4 meta = texelFetch(iChannel2, px, 0);

    vec3 outCol;
#if DEBUG_MODE == 1
    outCol = linearToSrgb(tonemapAgX(rawData.rgb)) + ditherTPDF(fragCoord, iFrame);
#elif DEBUG_MODE == 2
    vec2 motion = meta.zw - curUv;
    vec2 enc = clamp(0.5 + motion * 18.0, 0.0, 1.0);
    float featTint = clamp(meta.x / 3.0, 0.0, 1.0);
    outCol = vec3(enc.x, enc.y, 0.25 + 0.65 * featTint);
#elif DEBUG_MODE == 3
    if (meta.x < 0.5) outCol = vec3(0.12, 0.26, 0.54);
    else if (meta.x < 1.5) outCol = vec3(0.46, 0.34, 0.22);
    else if (meta.x < 2.5) outCol = vec3(0.10, 0.68, 0.72);
    else outCol = vec3(0.28, 0.82, 0.24);
#elif DEBUG_MODE == 4
    TemporalCam tc = getTemporalCam();
    vec2 suv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 rd = cameraRay(tc.mat, suv, tc.focal);
    float primD = (rawData.a < 0.0) ? 1.0 : clamp(rawData.a / 12.0, 0.0, 1.0);
    float reflD = 0.0;
    if (meta.x > 1.5 && meta.x < 2.5) {
        HitInfo h = traceScene(tc.ro, rd, tc.animTime, true);
        if (h.feature == FEAT_WATER) {
            float curv;
            vec3 n = waterNormal(h.pos.xz, tc.animTime, curv);
            vec3 R = normalize(reflect(rd, n));
            HitInfo rh = traceScene(h.pos + vec3(0.0, 0.004, 0.0), R, tc.animTime, false);
            reflD = (rh.feature == FEAT_SKY) ? 0.95 : clamp(rh.t / 8.0, 0.0, 1.0);
        }
    }
    float validBit = (accumData.a > 1.5 || iFrame == 0) ? 1.0 : 0.0;
    outCol = vec3(primD, reflD, validBit);
#elif DEBUG_MODE == 5
    outCol = debugHeat(clamp((accumData.a - 1.0) / 31.0, 0.0, 1.0));
#elif DEBUG_MODE == 6
    bool rejected = (accumData.a <= 1.25);
    outCol = rejected ? vec3(0.95, 0.14, 0.36) : vec3(0.08, 0.26, 0.30);
#else
    outCol = linearToSrgb(tonemapAgX(accumData.rgb)) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(clamp(outCol, 0.0, 1.0), 1.0);
}
