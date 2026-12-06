// Pass 2: Conservative water depth, wetness, and mobile sediment update.
// Target state RGBA32F: .r = bed, .g = waterDepth (h), .b = sediment, .a = wetness.
// Reads: iChannel0 = state.prev, iChannel1 = flux.curr, iChannel2 = diag.prev. Writes: state.curr.

float cellSedConc(vec4 stateCell) {
    return (stateCell.g > 1e-6) ? (stateCell.b / stateCell.g) : 0.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 p = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    vec2 res = vec2(size);
    vec2 xz = simCellToWorld(p, res);

    if (iFrame == 0) {
        int initM = int(floor(INIT_MODE + 0.5));
        float bed = (initM == 3) ? texelFetch(iChannel0, p, 0).r : inletBed(xz);
        float h = initialWaterDepth(xz, bed, initM);
        float wet = (h > 0.005) ? 1.0 : 0.0;
        fragColor = vec4(bed, h, 0.0, wet);
        return;
    }

    vec2 cellSize = simCellSize(res);
    float cellArea = cellSize.x * cellSize.y;
    float dt = max(iTimeDelta, 1e-5);

    vec4 prev = texelFetch(iChannel0, p, 0);
    float bed = prev.r;
    float hOld = prev.g;
    float sedOld = prev.b;
    float wetOld = prev.a;

    vec4 fSelf = texelFetch(iChannel1, p, 0);
    float fInL = (p.x > 0)          ? texelFetch(iChannel1, p + ivec2(-1, 0), 0).y : westInletInflow(bed, hOld, iTime, dt, cellSize);
    float fInR = (p.x < size.x - 1) ? texelFetch(iChannel1, p + ivec2( 1, 0), 0).x : 0.0;
    float fInB = (p.y > 0)          ? texelFetch(iChannel1, p + ivec2( 0,-1), 0).w : 0.0;
    float fInT = (p.y < size.y - 1) ? texelFetch(iChannel1, p + ivec2( 0, 1), 0).z : 0.0;

    float fOut = fSelf.x + fSelf.y + fSelf.z + fSelf.w;
    float fIn = fInL + fInR + fInB + fInT;
    float hNew = max(0.0, hOld + (dt / cellArea) * (fIn - fOut));

    // Delayed infiltration lag when submerged + lateral neighbor capillary wicking on porous exposed banks
    float erod = inletErodibility(xz);
    float wL = (p.x > 0)          ? texelFetch(iChannel0, p + ivec2(-1, 0), 0).a : wetOld;
    float wR = (p.x < size.x - 1) ? texelFetch(iChannel0, p + ivec2( 1, 0), 0).a : wetOld;
    float wB = (p.y > 0)          ? texelFetch(iChannel0, p + ivec2( 0,-1), 0).a : wetOld;
    float wT = (p.y < size.y - 1) ? texelFetch(iChannel0, p + ivec2( 0, 1), 0).a : wetOld;
    float wetMaxNbr = max(max(wL, wR), max(wB, wT));
    float wetNew;
    if (hNew > 0.005) {
        wetNew = mix(wetOld, 1.0, 1.0 - exp(-2.4 * dt));
    } else {
        float wickTarget = 0.72 * wetMaxNbr * smoothstep(0.0, 0.35, erod);
        if (wetOld < wickTarget) {
            wetNew = mix(wetOld, wickTarget, 1.0 - exp(-1.2 * dt));
        } else {
            wetNew = wetOld * exp(-0.22 * dt);
        }
    }

    float bedNew = bed;
    float sedNew = 0.0;

    if (SEDIMENT_RATE > 0.0) {
        // Exact upwind conservative advection of suspended sediment using flux.curr
        float cSelf = cellSedConc(prev);
        float cL = (p.x > 0)          ? cellSedConc(texelFetch(iChannel0, p + ivec2(-1, 0), 0)) : 0.0;
        float cR = (p.x < size.x - 1) ? cellSedConc(texelFetch(iChannel0, p + ivec2( 1, 0), 0)) : 0.0;
        float cB = (p.y > 0)          ? cellSedConc(texelFetch(iChannel0, p + ivec2( 0,-1), 0)) : 0.0;
        float cT = (p.y < size.y - 1) ? cellSedConc(texelFetch(iChannel0, p + ivec2( 0, 1), 0)) : 0.0;

        float sedIn  = (dt / cellArea) * (cL * fInL + cR * fInR + cB * fInB + cT * fInT);
        float sedOut = (dt / cellArea) * (cSelf * fOut);
        float sedAdv = max(0.0, sedOld + sedIn - sedOut);

        // Erodibility-weighted shear scour / prograding deposition preserving (bed + sediment) locally
        if (erod > 0.0) {
            float qX = 0.5 * ((fInL - fSelf.x) + (fSelf.y - fInR)) / cellSize.y;
            float qZ = 0.5 * ((fInB - fSelf.z) + (fSelf.w - fInT)) / cellSize.x;
            float speed = (hNew > 0.005) ? length(vec2(qX, qZ)) / max(hNew, 0.03) : 0.0;
            float cap = SEDIMENT_RATE * erod * 0.16 * max(0.0, speed * speed - 0.25) * smoothstep(0.01, 0.08, hNew);
            if (sedAdv < cap) {
                float bedFloor = inletBed(xz) - 0.68;
                float scour = min(0.50 * dt * erod * (cap - sedAdv), max(0.0, bed - bedFloor));
                bedNew -= scour;
                sedAdv += scour;
            } else {
                float deposit = min(1.35 * dt * (sedAdv - cap), sedAdv);
                bedNew += deposit;
                sedAdv -= deposit;
            }
        }
        sedNew = sedAdv;
    }

    fragColor = vec4(bedNew, hNew, sedNew, wetNew);
}
