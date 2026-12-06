// GPU procedural baker for curled-leaf directional irradiance transfer (512 x 64 RGBA16F).
// Each texel integrates direct self-shadowing + opposite-lobe chlorophyll green interreflection across
// 48 Fibonacci-sphere light directions, projecting arriving front (side=0) and back (side=1) RGB irradiance
// onto real Spherical Harmonics basis index shIdx in 0..15. Separating smooth arriving irradiance from exact
// procedural venation/transmittance preserves sharp veins at full pixel resolution.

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
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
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

    // Pre-trace 12 stratified cosine-weighted hemisphere bounce hits on the front crease ONCE per texel
    const int N_BOUNCE = 12;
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
        float seed = hash12(vec2(float(iu) + 3.1, float(iv) + 7.7));
        float ang = TAU * seed;
        float ca = cos(ang), sa = sin(ang);
        vec3 tr = tF * ca + bF * sa;
        vec3 br = -tF * sa + bF * ca;

        for (int i = 0; i < N_BOUNCE; i++) {
            float u1 = (float(i) + 0.5) / float(N_BOUNCE);
            float phiH = float(i) * GOLDEN;
            float r = sqrt(u1);
            vec3 rdH = tr * (r * cos(phiH)) + br * (r * sin(phiH)) + nFront * sqrt(max(1.0 - u1, 0.0));
            float th, uh, vh;
            bool hFront;
            if (intersectLeaf(p + nFront * 0.011, rdH, 0.012, 22, th, uh, vh, hFront)) {
                vec3 ph = p + nFront * 0.011 + rdH * th;
                vec3 nh = leafNormal(uh, vh);
                vec3 rfH, rbH, tauH;
                float vmH, mrH;
                leafOptics(uh, vh, rfH, rbH, tauH, vmH, mrH);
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

    // Integrate spherical arriving irradiance over 48 Fibonacci-sphere light directions
    const int N_LIGHTS = 48;
    vec3 coeff = vec3(0.0);
    float dOmega = (4.0 * PI) / float(N_LIGHTS);

    for (int m = 0; m < N_LIGHTS; m++) {
        float fm = float(m) + 0.5;
        float zy = 1.0 - 2.0 * fm / float(N_LIGHTS);
        float rr = sqrt(max(1.0 - zy * zy, 0.0));
        float ph = GOLDEN * fm;
        vec3 lDir = vec3(rr * cos(ph), zy, rr * sin(ph));

        vec3 irrad;
        if (side == 0) {
            float ndlF = max(dot(nFront, lDir), 0.0);
            float visF = ndlF > 1e-4 ? leafVisibility(p, nFront, lDir, 22) : 0.0;
            vec3 eBounceF = vec3(0.0);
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
                eBounceF += bOut * 1.16;
            }
            eBounceF /= float(N_BOUNCE);
            irrad = vec3(ndlF * visF) + eBounceF;
        } else {
            float ndlB = max(dot(nBack, lDir), 0.0);
            float visB = ndlB > 1e-4 ? leafVisibility(p, nBack, lDir, 22) : 0.0;
            irrad = vec3(ndlB * visB);
        }

        coeff += irrad * (evalSHBasisIndex(lDir, shIdx) * dOmega);
    }

    fragColor = vec4(coeff, 1.0);
}
