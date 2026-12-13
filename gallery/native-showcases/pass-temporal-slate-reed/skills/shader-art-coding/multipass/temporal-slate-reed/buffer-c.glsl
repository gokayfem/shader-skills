// Buffer C: Temporal reprojection & accumulation (RGB = accumulated linear HDR, A = history age).
// iChannel0 = current Buffer A (raw RGB, depth)
// iChannel1 = previous Buffer C (accumulated RGB, age)
// iChannel2 = current Buffer B (featureId, expectedPrevDepth, prevTexUv.xy)
// iChannel3 = previous Buffer A (prev raw RGB, prevDepth)
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    TemporalCam tc = getTemporalCam();
    ivec2 px = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);

    vec4 curRaw = texelFetch(iChannel0, px, 0);
    vec4 meta = texelFetch(iChannel2, px, 0);
    vec2 prevUv = meta.zw;
    float expectedDepth = meta.y;

    bool reset = (tc.cut > 0.5 || iFrame == 0);
    bool inBounds = temporalInBounds(prevUv);

    vec3 histRGB = curRaw.rgb;
    float prevAge = 0.0;
    bool valid = false;

    if (!reset && inBounds) {
        vec2 fpos = prevUv * vec2(size) - 0.5;
        ivec2 base = ivec2(floor(fpos));
        vec2 frac = fpos - vec2(base);
        float wSum = 0.0;
        vec3 cSum = vec3(0.0);
        float aSum = 0.0;
        for (int dy = 0; dy <= 1; dy++) {
            for (int dx = 0; dx <= 1; dx++) {
                ivec2 sp = clamp(base + ivec2(dx, dy), ivec2(0), size - 1);
                float prevDepth = texelFetch(iChannel3, sp, 0).a;
                if (temporalDepthValid(expectedDepth, prevDepth, 0.06, 0.04)) {
                    float w = ((dx == 0) ? (1.0 - frac.x) : frac.x) * ((dy == 0) ? (1.0 - frac.y) : frac.y);
                    vec4 hTap = texelFetch(iChannel1, sp, 0);
                    cSum += hTap.rgb * w;
                    aSum += hTap.a * w;
                    wSum += w;
                }
            }
        }
        if (wSum > 1e-4) {
            histRGB = cSum / wSum;
            prevAge = aSum / wSum;
            valid = (prevAge >= 0.5);
        }
    }

    // 3x3 neighborhood variance clamping in compressed YCoCg space (relaxed when camera is still)
    if (valid) {
        vec3 m1 = vec3(0.0);
        vec3 m2 = vec3(0.0);
        for (int dy = -1; dy <= 1; dy++) {
            for (int dx = -1; dx <= 1; dx++) {
                vec3 tap = texelFetch(iChannel0, clamp(px + ivec2(dx, dy), ivec2(0), size - 1), 0).rgb;
                vec3 yc = temporalRgbToYCoCg(temporalToneCompress(tap));
                m1 += yc;
                m2 += yc * yc;
            }
        }
        vec3 meanY = m1 / 9.0;
        vec3 sigmaY = sqrt(max(m2 / 9.0 - meanY * meanY, vec3(0.0)));
        float gamma = (length(tc.ro - tc.prevRo) < 1e-5 && abs(tc.animTime - tc.prevAnimTime) < 1e-5) ? 4.0 : 1.35;
        vec3 histY = temporalRgbToYCoCg(temporalToneCompress(histRGB));
        vec3 clampedY = temporalClipVariance(histY, meanY, sigmaY, gamma);
        histRGB = temporalToneExpand(temporalYCoCgToRgb(clampedY));
    }

    float age = temporalHistoryAge(prevAge, valid, reset, 32.0);
    float alpha = temporalBlendWeight(age, HISTORY_BLEND, valid, reset);
    // Coverage can change inside a valid water footprint as ripples sweep
    // across the solar disk. Limit the persistence of those HDR outliers.
    if(valid && meta.x == FEAT_WATER){
        vec3 delta=abs(temporalToneCompress(histRGB)-temporalToneCompress(curRaw.rgb));
        float reactive=smoothstep(0.055,0.38,max(delta.r,max(delta.g,delta.b)));
        alpha=mix(alpha,1.0,reactive);
    }
    vec3 accum = mix(histRGB, curRaw.rgb, alpha);
    fragColor = vec4(accum, age);
}
