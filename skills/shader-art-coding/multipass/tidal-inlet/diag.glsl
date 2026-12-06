// Pass 3: Velocity diagnostics and cumulative boundary exchange ledgers.
// Target diag RGBA32F: .rg = velocity (vx, vz), .b = cumulative boundary water ledger (m^3),
//                      .a = cumulative boundary sediment ledger (m^3).
// Reads: iChannel0 = state.prev, iChannel1 = state.curr, iChannel2 = flux.curr, iChannel3 = diag.prev.

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 p = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    if (iFrame == 0) {
        fragColor = vec4(0.0);
        return;
    }
    vec2 res = vec2(size);
    vec2 cellSize = simCellSize(res);
    float dt = max(iTimeDelta, 1e-5);

    vec4 statePrev = texelFetch(iChannel0, p, 0);
    vec4 stateCurr = texelFetch(iChannel1, p, 0);
    vec4 fSelf = texelFetch(iChannel2, p, 0);
    vec4 diagPrev = texelFetch(iChannel3, p, 0);

    float bndInW = (p.x == 0) ? westInletInflow(statePrev.r, statePrev.g, iTime, dt, cellSize) : 0.0;
    float fInL = (p.x > 0)          ? texelFetch(iChannel2, p + ivec2(-1, 0), 0).y : bndInW;
    float fInR = (p.x < size.x - 1) ? texelFetch(iChannel2, p + ivec2( 1, 0), 0).x : 0.0;
    float fInB = (p.y > 0)          ? texelFetch(iChannel2, p + ivec2( 0,-1), 0).w : 0.0;
    float fInT = (p.y < size.y - 1) ? texelFetch(iChannel2, p + ivec2( 0, 1), 0).z : 0.0;

    float qX = 0.5 * ((fInL - fSelf.x) + (fSelf.y - fInR)) / cellSize.y;
    float qZ = 0.5 * ((fInB - fSelf.z) + (fSelf.w - fInT)) / cellSize.x;
    vec2 vel = (stateCurr.g > 0.005) ? (vec2(qX, qZ) / max(stateCurr.g, 0.02)) : vec2(0.0);

    float bndOut = (p.x == 0 ? fSelf.x : 0.0)
                 + (p.x == size.x - 1 ? fSelf.y : 0.0)
                 + (p.y == 0 ? fSelf.z : 0.0)
                 + (p.y == size.y - 1 ? fSelf.w : 0.0);

    float waterLedger = diagPrev.b + dt * (bndInW - bndOut);

    float sedLedger = diagPrev.a;
    if (SEDIMENT_RATE > 0.0 && statePrev.g > 1e-6) {
        float cSelf = statePrev.b / statePrev.g;
        sedLedger -= cSelf * dt * bndOut;
    }

    fragColor = vec4(vel, waterLedger, sedLedger);
}
