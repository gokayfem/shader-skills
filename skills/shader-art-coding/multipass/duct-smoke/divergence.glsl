// Discrete MAC velocity divergence pass.
// iFrame == 0 (pre-projection):
//   iChannel0 = vel, iChannel1 = mask level 0 -> outputs vec4(-div, div, 0.0, 1.0) into rhsLevels[0].
// iFrame == 1 (post-projection diagnostic pack):
//   iChannel0 = projected vel, iChannel1 = mask level 0, iChannel2 = p, iChannel3 = rhs (with preDiv in .g)
//   -> outputs vec4(p, residual, preDiv, postDiv) into diag.

float computeDiv(sampler2D velTex, sampler2D maskTex, ivec2 ij, ivec2 size) {
    float cellType = texelFetch(maskTex, ij, 0).a;
    if (cellType < 0.5 || cellType > 1.5) return 0.0;

    float uL = texelFetch(velTex, ij, 0).r;
    float vB = texelFetch(velTex, ij, 0).g;

    ivec2 rightIj = ij + ivec2(1, 0);
    float kR = rightIj.x < size.x ? texelFetch(maskTex, rightIj, 0).a : 0.0;
    float uR = (kR > 0.5) ? texelFetch(velTex, rightIj, 0).r : 0.0;

    ivec2 topIj = ij + ivec2(0, 1);
    float kT = topIj.y < size.y ? texelFetch(maskTex, topIj, 0).a : 0.0;
    float vT = (kT > 0.5) ? texelFetch(velTex, topIj, 0).g : 0.0;

    float kL = ij.x > 0 ? texelFetch(maskTex, ij - ivec2(1, 0), 0).a : 1.0;
    if (ij.x > 0 && kL < 0.5) uL = 0.0;

    float kB = ij.y > 0 ? texelFetch(maskTex, ij - ivec2(0, 1), 0).a : 0.0;
    if (kB < 0.5) vB = 0.0;

    float invH = float(size.x);
    return invH * ((uR - uL) + (vT - vB));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    float div = computeDiv(iChannel0, iChannel1, ij, size);

    if (iFrame == 0) {
        fragColor = vec4(-div, div, 0.0, 1.0);
        return;
    }

    vec4 m = texelFetch(iChannel1, ij, 0);
    float pC = texelFetch(iChannel2, ij, 0).r;
    vec4 rhs = texelFetch(iChannel3, ij, 0);
    float res = 0.0;
    if (m.a > 0.5 && m.a < 1.5 && m.b > 1e-6) {
        float wW = ij.x > 0 ? texelFetch(iChannel1, ij - ivec2(1, 0), 0).r : 0.0;
        float wS = ij.y > 0 ? texelFetch(iChannel1, ij - ivec2(0, 1), 0).g : 0.0;
        float pW = ij.x > 0 ? texelFetch(iChannel2, ij - ivec2(1, 0), 0).r : 0.0;
        float pE = ij.x + 1 < size.x ? texelFetch(iChannel2, ij + ivec2(1, 0), 0).r : 0.0;
        float pS = ij.y > 0 ? texelFetch(iChannel2, ij - ivec2(0, 1), 0).r : 0.0;
        float pN = ij.y + 1 < size.y ? texelFetch(iChannel2, ij + ivec2(0, 1), 0).r : 0.0;
        float invH2 = float(size.x) * float(size.x);
        float Ap = invH2 * (m.b * pC - wW * pW - m.r * pE - wS * pS - m.g * pN);
        res = rhs.r - Ap;
    }
    fragColor = vec4(pC, res, rhs.g, div);
}
