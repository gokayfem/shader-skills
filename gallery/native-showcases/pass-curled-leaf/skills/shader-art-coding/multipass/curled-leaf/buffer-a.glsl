// GPU procedural baker for curled-leaf directional irradiance transfer (512 x 64 RGBA16F).
// Packs colored indirect crease-bounce irradiance in .rgb and scalar direct self-shadowed irradiance in .a
// across real Spherical Harmonics basis index shIdx in 0..15 for front (side=0) and back (side=1).
// Storing direct-shadow and colored bounce in separate channels prevents direct-shadow Gibbs negative lobes
// from cancelling chlorophyll-green indirect bounce deep inside the shadowed fold under grazing light.

float evalSHBasisIndex(vec3 d, int idx) {
    vec4 b0, b1, b3a;
    float b2;
    vec3 b3b;
    shBasisL2(d, b0, b1, b2);
    if (idx < 4) return idx == 0 ? b0.x : (idx == 1 ? b0.y : (idx == 2 ? b0.z : b0.w));
    if (idx < 8) return idx == 4 ? b1.x : (idx == 5 ? b1.y : (idx == 6 ? b1.z : b1.w));
    if (idx == 8) return b2;
    shBasisL3(d, b3a, b3b);
    if (idx < 13) return idx == 9 ? b3a.x : (idx == 10 ? b3a.y : (idx == 11 ? b3a.z : b3a.w));
    return idx == 13 ? b3b.x : (idx == 14 ? b3b.y : b3b.z);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 px = ivec2(fragCoord);
    if (px.x >= 512 || px.y >= 64) {
        fragColor = vec4(0.0, 0.0, 0.0, 0.0);
        return;
    }
    int shIdx = px.x / 32;
    int iu = px.x % 32;
    int side = px.y / 32;
    int iv = px.y % 32;

    float u = (float(iu) + 0.5) / 32.0;
    float v = -1.0 + 2.0 * (float(iv) + 0.5) / 32.0;
    vec3 p = leafPos(u, v);
    vec3 nFront = leafNormal(u, v);
    vec3 nBack = -nFront;

    // Pre-trace 16 deterministic stratified cosine-weighted hemisphere bounce hits on the front crease ONCE per texel.
    // Smooth shared orientation avoids per-texel MC blotchiness in the baked SH atlas.
    const int N_BOUNCE = 16;
    const float GOLDEN = 2.39996323;
    vec3 hitPos[N_BOUNCE];
    vec3 hitNorm[N_BOUNCE];
    vec3 hitRhoF[N_BOUNCE];
    vec3 hitRhoB[N_BOUNCE];
    vec3 hitTau[N_BOUNCE];
    int hitFrontFlag[N_BOUNCE];
    int nHits = 0;

    if (side == 0) {
        vec3 tF, bF;
        leafTangentBasis(nFront, tF, bF);
        for (int i = 0; i < N_BOUNCE; i++) {
            float u1 = (float(i) + 0.5) / float(N_BOUNCE);
            float phiH = float(i) * GOLDEN + 0.37;
            float r = sqrt(u1);
            vec3 rdH = tF * (r * cos(phiH)) + bF * (r * sin(phiH)) + nFront * sqrt(max(1.0 - u1, 0.0));
            float th, uh, vh;
            bool hFront;
            if (intersectLeaf(p + nFront * 0.011, rdH, 0.012, 24, th, uh, vh, hFront)) {
                vec3 ph = p + nFront * 0.011 + rdH * th;
                vec3 nh = leafNormal(uh, vh);
                vec3 rfH, rbH, tauH;
                leafOpticsBounce(uh, vh, rfH, rbH, tauH);
                hitPos[nHits] = ph;
                hitNorm[nHits] = nh;
                hitRhoF[nHits] = rfH;
                hitRhoB[nHits] = rbH;
                hitTau[nHits] = tauH;
                hitFrontFlag[nHits] = hFront ? 1 : 0;
                nHits++;
            }
        }
    }

    // Integrate spherical direct-shadow (.a) and colored bounce (.rgb) over 64 Fibonacci-sphere light directions
    const int N_LIGHTS = 64;
    // Control variate: the unoccluded cosine is exact through band 3
    // (its odd bands beyond 1 vanish). Sample only the occlusion residual.
    vec4 lo, mid;
    float hi;
    shProjectLambertL2(side == 0 ? nFront : nBack, lo, mid, hi);
    float baseline = 0.0;
    if (shIdx < 4) baseline = lo[shIdx];
    else if (shIdx < 8) baseline = mid[shIdx-4];
    else if (shIdx == 8) baseline = hi;
    vec4 coeff = vec4(0.0,0.0,0.0,baseline);
    float dOmega = (4.0 * PI) / float(N_LIGHTS);

    for (int m = 0; m < N_LIGHTS; m++) {
        float fm = float(m) + 0.5;
        float zy = 1.0 - 2.0 * fm / float(N_LIGHTS);
        float rr = sqrt(max(1.0 - zy * zy, 0.0));
        float ph = GOLDEN * fm;
        vec3 lDir = vec3(rr * cos(ph), zy, rr * sin(ph));

        float dirIrrad = 0.0;
        vec3 bounceIrrad = vec3(0.0);
        if (side == 0) {
            float ndlF = max(dot(nFront, lDir), 0.0);
            float visF = ndlF > 1e-4 ? leafVisibility(p, nFront, lDir, 24) : 0.0;
            dirIrrad = ndlF * (visF - 1.0);
            for (int h = 0; h < N_BOUNCE; h++) {
                if (h >= nHits) break;
                vec3 nh = hitNorm[h];
                float hNdlF = max(dot(nh, lDir), 0.0);
                float hNdlB = max(dot(-nh, lDir), 0.0);
                float hVisF = hNdlF > 1e-4 ? leafVisibility(hitPos[h], nh, lDir, 18) : 0.0;
                float hVisB = hNdlB > 1e-4 ? leafVisibility(hitPos[h], -nh, lDir, 18) : 0.0;
                vec3 bOut = hitFrontFlag[h] == 1
                    ? (hitRhoF[h] * (hNdlF * hVisF) + hitTau[h] * (hNdlB * hVisB))
                    : (hitRhoB[h] * (hNdlB * hVisB) + hitTau[h] * (hNdlF * hVisF));
                bounceIrrad += bOut * 1.20;
            }
            bounceIrrad /= float(N_BOUNCE);
        } else {
            float ndlB = max(dot(nBack, lDir), 0.0);
            float visB = ndlB > 1e-4 ? leafVisibility(p, nBack, lDir, 24) : 0.0;
            dirIrrad = ndlB * (visB - 1.0);
        }

        float wY = evalSHBasisIndex(lDir, shIdx) * dOmega;
        coeff += vec4(bounceIrrad, dirIrrad) * wY;
    }

    fragColor = coeff;
}
