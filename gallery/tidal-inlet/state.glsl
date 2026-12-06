// Pass 2: Conservative water depth, wetness, and mobile sediment update.
// Target state RGBA32F: .r = bed, .g = waterDepth (h), .b = sediment, .a = wetness.
// Reads: iChannel0 = state.prev, iChannel1 = flux.curr, iChannel2 = diag.prev. Writes: state.curr.


// Shared domain, canonical tidal-inlet bed geometry, erodibility, and boundary helpers.
// Domain: world XZ in metres, X in [-24, 24], Z in [-16, 16].

const float GATE_OPEN = 1.0;
const float TIDE_LEVEL = 0.52;
const float BOUNDARY_MODE = 2.0;
const float SEDIMENT_RATE = 0.35;
const float INIT_MODE = 0.0;
const float CAM_VIEW = 0.0;

const float INLET_GRAVITY = 9.81;
const float INLET_X_MIN = -24.0;
const float INLET_X_MAX = 24.0;
const float INLET_Z_MIN = -16.0;
const float INLET_Z_MAX = 16.0;

float inletHash(vec2 p) {
    uvec2 q = uvec2(ivec2(floor(p)) + 4096) * uvec2(1597334677u, 3812015801u);
    uint n = (q.x ^ q.y) * 1597334677u;
    n ^= n >> 16u;
    return float(n) * (1.0 / 4294967295.0);
}

float inletNoise(vec2 p) {
    vec2 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(inletHash(i), inletHash(i + vec2(1.0, 0.0)), f.x),
               mix(inletHash(i + vec2(0.0, 1.0)), inletHash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float inletFbm(vec2 p) {
    const mat2 R = mat2(0.8, 0.6, -0.6, 0.8);
    return 0.54 * inletNoise(p) + 0.27 * inletNoise(R * p * 2.03 + 17.0)
         + 0.13 * inletNoise(p * 4.19 - 8.0) + 0.06 * inletNoise(R * p * 8.37);
}

float inletCenterZ(float x) {
    float s = smoothstep(2.0, 10.0, abs(x));
    return s * (2.6 * sin(0.14 * x) + 1.15 * sin(0.27 * x + 0.7));
}

float inletBed(vec2 p) {
    float zc = inletCenterZ(p.x);
    float distC = abs(p.y - zc);
    float halfW = mix(3.2, 4.1 + 0.65 * sin(0.12 * p.x), smoothstep(1.8, 7.0, abs(p.x)));
    float bank = smoothstep(halfW * 0.55, halfW * 1.45, distC);
    float levee = smoothstep(8.2, 13.8, abs(p.y));
    float slope = mix(-0.68, 0.18, clamp((p.x + 24.0) / 48.0, 0.0, 1.0));
    float channelFloor = slope - 0.34 * (1.0 - bank);
    float marshFlat = 0.24 + 0.42 * bank + 0.78 * levee;
    float micro = (inletFbm(p * 0.22) - 0.5) * 0.18 * (0.35 + 0.65 * bank);
    float bed = mix(channelFloor, marshFlat, bank) + micro;
    float weirX = 1.0 - smoothstep(1.2, 2.3, abs(p.x));
    float opening = 1.0 - smoothstep(2.6, 3.5, abs(p.y));
    float sill = -0.36;
    float abutment = 1.65;
    float structure = mix(abutment, sill, opening);
    return mix(bed, structure, weirX);
}

float inletBankMask(vec2 p) {
    float zc = inletCenterZ(p.x);
    float distC = abs(p.y - zc);
    float halfW = mix(3.2, 4.1 + 0.65 * sin(0.12 * p.x), smoothstep(1.8, 7.0, abs(p.x)));
    return smoothstep(halfW * 0.55, halfW * 1.45, distC);
}

float inletErodibility(vec2 p) {
    if (abs(p.x) < 2.2) return 0.0;
    float weirGuard = smoothstep(2.2, 2.7, abs(p.x));
    float bank = inletBankMask(p);
    float erod = mix(0.85, 0.15, smoothstep(0.45, 0.75, bank));
    return erod * weirGuard;
}

vec2 simCellSize(vec2 res) {
    return vec2(INLET_X_MAX - INLET_X_MIN, INLET_Z_MAX - INLET_Z_MIN) / res;
}

vec2 simCellToWorld(ivec2 id, vec2 res) {
    return vec2(INLET_X_MIN, INLET_Z_MIN) + (vec2(id) + 0.5) * simCellSize(res);
}

vec2 worldToSimUv(vec2 xz) {
    return (xz - vec2(INLET_X_MIN, INLET_Z_MIN)) / vec2(INLET_X_MAX - INLET_X_MIN, INLET_Z_MAX - INLET_Z_MIN);
}

float initialWaterDepth(vec2 xz, float bed, int initM) {
    if (initM == 1) {
        return max(0.0, 0.55 - bed);
    }
    if (initM == 2) {
        vec2 d = xz - vec2(-8.0, 0.0);
        float eta = 0.45 + 0.35 * exp(-dot(d, d) / 18.0) - 0.012 * xz.x;
        return max(0.0, eta - bed);
    }
    float headEta = max(0.55, TIDE_LEVEL);
    return (xz.x < -1.0) ? max(0.0, headEta - bed) : 0.0;
}

float tidalElevation(float time) {
    return TIDE_LEVEL + 0.06 * sin(0.55 * time);
}

// Shared deterministic West tidal boundary inflow (m^3/s), evaluated identically in state.glsl and diag.glsl.
float westInletInflow(float bedSelf, float hSelf, float time, float dt, vec2 cellSize) {
    int bMode = int(floor(BOUNDARY_MODE + 0.5));
    if (bMode != 2) return 0.0;
    float etaTide = tidalElevation(time);
    float etaSelf = bedSelf + hSelf;
    float dEta = etaTide - etaSelf;
    if (dEta <= 0.0) return 0.0;
    float hExt = max(0.0, etaTide - bedSelf);
    float hFace = max(hExt, hSelf);
    float cEff = min(sqrt(INLET_GRAVITY * hFace), 0.35 * cellSize.x / max(dt, 1e-5));
    return cellSize.y * cEff * dEta;
}

float gateLeafBottomY(float gateOpen) {
    return -0.36 + 2.1 * clamp(gateOpen, 0.0, 1.0);
}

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