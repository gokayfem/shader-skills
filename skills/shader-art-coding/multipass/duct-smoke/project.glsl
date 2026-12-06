// Velocity projection u_new = u - grad(p) with strict no-through-flow on walls/baffle.
// iChannel0 = vel (RGBA32F), iChannel1 = p (RGBA32F), iChannel2 = mask level 0 (RGBA32F)

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    vec4 vOld = texelFetch(iChannel0, ij, 0);

    float mC = texelFetch(iChannel2, ij, 0).a;
    float mL = ij.x > 0 ? texelFetch(iChannel2, ij - ivec2(1, 0), 0).a : 0.0;
    float mB = ij.y > 0 ? texelFetch(iChannel2, ij - ivec2(0, 1), 0).a : 0.0;

    float pC = texelFetch(iChannel1, ij, 0).r;
    float pL = ij.x > 0 ? texelFetch(iChannel1, ij - ivec2(1, 0), 0).r : 0.0;
    float pB = ij.y > 0 ? texelFetch(iChannel1, ij - ivec2(0, 1), 0).r : 0.0;

    float invH = float(size.x);
    float uNew = 0.0;
    if (ij.x == 0 && mC > 0.5 && mC < 1.5) {
        uNew = vOld.r;
    } else if (ij.x > 0 && mC > 0.5 && mC < 1.5 && mL > 0.5 && mL < 1.5) {
        uNew = vOld.r - invH * (pC - pL);
    }

    float vNew = 0.0;
    if (ij.y > 0 && mB > 0.5 && mB < 1.5) {
        if (mC > 0.5 && mC < 1.5) {
            vNew = vOld.g - invH * (pC - pB);
        } else if (mC > 1.5) {
            vNew = vOld.g - invH * (0.0 - pB);
        }
    }

    fragColor = vec4(uNew, vNew, 0.0, 1.0);
}
