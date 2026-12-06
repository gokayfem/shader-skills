// Staggered MAC velocity advection (RK2 semi-Lagrangian) + inlet jet + mild vorticity confinement.
// iChannel0 = previous vel (RGBA32F: .r = u at left face, .g = v at bottom face)
// iChannel1 = previous dye (RGBA32F)
// iChannel2 = mask level 0 (RGBA32F)

float bilerpChannel(sampler2D tex, vec2 coord, int ch, ivec2 size) {
    vec2 c = clamp(coord, vec2(0.0), vec2(size - 1));
    ivec2 i0 = ivec2(floor(c));
    ivec2 i1 = min(i0 + 1, size - 1);
    vec2 f = c - vec2(i0);
    vec4 v00 = texelFetch(tex, i0, 0);
    vec4 v10 = texelFetch(tex, ivec2(i1.x, i0.y), 0);
    vec4 v01 = texelFetch(tex, ivec2(i0.x, i1.y), 0);
    vec4 v11 = texelFetch(tex, i1, 0);
    float a = ch == 0 ? mix(v00.r, v10.r, f.x) : mix(v00.g, v10.g, f.x);
    float b = ch == 0 ? mix(v01.r, v11.r, f.x) : mix(v01.g, v11.g, f.x);
    return mix(a, b, f.y);
}

vec2 sampleMAC(sampler2D tex, vec2 uv, ivec2 size) {
    vec2 n = vec2(size);
    float u = bilerpChannel(tex, uv * n - vec2(0.0, 0.5), 0, size);
    float v = bilerpChannel(tex, uv * n - vec2(0.5, 0.0), 1, size);
    return vec2(u, v);
}

float cellCurl(sampler2D tex, ivec2 ij, ivec2 size, float invH) {
    ivec2 xm = clamp(ij - ivec2(1, 0), ivec2(0), size - 1);
    ivec2 xp = clamp(ij + ivec2(1, 0), ivec2(0), size - 1);
    ivec2 ym = clamp(ij - ivec2(0, 1), ivec2(0), size - 1);
    ivec2 yp = clamp(ij + ivec2(0, 1), ivec2(0), size - 1);
    float vR = 0.5 * (texelFetch(tex, xp, 0).g + texelFetch(tex, clamp(xp + ivec2(0, 1), ivec2(0), size - 1), 0).g);
    float vL = 0.5 * (texelFetch(tex, xm, 0).g + texelFetch(tex, clamp(xm + ivec2(0, 1), ivec2(0), size - 1), 0).g);
    float uT = 0.5 * (texelFetch(tex, yp, 0).r + texelFetch(tex, clamp(yp + ivec2(1, 0), ivec2(0), size - 1), 0).r);
    float uB = 0.5 * (texelFetch(tex, ym, 0).r + texelFetch(tex, clamp(ym + ivec2(1, 0), ivec2(0), size - 1), 0).r);
    return 0.5 * invH * ((vR - vL) - (uT - uB));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    vec2 n = vec2(size);

    float mC = texelFetch(iChannel2, ij, 0).a;
    float mL = ij.x > 0 ? texelFetch(iChannel2, ij - ivec2(1, 0), 0).a : 0.0;
    float mB = ij.y > 0 ? texelFetch(iChannel2, ij - ivec2(0, 1), 0).a : 0.0;

    if (iFrame == 0) {
        vec2 uvU = (vec2(ij) + vec2(0.0, 0.5)) / n;
        float u0 = (ij.x == 0 && mC > 0.5 && mC < 1.5) ? ductInletVelocity(uvU, 0.0) : 0.0;
        fragColor = vec4(u0, 0.0, 0.0, 1.0);
        return;
    }

    float uNew = 0.0;
    float vNew = 0.0;

    bool uInlet = (ij.x == 0 && mC > 0.5 && mC < 1.5);
    bool uInterior = (ij.x > 0 && mC > 0.5 && mC < 1.5 && mL > 0.5 && mL < 1.5);

    if (uInlet) {
        vec2 uvU = (vec2(ij) + vec2(0.0, 0.5)) / n;
        uNew = ductInletVelocity(uvU, iTime);
    } else if (uInterior) {
        vec2 posU = (vec2(ij) + vec2(0.0, 0.5)) / n;
        vec2 v0 = sampleMAC(iChannel0, posU, size);
        vec2 vMid = sampleMAC(iChannel0, posU - 0.5 * SOLVER_DT * v0, size);
        vec2 src = posU - SOLVER_DT * vMid;
        uNew = sampleMAC(iChannel0, src, size).x;
    }

    bool vOutlet = (mC > 1.5 && mB > 0.5 && mB < 1.5);
    bool vInterior = (ij.y > 0 && mC > 0.5 && mC < 1.5 && mB > 0.5 && mB < 1.5);

    if (vOutlet) {
        vNew = max(0.0, texelFetch(iChannel0, ij - ivec2(0, 1), 0).g);
    } else if (vInterior) {
        vec2 posV = (vec2(ij) + vec2(0.5, 0.0)) / n;
        vec2 v0 = sampleMAC(iChannel0, posV, size);
        vec2 vMid = sampleMAC(iChannel0, posV - 0.5 * SOLVER_DT * v0, size);
        vec2 src = posV - SOLVER_DT * vMid;
        vNew = sampleMAC(iChannel0, src, size).y;
    }

    // Mild vorticity confinement inside interior fluid cells to keep wake eddies crisp.
    if (uInterior && ij.x > 2 && ij.x < size.x - 2 && ij.y > 2 && ij.y < size.y - 2) {
        float wC = cellCurl(iChannel0, ij, size, n.x);
        float wL = abs(cellCurl(iChannel0, ij - ivec2(1, 0), size, n.x));
        float wR = abs(cellCurl(iChannel0, ij + ivec2(1, 0), size, n.x));
        float wD = abs(cellCurl(iChannel0, ij - ivec2(0, 1), size, n.x));
        float wU = abs(cellCurl(iChannel0, ij + ivec2(0, 1), size, n.x));
        vec2 grad = 0.5 * n.x * vec2(wR - wL, wU - wD);
        float gl = length(grad);
        if (gl > 1e-4) {
            vec2 eta = grad / gl;
            float eps = 0.14 / n.x;
            uNew += SOLVER_DT * eps * (eta.y * wC);
        }
    }
    if (vInterior && ij.x > 2 && ij.x < size.x - 2 && ij.y > 2 && ij.y < size.y - 2) {
        float wC = cellCurl(iChannel0, ij, size, n.x);
        float wL = abs(cellCurl(iChannel0, ij - ivec2(1, 0), size, n.x));
        float wR = abs(cellCurl(iChannel0, ij + ivec2(1, 0), size, n.x));
        float wD = abs(cellCurl(iChannel0, ij - ivec2(0, 1), size, n.x));
        float wU = abs(cellCurl(iChannel0, ij + ivec2(0, 1), size, n.x));
        vec2 grad = 0.5 * n.x * vec2(wR - wL, wU - wD);
        float gl = length(grad);
        if (gl > 1e-4) {
            vec2 eta = grad / gl;
            float eps = 0.14 / n.x;
            vNew += SOLVER_DT * eps * (-eta.x * wC);
        }
    }

    fragColor = vec4(uNew, vNew, 0.0, 1.0);
}
