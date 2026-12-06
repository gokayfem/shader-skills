// Baffle-aware masked bilinear prolongation: p_f += P(e_c).
// Prevents interpolating coarse corrections across solid walls or the interior baffle.
// iChannel0 = fine p, iChannel1 = coarse e_c, iChannel2 = fine mgMask[l], iChannel3 = coarse mgMask[l+1]

bool sameBaffleSide(vec2 pf, vec2 pc) {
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
    ivec2 fSize = ivec2(iResolution.xy);
    vec4 mf = texelFetch(iChannel2, ij, 0);
    if (mf.a < 0.5 || mf.a > 1.5) {
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }

    float pF = texelFetch(iChannel0, ij, 0).r;
    ivec2 cSize = textureSize(iChannel1, 0);
    vec2 pf = uvToDuct((vec2(ij) + 0.5) / vec2(fSize));
    vec2 pos = (vec2(ij) + 0.5) * 0.5 - 0.5;
    ivec2 i0 = ivec2(floor(pos));
    vec2 f = pos - vec2(i0);

    float acc = 0.0;
    float wSum = 0.0;
    for (int dy = 0; dy <= 1; dy++) {
        float wy = dy == 0 ? (1.0 - f.y) : f.y;
        for (int dx = 0; dx <= 1; dx++) {
            float wx = dx == 0 ? (1.0 - f.x) : f.x;
            ivec2 c = i0 + ivec2(dx, dy);
            if (c.x >= 0 && c.x < cSize.x && c.y >= 0 && c.y < cSize.y) {
                float ac = texelFetch(iChannel3, c, 0).a;
                if (ac > 0.5 && ac < 1.5) {
                    vec2 pc = uvToDuct((vec2(c) + 0.5) / vec2(cSize));
                    if (sameBaffleSide(pf, pc)) {
                        float w = wx * wy;
                        acc += w * texelFetch(iChannel1, c, 0).r;
                        wSum += w;
                    }
                }
            }
        }
    }

    float corr = wSum > 1e-6 ? (acc / wSum) : 0.0;
    fragColor = vec4(pF + corr, 0.0, 0.0, 1.0);
}
