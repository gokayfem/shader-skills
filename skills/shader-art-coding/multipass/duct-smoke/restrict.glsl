// Baffle-aware active-child restriction of fine residual r_f (iChannel0) -> coarse rhs_c.
// iChannel0 = fine residual (.r), iChannel1 = coarse mgMask[l+1], iChannel2 = fine mgMask[l]

bool restrictSameSide(vec2 pf, vec2 pc) {
    if (BAFFLE_LEN <= 0.005) return true;
    const vec2 nBaf = vec2(0.70710678, 0.70710678);
    const vec2 dirBaf = vec2(0.70710678, -0.70710678);
    float rTip = clamp(1.0 - BAFFLE_LEN, 0.44, 0.99);
    float rf = dot(pf - DUCT_BEND_CENTER, dirBaf);
    float rc = dot(pc - DUCT_BEND_CENTER, dirBaf);
    if (rf > rTip - 0.06 && rc > rTip - 0.06) {
        float sf = dot(pf - DUCT_BEND_CENTER, nBaf);
        float sc = dot(pc - DUCT_BEND_CENTER, nBaf);
        if (sf * sc < 0.0) return false;
    }
    return true;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 cSize = ivec2(iResolution.xy);
    vec4 mc = texelFetch(iChannel1, ij, 0);
    if (mc.a < 0.5 || mc.a > 1.5) {
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }

    ivec2 fineSize = textureSize(iChannel0, 0);
    vec2 pc = uvToDuct((vec2(ij) + 0.5) / vec2(cSize));
    ivec2 base = ij * 2;
    float sumR = 0.0;
    float count = 0.0;
    for (int dy = 0; dy < 2; dy++) {
        for (int dx = 0; dx < 2; dx++) {
            ivec2 f = clamp(base + ivec2(dx, dy), ivec2(0), fineSize - 1);
            float af = texelFetch(iChannel2, f, 0).a;
            if (af > 0.5 && af < 1.5) {
                vec2 pf = uvToDuct((vec2(f) + 0.5) / vec2(fineSize));
                if (restrictSameSide(pf, pc)) {
                    sumR += texelFetch(iChannel0, f, 0).r;
                    count += 1.0;
                }
            }
        }
    }
    float val = count > 0.5 ? (sumR / count) : 0.0;
    fragColor = vec4(val, 0.0, 0.0, 1.0);
}
