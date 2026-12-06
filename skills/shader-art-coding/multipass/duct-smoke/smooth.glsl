// Pressure smoother for Jacobi baseline and Multigrid Red-Black Gauss-Seidel.
// iChannel0 = current p (RGBA32F .r)
// iChannel1 = rhs (RGBA32F .r)
// iChannel2 = mgMask[level] (RGBA32F: .r = wE, .g = wN, .b = wD, .a = active)
// iFrame == 0: Damped Jacobi (omega = 0.8)
// iFrame == 1: Red-Black GS Red sweep ((ij.x + ij.y) & 1) == 0
// iFrame == 2: Red-Black GS Black sweep ((ij.x + ij.y) & 1) == 1

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    vec4 m = texelFetch(iChannel2, ij, 0);
    float pC = texelFetch(iChannel0, ij, 0).r;

    if (m.a < 0.5 || m.a > 1.5 || m.b < 1e-6) {
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }

    int parity = (ij.x + ij.y) & 1;
    if ((iFrame == 1 && parity != 0) || (iFrame == 2 && parity != 1)) {
        fragColor = vec4(pC, 0.0, 0.0, 1.0);
        return;
    }

    float wW = ij.x > 0 ? texelFetch(iChannel2, ij - ivec2(1, 0), 0).r : 0.0;
    float wS = ij.y > 0 ? texelFetch(iChannel2, ij - ivec2(0, 1), 0).g : 0.0;
    float pW = ij.x > 0 ? texelFetch(iChannel0, ij - ivec2(1, 0), 0).r : 0.0;
    float pE = ij.x + 1 < size.x ? texelFetch(iChannel0, ij + ivec2(1, 0), 0).r : 0.0;
    float pS = ij.y > 0 ? texelFetch(iChannel0, ij - ivec2(0, 1), 0).r : 0.0;
    float pN = ij.y + 1 < size.y ? texelFetch(iChannel0, ij + ivec2(0, 1), 0).r : 0.0;

    float rhs = texelFetch(iChannel1, ij, 0).r;
    float h2 = 1.0 / (float(size.x) * float(size.x));
    float gs = (rhs * h2 + wW * pW + m.r * pE + wS * pS + m.g * pN) / m.b;

    float pNew = (iFrame == 0) ? mix(pC, gs, 0.8) : gs;
    fragColor = vec4(pNew, 0.0, 0.0, 1.0);
}
