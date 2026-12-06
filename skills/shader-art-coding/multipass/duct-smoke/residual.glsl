// Compute Poisson residual r = b - A * p at any multigrid level.
// iChannel0 = p, iChannel1 = rhs, iChannel2 = mgMask[level]
// Output: .r = r, .g = r * r, .b = abs(r), .a = active flag (1 if interior fluid)
// @see https://github.com/vassvik/vertex-grid-multigrid/blob/a074401020db3eab256111a3e2ae11ee92a8f5a2/main.odin#L522

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    vec4 m = texelFetch(iChannel2, ij, 0);
    if (m.a < 0.5 || m.a > 1.5 || m.b < 1e-6) {
        fragColor = vec4(0.0);
        return;
    }

    float pC = texelFetch(iChannel0, ij, 0).r;
    float wW = ij.x > 0 ? texelFetch(iChannel2, ij - ivec2(1, 0), 0).r : 0.0;
    float wS = ij.y > 0 ? texelFetch(iChannel2, ij - ivec2(0, 1), 0).g : 0.0;
    float pW = ij.x > 0 ? texelFetch(iChannel0, ij - ivec2(1, 0), 0).r : 0.0;
    float pE = ij.x + 1 < size.x ? texelFetch(iChannel0, ij + ivec2(1, 0), 0).r : 0.0;
    float pS = ij.y > 0 ? texelFetch(iChannel0, ij - ivec2(0, 1), 0).r : 0.0;
    float pN = ij.y + 1 < size.y ? texelFetch(iChannel0, ij + ivec2(0, 1), 0).r : 0.0;

    float invH2 = float(size.x) * float(size.x);
    float Ap = invH2 * (m.b * pC - wW * pW - m.r * pE - wS * pS - m.g * pN);
    float r = texelFetch(iChannel1, ij, 0).r - Ap;
    fragColor = vec4(r, r * r, abs(r), 1.0);
}
