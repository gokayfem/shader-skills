// Pass 1: 4-pipe conservative shallow-water outgoing fluxes vec4(fL, fR, fB, fT) in m^3/s.
// Reads: iChannel0 = state.prev, iChannel1 = flux.prev, iChannel2 = diag.prev. Writes: flux.curr.

float pipeFlux(float fPrev, float bSelf, float hSelf, float bNbr, float hNbr,
               float yGateFace, float gateCap, float width, float dist, float dt) {
    if (hSelf <= 1e-7) return 0.0;
    float zf = max(max(bSelf, bNbr), yGateFace);
    float hSelfF = max(0.0, (bSelf + hSelf) - zf);
    float hNbrF  = max(0.0, (bNbr  + hNbr)  - zf);
    if (hSelfF <= 1e-7 && hNbrF <= 1e-7) return 0.0;
    float dEta = hSelfF - hNbrF;
    float hFace = min(max(hSelfF, hNbrF), gateCap);
    if (hFace <= 1e-7) return 0.0;
    float area = hFace * width;
    float velPrev = fPrev / max(area, 1e-5);
    float dragRate = 0.18 + 0.045 * abs(velPrev) / max(pow(hFace, 0.333333), 0.15);
    float damp = exp(-dragRate * dt);
    float f = max(0.0, fPrev * damp + dt * (INLET_GRAVITY * area / dist) * dEta);
    float cMax = sqrt(INLET_GRAVITY * hFace) + 2.5;
    float fCap = area * min(cMax, 0.45 * dist / max(dt, 1e-5));
    return min(f, fCap);
}

void gateParams(vec2 xzSelf, vec2 xzNbr, out float yGateFace, out float gateCap) {
    bool crossesX = (xzSelf.x < 0.0 && xzNbr.x >= 0.0) || (xzSelf.x >= 0.0 && xzNbr.x < 0.0);
    float zMid = 0.5 * (xzSelf.y + xzNbr.y);
    if (crossesX && abs(zMid) < 3.5) {
        if (GATE_OPEN <= 0.001) {
            yGateFace = 2.5;
            gateCap = 0.0;
        } else {
            yGateFace = -2.0;
            gateCap = 2.1 * clamp(GATE_OPEN, 0.0, 1.0);
        }
    } else {
        yGateFace = -2.0;
        gateCap = 1e6;
    }
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 p = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    if (iFrame == 0) {
        fragColor = vec4(0.0);
        return;
    }
    vec2 res = vec2(size);
    vec2 cellSize = simCellSize(res);
    float cellArea = cellSize.x * cellSize.y;
    float dt = max(iTimeDelta, 1e-5);
    int bMode = int(floor(BOUNDARY_MODE + 0.5));

    vec4 self = texelFetch(iChannel0, p, 0);
    float bSelf = self.r;
    float hSelf = self.g;
    if (hSelf <= 1e-7) {
        fragColor = vec4(0.0);
        return;
    }

    vec4 fPrev = texelFetch(iChannel1, p, 0);
    vec2 xzSelf = simCellToWorld(p, res);

    // Left neighbor / West boundary
    float fL = 0.0;
    if (p.x > 0) {
        vec4 nbr = texelFetch(iChannel0, p + ivec2(-1, 0), 0);
        vec2 xzNbr = simCellToWorld(p + ivec2(-1, 0), res);
        float yG, gC;
        gateParams(xzSelf, xzNbr, yG, gC);
        fL = pipeFlux(fPrev.x, bSelf, hSelf, nbr.r, nbr.g, yG, gC, cellSize.y, cellSize.x, dt);
    } else if (bMode == 1) {
        fL = pipeFlux(fPrev.x, bSelf, hSelf, bSelf, 0.0, -2.0, 1e6, cellSize.y, cellSize.x, dt);
    } else if (bMode == 2) {
        float hExt = max(0.0, tidalElevation(iTime) - bSelf);
        fL = pipeFlux(fPrev.x, bSelf, hSelf, bSelf, hExt, -2.0, 1e6, cellSize.y, cellSize.x, dt);
    }

    // Right neighbor / East boundary
    float fR = 0.0;
    if (p.x < size.x - 1) {
        vec4 nbr = texelFetch(iChannel0, p + ivec2(1, 0), 0);
        vec2 xzNbr = simCellToWorld(p + ivec2(1, 0), res);
        float yG, gC;
        gateParams(xzSelf, xzNbr, yG, gC);
        fR = pipeFlux(fPrev.y, bSelf, hSelf, nbr.r, nbr.g, yG, gC, cellSize.y, cellSize.x, dt);
    } else if (bMode == 1 || bMode == 2) {
        fR = pipeFlux(fPrev.y, bSelf, hSelf, bSelf, 0.0, -2.0, 1e6, cellSize.y, cellSize.x, dt);
    }

    // Bottom (-Z) and Top (+Z) neighbors (always sealed at domain walls)
    float fB = 0.0;
    if (p.y > 0) {
        vec4 nbr = texelFetch(iChannel0, p + ivec2(0, -1), 0);
        fB = pipeFlux(fPrev.z, bSelf, hSelf, nbr.r, nbr.g, -2.0, 1e6, cellSize.x, cellSize.y, dt);
    }

    float fT = 0.0;
    if (p.y < size.y - 1) {
        vec4 nbr = texelFetch(iChannel0, p + ivec2(0, 1), 0);
        fT = pipeFlux(fPrev.w, bSelf, hSelf, nbr.r, nbr.g, -2.0, 1e6, cellSize.x, cellSize.y, dt);
    }

    // Lisyarus-style per-cell outflow scaling guaranteeing non-negative depth & exact conservation
    float totalOut = fL + fR + fB + fT;
    float K = (totalOut > 1e-20) ? min(1.0, (hSelf * cellArea) / (dt * totalOut)) : 1.0;
    fragColor = vec4(fL, fR, fB, fT) * K;
}
