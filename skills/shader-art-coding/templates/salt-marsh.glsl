// Salt-marsh channels with connected topology: WFC hex-socket drainage network, glossy intertidal mudbanks,
// Spartina cordgrass & glasswort sward, raised dry earthen levees, shoreline WavesMask ripples and tidal animation.
// Reads solved topology/WavesMask textures from iChannel0/iChannel1 in the viewer, with an analytic standalone fallback.
// @render time=2.5
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6
#define DEBUG_MODE 0 // 0 final | 1 sockets & levels | 2 normals | 3 drainage reachability | 4 WavesMask | 5 levee clearance | 6 failure diagnostics

const float SEED = 40.0;
const float TIDE = 0.10;
const float FAILED_SEED = 0.0;
const float SUN_ANGLE = 0.35;
const float CAMERA_YAW = 0.0;
const float FLOOD_WAVE = 1.0;

const float SM_HEX_SPACING = 12.0;
const float SM_HEX_ROW_STEP = 10.3923048; // 12 * sqrt(3) / 2
const vec2 SM_GRID = vec2(9.0, 7.0);
const vec2 SM_ORIGIN = vec2(51.0, 31.1769145);
const vec2 SM_WORLD_MIN = vec2(-60.0, -42.0);
const vec2 SM_WORLD_SPAN = vec2(120.0, 84.0);

// Shared vertical datum (m, +Y up), aligned with salt_marsh_solver and glsl-studies fixtures
const float SM_BED_L0 = -0.86;
const float SM_BED_L1 = -0.68;
const float SM_OPEN = -0.62;
const float SM_BANK = 0.86;
const float SM_LEVEE = 1.48;
const float SM_TEST_TIDE = 0.18;
const float SM_FAR = 180.0;
const int SM_STEPS = 110;

const vec3 SM_EXTINCTION = vec3(1.65, 0.98, 0.92); // tannin-rich estuarine silt absorption (1/m)
const vec3 SM_WATER_BODY = vec3(0.038, 0.082, 0.078);

bool smHasBakedMap() {
    return iChannelResolution[0].x > 16.0;
}

vec2 smFieldUV(vec2 xz) {
    return clamp((xz - SM_WORLD_MIN) / SM_WORLD_SPAN, vec2(0.002), vec2(0.998));
}

// O(1) exact pointy-top odd-r hex lookup matching salt_marsh_solver.js (zero loops)
vec4 smWorldToHex(vec2 xz) {
    vec2 p = (xz + SM_ORIGIN) / SM_HEX_SPACING;
    vec4 hg = hexGrid(p);
    vec2 local = hg.xy * SM_HEX_SPACING;
    vec2 centerP = p - hg.xy;
    float r = floor(centerP.y / 0.8660254 + 0.5);
    float odd = mod(abs(r), 2.0);
    float c = floor(centerP.x - 0.5 * odd + 0.5);
    return vec4(local, c, r);
}

bool smInHexGrid(vec2 cr) {
    return cr.x >= -0.5 && cr.x <= SM_GRID.x - 0.5 && cr.y >= -0.5 && cr.y <= SM_GRID.y - 0.5;
}

// Standalone analytic salt-marsh fallback (used when no solver textures are bound, e.g. Shadertoy / gallery PNG)
vec4 smFallbackField(vec2 p) {
    float seedPhase = SEED * 1.37;
    float estuary = 1.0 - smoothstep(-28.0, -14.0, p.y + 3.2 * sin(p.x * 0.08 + seedPhase));
    float h = mix(SM_BANK, SM_OPEN, estuary);
    float wOff = mix(0.0, 0.14, smoothstep(-16.0, -4.0, p.y));

    float trunkAxis = 3.6 * sin(p.y * 0.075 + 0.4) - 1.5;
    float dTrunk = abs(p.x - trunkAxis);
    float forkY = -2.0;
    float branchSpan = max(p.y - forkY, 0.0);
    float leftAxis = trunkAxis - 0.62 * branchSpan - 2.2 * sin(branchSpan * 0.14);
    float rightAxis = trunkAxis + 0.58 * branchSpan + 1.8 * sin(branchSpan * 0.12 + 1.1);
    float dLeft = p.y > forkY ? abs(p.x - leftAxis) : length(p - vec2(trunkAxis, forkY));
    float dRight = p.y > forkY ? abs(p.x - rightAxis) : length(p - vec2(trunkAxis, forkY));
    float dTributary = abs(p.x - (rightAxis + 14.0 + 2.5 * sin(p.y * 0.09))) + max(-p.y - 6.0, 0.0) * 0.8;

    float mainD = p.y <= forkY ? dTrunk : min(dLeft, dRight);
    float lvl = smoothstep(-6.0, 6.0, p.y);
    float chH = channelCrossSection(mainD, mix(0.65, 0.45, lvl), mix(3.2, 2.45, lvl), mix(SM_BED_L0, SM_BED_L1, lvl), SM_BANK).x;
    float tribH = channelCrossSection(dTributary, 0.35, 2.0, SM_BED_L1, SM_BANK).x;
    h = min(h, min(chH, tribH));

    // Raised dry earthen levee ridge flanking the eastern side of the fork (strictly SM_LEVEE = 1.48 m)
    float leveeAxis = 13.5 + 2.0 * sin(p.y * 0.08);
    float dLevee = length(vec2(p.x - leveeAxis, max(abs(p.y - 3.0) - 14.0, 0.0)));
    float lvH = channelCrossSection(dLevee, 0.70, 3.10, SM_LEVEE, SM_BANK).x;
    float lvMask = clamp((lvH - SM_BANK) / (SM_LEVEE - SM_BANK), 0.0, 1.0);
    h = max(h, lvH);

    float waterRef = SM_TEST_TIDE + wOff;
    float shoreDist = clamp((waterRef - h) * 4.5, -12.0, 12.0);
    float feat = lvMask > 0.01 ? lvMask : -clamp((SM_BANK - h) / (SM_BANK - SM_BED_L0), 0.0, 1.0);
    return vec4(h, wOff, shoreDist, feat);
}

// Synthetic per-cell topology metadata for standalone fallback
vec4 smFallbackCell(vec2 cr) {
    float c = cr.x, r = cr.y;
    float kindBits = 0.0;
    float levelBits = 1365.0;
    float status = 0.0;
    float meta = 0.0;
    if (r < 0.5) {
        kindBits = 149796.0;
        levelBits = 0.0;
        status = 2.0;
    } else if (abs(c - 4.0) < 0.5 && r < 2.5) {
        kindBits = 64.0 + 65536.0;
        levelBits = 1365.0 - 16.0 - 1024.0;
        status = r < 1.5 ? 2.0 : 1.0;
        meta = r;
    } else if ((abs(c - 3.0) < 0.5 || abs(c - 5.0) < 0.5) && r >= 2.5 && r <= 5.5) {
        kindBits = 64.0 + 65536.0;
        status = 1.0;
        meta = r + 1.0;
    } else if (abs(c - 6.0) < 0.5 && r >= 2.5 && r <= 4.5) {
        kindBits = 3.0 + 1536.0;
        levelBits = 2.0 + 128.0 + 1365.0;
        status = 3.0;
    }
    if (FAILED_SEED > 0.5) {
        if (abs(c - 4.0) < 0.5 && abs(r - 2.0) < 0.5) {
            status = -1.0;
            meta = 45.0;
        } else if ((abs(c - 3.0) < 0.5 && abs(r - 2.0) < 0.5) ||
                   (abs(c - 5.0) < 0.5 && abs(r - 2.0) < 0.5) ||
                   (abs(c - 3.0) < 0.5 && abs(r - 3.0) < 0.5) ||
                   (abs(c - 4.0) < 0.5 && abs(r - 1.0) < 0.5)) {
            status = -2.0;
            meta = 63.0;
        }
    }
    return vec4(kindBits, levelBits, status, meta);
}

vec4 smSampleFieldRaw(vec2 xz) {
    if (smHasBakedMap()) {
        // C1-smooth cubic sub-texel UV interpolation (Inigo Quilez 1-tap trick): eliminates bilinear diamond faceting
        vec2 ts = iChannelResolution[0].xy;
        vec2 uv = smFieldUV(xz);
        vec2 q = uv * ts - 0.5;
        vec2 iq = floor(q);
        vec2 fq = fract(q);
        fq = fq * fq * (3.0 - 2.0 * fq);
        return texture(iChannel0, (iq + fq + 0.5) / ts);
    }
    return smFallbackField(xz);
}

// Interior-windowed organic bank warp: strictly zero at every hex edge (preserving exact socket continuity),
// gently meandering creek banks and estuary shorelines inside each cell in beauty mode.
vec2 smOrganicWarp(vec2 xz, vec2 hexLocal) {
    float win = hexInteriorWindow(hexLocal / SM_HEX_SPACING, 0.28);
    if (win <= 0.001) return vec2(0.0);
    vec2 seedOff = vec2(SEED * 2.31, SEED * 1.17);
    vec2 w = vec2(valueNoise(xz * 0.17 + seedOff) - 0.5,
                  valueNoise(xz * 0.17 - seedOff + vec2(11.3, 5.7)) - 0.5);
    return w * (1.85 * win);
}

vec4 smSampleField(vec2 xz, vec2 hexLocal) {
#if DEBUG_MODE == 0
    vec2 q = xz + smOrganicWarp(xz, hexLocal);
    return smSampleFieldRaw(q);
#else
    return smSampleFieldRaw(xz);
#endif
}

vec4 smSampleCell(vec2 cr) {
    if (smHasBakedMap()) {
        ivec2 ic = ivec2(clamp(cr, vec2(0.0), SM_GRID - 1.0));
        return texelFetch(iChannel1, ic, 0);
    }
    return smFallbackCell(cr);
}

// Fast terrain height used inside coarse raymarch steps (single field fetch + cheap 1-octave relief)
float smTerrainCoarse(vec2 xz, vec4 field, vec2 hexLocal) {
    float h = field.r;
    float win = hexInteriorWindow(hexLocal / SM_HEX_SPACING, 0.24);
    float bankMask = smoothstep(0.18, 0.78, h);
    float leveeMask = max(field.a, 0.0);
    float n0 = valueNoise(xz * 0.24 + vec2(SEED * 1.7, SEED * 0.9)) - 0.5;
    return h + win * (0.20 * n0 * bankMask * (1.0 - 0.70 * leveeMask));
}

// Full terrain height used for bisection refinement & surface normals: C2 interior-windowed breakup
float smTerrainHeight(vec2 xz, vec4 field, vec2 hexLocal) {
    float h = field.r;
    float win = hexInteriorWindow(hexLocal / SM_HEX_SPACING, 0.24);
    float leveeMask = max(field.a, 0.0);
    float bankMask = smoothstep(0.18, 0.78, h);
    vec2 seedOff = vec2(SEED * 1.7, SEED * 0.9);
    float n0 = valueNoise(xz * 0.24 + seedOff) - 0.5;
    float hummock = fbm(xz * 0.58 - seedOff * 0.5, 3);
    float rill = valueNoise(xz * 1.45 + seedOff * 0.3) - 0.5;
    // Levee crest is protected (>= SM_LEVEE) and channel thalwegs stay unobstructed
    float bankBreakup = (0.20 * n0 + 0.11 * hummock + 0.045 * rill) * bankMask * (1.0 - 0.75 * leveeMask);
    float leveeDetail = 0.045 * abs(hummock) * leveeMask;
    float mudMicro = 0.03 * rill * (1.0 - bankMask);
    return h + win * (bankBreakup + leveeDetail + mudMicro);
}

float smWaterLevel(vec4 field) {
    float surge = 0.035 * FLOOD_WAVE * sin(iTime * 0.55);
    return TIDE + field.g + surge;
}

vec3 smSunDir() {
    float a = -0.88 + SUN_ANGLE;
    return normalize(vec3(sin(a) * 0.95, 0.24 + 0.08 * cos(SUN_ANGLE), cos(a) * 0.95));
}

// Warm coastal late-afternoon estuary sky (rich linear cobalt zenith -> golden-apricot sunlit horizon)
vec3 smSky(vec3 rd, vec3 sun) {
    float y = max(rd.y, 0.002);
    float s = max(dot(rd, sun), 0.0);
    vec3 zenith = vec3(0.022, 0.095, 0.32);
    vec3 horizon = mix(vec3(0.24, 0.38, 0.52), vec3(0.98, 0.52, 0.20), pow(s, 1.8));
    vec3 col = mix(horizon, zenith, pow(clamp(y, 0.0, 1.0), 0.42));
    col += vec3(0.75, 0.34, 0.10) * pow(s, 5.5) * (1.0 - 0.50 * clamp(y, 0.0, 1.0));
    vec2 q = rd.xz / (y + 0.075);
    q = rot2(0.55) * q * vec2(0.65, 1.35) + vec2(8.0 + iTime * 0.015, 3.0);
    float cl = 0.65 * (0.5 + 0.5 * fbm(q * 0.65, 3)) + 0.35 * (0.5 + 0.5 * valueNoise(q * 2.4));
    float vapor = smoothstep(0.47, 0.74, cl) * smoothstep(0.015, 0.18, y);
    vec3 cDark = mix(vec3(0.16, 0.22, 0.34), vec3(0.52, 0.34, 0.22), pow(s, 2.2));
    vec3 cLit = vec3(1.52, 1.04, 0.62);
    col = mix(col, mix(cDark, cLit, smoothstep(0.45, 0.72, cl) * (0.50 + 0.50 * pow(s, 2.0))), vapor * 0.85);
    col += vec3(5.8, 3.8, 1.8) * sunDisk(rd, sun, 0.014, 0.005);
    return col;
}

// Fast heightfield raymarch against max(terrain, water) + 6-step full-detail bisection
vec3 smTrace(vec3 ro, vec3 rd) {
    float t = 0.05, prevT = 0.0;
    float ceiling = SM_LEVEE + 0.30;
    if (ro.y > ceiling) {
        if (rd.y >= -0.0001) return vec3(-1.0, 0.0, 0.0);
        t = max(t, (ro.y - ceiling) / (-rd.y));
        prevT = t;
    }
    float closing = max(0.22, max(-rd.y, 0.0) + 1.50 * length(rd.xz));
    for (int i = 0; i < SM_STEPS; i++) {
        vec3 p = ro + rd * t;
        if (p.y > ceiling + 0.1 && rd.y >= 0.0) return vec3(-1.0, 0.0, float(i));
        vec4 hx = smWorldToHex(p.xz);
        vec4 f = smSampleField(p.xz, hx.xy);
        float surf = max(smTerrainCoarse(p.xz, f, hx.xy), smWaterLevel(f));
        float gap = p.y - surf;
        if (gap <= 0.0) {
            float lo = prevT, hi = t;
            for (int j = 0; j < 6; j++) {
                float mid = 0.5 * (lo + hi);
                vec3 q = ro + rd * mid;
                vec4 hxq = smWorldToHex(q.xz);
                vec4 fq = smSampleField(q.xz, hxq.xy);
                float sq = max(smTerrainHeight(q.xz, fq, hxq.xy), smWaterLevel(fq));
                if (q.y > sq) lo = mid; else hi = mid;
            }
            return vec3(0.5 * (lo + hi), 1.0, float(i));
        }
        prevT = t;
        t += max(0.10 + 0.011 * t, min(gap / closing, 3.0));
        if (t > SM_FAR) break;
    }
    return vec3(-1.0, 0.0, float(SM_STEPS));
}

float smShadow(vec3 p, vec3 sun) {
    float vis = 1.0;
    float t = 0.30;
    for (int i = 0; i < 18; i++) {
        vec3 q = p + sun * t;
        if (q.y > SM_LEVEE + 0.25) break;
        vec4 hxq = smWorldToHex(q.xz);
        vec4 fq = smSampleField(q.xz, hxq.xy);
        float g = q.y - smTerrainCoarse(q.xz, fq, hxq.xy);
        vis = min(vis, clamp(0.5 + g / (0.08 + 0.07 * t), 0.0, 1.0));
        if (vis < 0.01) break;
        t += clamp(g * 0.72, 0.30 + 0.11 * t, 2.8);
    }
    return vis;
}

vec3 smTerrainNormal(vec2 xz, float eps) {
    vec2 e = vec2(eps, 0.0);
    vec4 hpx = smWorldToHex(xz + e.xy), hmx = smWorldToHex(xz - e.xy);
    vec4 hpz = smWorldToHex(xz + e.yx), hmz = smWorldToHex(xz - e.yx);
    float hx = smTerrainHeight(xz + e.xy, smSampleField(xz + e.xy, hpx.xy), hpx.xy) -
               smTerrainHeight(xz - e.xy, smSampleField(xz - e.xy, hmx.xy), hmx.xy);
    float hz = smTerrainHeight(xz + e.yx, smSampleField(xz + e.yx, hpz.xy), hpz.xy) -
               smTerrainHeight(xz - e.yx, smSampleField(xz - e.yx, hmz.xy), hmz.xy);
    return normalize(vec3(-hx, 2.0 * eps, -hz));
}

vec3 smSocketColor(int kind) {
    if (kind == 1) return vec3(0.08, 0.85, 0.95); // inlet: cyan
    if (kind == 2) return vec3(0.98, 0.52, 0.10); // outlet: orange
    if (kind == 3) return vec3(0.96, 0.84, 0.22); // levee: gold
    if (kind == 4) return vec3(0.10, 0.36, 0.86); // open-water: blue
    return vec3(0.32, 0.42, 0.24);                // mudbank: olive
}

int smNearestEdgeDir(vec2 local) {
    float ang = atan(local.y, local.x);
    if (ang < 0.0) ang += TAU;
    return int(mod(floor(ang / (TAU / 6.0) + 0.5), 6.0));
}

vec3 smDebugOverlay(vec3 p, vec3 n, vec4 field, vec4 hx, vec4 cellData, float ground, float waterLvl, float footprint) {
    bool inGrid = smInHexGrid(hx.zw);
    float relief = 0.38 + 0.62 * max(dot(n, normalize(vec3(-0.4, 0.85, 0.3))), 0.0);
    vec2 localUnit = hx.xy / SM_HEX_SPACING;
    float edgeDist = hexEdgeDistance(localUnit);
    float hexLine = inGrid ? (1.0 - smoothstep(0.012, 0.032, edgeDist)) : 0.0;
    int kindBits = int(cellData.r + 0.5);
    int levelBits = int(cellData.g + 0.5);
    float status = inGrid ? cellData.b : -4.0;
    float meta = cellData.a;
    int dir = smNearestEdgeDir(hx.xy);
    int edgeKind = (kindBits >> (dir * 3)) & 7;
    int edgeLevel = (levelBits >> (dir * 2)) & 3;

#if DEBUG_MODE == 1
    if (!inGrid) return vec3(0.10, 0.12, 0.13) * relief;
    vec3 base = status < -0.5 ? vec3(0.18, 0.16, 0.22)
              : status > 2.5 ? vec3(0.54, 0.44, 0.22)
              : status > 1.5 ? vec3(0.10, 0.24, 0.42)
              : status > 0.5 ? vec3(0.10, 0.36, 0.38)
              : vec3(0.24, 0.30, 0.18);
    vec3 col = base * relief;
    float edgeBand = 1.0 - smoothstep(0.025, 0.12, edgeDist);
    float lvlRing = smoothstep(0.12, 0.145, edgeDist) * (1.0 - smoothstep(0.165, 0.195, edgeDist));
    vec3 lvlCol = edgeLevel == 0 ? vec3(0.15, 0.55, 0.95) : (edgeLevel == 1 ? vec3(0.45, 0.95, 0.55) : vec3(1.0, 0.92, 0.45));
    col = mix(col, smSocketColor(edgeKind), edgeBand * 0.88);
    col = mix(col, lvlCol, lvlRing * 0.85);
    col = mix(col, vec3(0.05), hexLine * 0.75);
    return col;
#elif DEBUG_MODE == 2
    return n * 0.5 + 0.5;
#elif DEBUG_MODE == 3
    if (!inGrid) return vec3(0.10, 0.12, 0.13) * relief;
    vec3 col = vec3(0.16, 0.18, 0.15) * relief;
    if (status > 1.5 && status < 2.5) {
        col = vec3(0.08, 0.52, 0.95) * (0.55 + 0.45 * relief);
    } else if (status > 0.5 && status < 1.5) {
        float normDist = clamp(meta / 10.0, 0.0, 1.0);
        vec3 drainCol = mix(vec3(0.05, 0.88, 0.78), vec3(0.65, 0.95, 0.22), normDist);
        float pulse = 0.5 + 0.5 * sin(length(hx.xy) * 1.1 - iTime * 3.5 + meta * 1.4);
        col = drainCol * (0.55 + 0.45 * relief) + vec3(0.12, 0.22, 0.18) * pulse * smoothstep(0.0, 0.2, waterLvl - ground);
    } else if (status > 2.5) {
        col = vec3(0.72, 0.58, 0.24) * relief;
    } else if (status < -0.5 && status > -1.5) {
        col = vec3(1.0, 0.10, 0.14) * (0.65 + 0.35 * sin(iTime * 5.0));
    } else if (status < -1.5 && status > -2.5) {
        col = vec3(0.95, 0.48, 0.08) * (0.65 + 0.35 * relief);
    }
    col = mix(col, vec3(0.04), hexLine * 0.65);
    return col;
#elif DEBUG_MODE == 4
    float shoreDist = field.b;
    float depth = max(waterLvl - ground, 0.0);
    vec2 wm = shorelineWaveMask(max(shoreDist, 0.0), depth, iTime * FLOOD_WAVE, 1.45, footprint);
    vec3 dryCol = mix(vec3(0.28, 0.24, 0.18), vec3(0.12, 0.14, 0.11), clamp(-shoreDist / 5.0, 0.0, 1.0));
    vec3 wetCol = mix(vec3(0.06, 0.72, 0.82), vec3(0.04, 0.14, 0.36), clamp(shoreDist / 6.0, 0.0, 1.0));
    vec3 col = shoreDist >= 0.0 ? wetCol : dryCol;
    col = mix(col, vec3(0.96, 0.98, 1.0), wm.y * 0.90);
    float shoreLine = 1.0 - smoothstep(0.0, 0.28, abs(shoreDist));
    col = mix(col, vec3(1.0, 0.88, 0.35), shoreLine * 0.85);
    return col;
#elif DEBUG_MODE == 5
    float clearance = ground - (SM_TEST_TIDE + field.g);
    vec3 col;
    if (clearance < 0.0) {
        col = mix(vec3(0.04, 0.16, 0.44), vec3(0.14, 0.56, 0.78), clamp(1.0 + clearance / 1.1, 0.0, 1.0));
    } else if (clearance < 0.75) {
        col = mix(vec3(0.68, 0.50, 0.24), vec3(0.42, 0.66, 0.28), clearance / 0.75);
    } else {
        col = mix(vec3(0.20, 0.86, 0.42), vec3(0.96, 0.99, 0.86), clamp((clearance - 0.75) / 0.55, 0.0, 1.0));
    }
    col *= (0.45 + 0.55 * relief);
    float testLine = 1.0 - smoothstep(0.0, 0.045, abs(clearance));
    float leveeLine = 1.0 - smoothstep(0.0, 0.055, abs(ground - 1.15));
    col = mix(col, vec3(1.0, 0.28, 0.15), testLine);
    col = mix(col, vec3(1.0, 1.0, 1.0), leveeLine * 0.85);
    return col;
#elif DEBUG_MODE == 6
    if (!inGrid) return vec3(0.09, 0.10, 0.12) * relief;
    vec3 col = vec3(0.32, 0.34, 0.33) * relief;
    if (status < -2.5) {
        col = vec3(0.14, 0.16, 0.19) * relief;
    } else if (status < -1.5) {
        int cMask = int(meta + 0.5);
        bool onConflictEdge = ((cMask >> dir) & 1) == 1;
        col = mix(vec3(0.92, 0.46, 0.08), smSocketColor(edgeKind), 0.32) * (0.55 + 0.45 * relief);
        if (onConflictEdge && edgeDist < 0.11) {
            col = mix(vec3(1.0, 0.92, 0.25), vec3(1.0, 0.18, 0.08), 0.5 + 0.5 * sin(iTime * 6.0));
        }
    } else if (status < -0.5) {
        int fMask = int(meta + 0.5);
        bool onConflictEdge = ((fMask >> dir) & 1) == 1;
        float hatch = smoothstep(0.35, 0.65, sin((hx.x + hx.y) * 2.4) * sin((hx.x - hx.y) * 2.4));
        float pulse = 0.72 + 0.28 * sin(iTime * 5.0);
        col = mix(vec3(0.95, 0.06, 0.12), vec3(1.0, 0.92, 0.88), hatch * 0.35) * pulse;
        if (onConflictEdge && edgeDist < 0.13) {
            col = vec3(1.0, 1.0, 0.25);
        }
    } else if (status > 2.5) {
        col = vec3(0.56, 0.48, 0.32) * relief;
    } else if (status > 0.5) {
        col = vec3(0.20, 0.42, 0.48) * relief;
    }
    col = mix(col, vec3(0.03), hexLine * 0.75);
    return col;
#else
    return vec3(0.0);
#endif
}

vec3 renderSaltMarsh(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float yaw = CAMERA_YAW * 0.85;
    vec3 target = vec3(0.5, 0.35, 3.0);
    vec2 orbit = rot2(yaw) * vec2(-16.0, -37.0);
    vec3 ro = vec3(orbit.x, 12.2, orbit.y);
    vec3 rd = cameraRay(cameraMatrix(ro, target, 0.0), uv, 1.65);
    vec3 sun = smSunDir();
    vec3 skyCol = smSky(rd, sun);

    vec3 hit = smTrace(ro, rd);
    if (hit.x < 0.0) {
#if DEBUG_MODE != 0
        return linearToSrgb(tonemapAgX(skyCol * 0.82));
#else
        return skyCol;
#endif
    }

    vec3 p = ro + rd * hit.x;
    float footprint = max(0.002, 2.0 * hit.x / (iResolution.y * 1.65));
    vec4 hx = smWorldToHex(p.xz);
    vec4 field = smSampleField(p.xz, hx.xy);
    vec4 cellData = smSampleCell(hx.zw);
    float ground = smTerrainHeight(p.xz, field, hx.xy);
    float waterLvl = smWaterLevel(field);
    float depth = max(waterLvl - ground, 0.0);
    vec3 n = smTerrainNormal(p.xz, max(0.32, footprint * 0.95));

#if DEBUG_MODE != 0
    vec3 dbg = smDebugOverlay(p, n, field, hx, cellData, ground, waterLvl, footprint);
    return mix(dbg, vec3(0.14, 0.17, 0.21), 1.0 - exp(-hit.x * 0.0024));
#endif

    // Rich coastal salt-marsh materials in linear space (inspired by 08_tidal_marsh.glsl)
    float seedShift = SEED * 0.73;
    float micro = 0.5 + 0.5 * fbm(p.xz * 1.15 + seedShift, 3);
    float patchN = 0.5 + 0.5 * fbm(p.xz * 0.14 - seedShift, 3);
    float glassN = 0.5 + 0.5 * fbm(p.xz * 0.085 + vec2(4.2, -2.7), 3);
    float detailFade = 1.0 - smoothstep(0.03, 0.24, footprint);
    float leveeMask = max(field.a, 0.0);

    // Golden-olive Spartina cordgrass & russet glasswort drifts
    vec3 cordgrass = mix(vec3(0.062, 0.115, 0.026), vec3(0.32, 0.225, 0.058), clamp(patchN + 0.35 * (micro - 0.5), 0.0, 1.0));
    vec3 glasswort = vec3(0.22, 0.085, 0.038);
    vec3 sward = mix(cordgrass, glasswort, smoothstep(0.55, 0.80, glassN) * 0.52);

    // Footprint-filtered cordgrass blade streaks
    float bladeVal = valueNoise(vec2(p.x + 0.42 * p.z, p.z) * vec2(7.5, 2.2) + 2.2 * micro);
    sward *= 0.82 + 0.40 * bladeVal * detailFade;

    // Glossy dark wet intertidal mudflats along creek banks drying to estuarine clay
    float heightAboveWater = ground - waterLvl;
    float wetness = 1.0 - smoothstep(0.03, 0.62, heightAboveWater);
    vec3 mud = mix(vec3(0.068, 0.055, 0.040), vec3(0.185, 0.148, 0.098), micro) * (0.46 + 0.54 * (1.0 - wetness));

    // Raised dry earthen levee embankment: sun-baked sandy loam & sparse dry upland straw
    vec3 leveeSoil = mix(vec3(0.22, 0.17, 0.10), vec3(0.38, 0.31, 0.17), micro);
    float grassMask = smoothstep(0.58, 0.88, ground + 0.16 * (micro - 0.5)) * (1.0 - 0.68 * leveeMask);
    vec3 albedo = mix(mud, sward, grassMask);
    albedo = mix(albedo, leveeSoil, smoothstep(0.24, 0.76, leveeMask));

    // Subtle footprint-filtered micro-bump normal
    vec2 bn = vec2(valueNoise(p.xz * 2.6 + vec2(0.12, 0.0)) - valueNoise(p.xz * 2.6 - vec2(0.12, 0.0)),
                   valueNoise(p.xz * 2.6 + vec2(0.0, 0.12)) - valueNoise(p.xz * 2.6 - vec2(0.0, 0.12)));
    n = normalize(n + vec3(bn.x, 0.0, bn.y) * (0.34 * detailFade));

    // Warm late-afternoon sun + cool coastal sky hemisphere + soft shadows
    float vis = smShadow(p + n * 0.06, sun);
    vec3 sunCol = vec3(3.15, 2.02, 1.08);
    vec3 skyAmb = hemisphereLight(n, vec3(0.20, 0.32, 0.50), vec3(0.09, 0.075, 0.05));
    float ndl = max(dot(n, sun), 0.0);
    vec3 col = albedo * (skyAmb + sunCol * ndl * vis);

    // Glossy wet intertidal mudbank specular sheen + backlit golden cordgrass glow
    float wetSpecMask = wetness * (1.0 - grassMask);
    col += specularGGX(n, -rd, sun, 0.20, vec3(0.04)) * sunCol * vis * wetSpecMask * 1.45;
    float swardBack = grassMask * pow(clamp(dot(rd, sun), 0.0, 1.0), 3.0) * vis;
    col += albedo * vec3(1.55, 1.25, 0.45) * swardBack * 0.55;

    // Reflective tidal water with gentle organic WavesMask shoreline ripples & silky coastal Fresnel reflections
    if (depth > 0.0) {
        float organicWarp = 0.62 * (valueNoise(p.xz * 0.58 + vec2(iTime * 0.10, 0.0)) - 0.5);
        float shoreDist = max(field.b + organicWarp, 0.0);
        vec2 shoreWM = shorelineWaveMask(shoreDist, depth, iTime * FLOOD_WAVE, 1.55, footprint);
        float wfp = footprint / max(abs(rd.y), 0.15);
        vec2 wp = p.xz + 0.70 * vec2(valueNoise(p.xz * 0.28) - 0.5, valueNoise(p.xz * 0.28 + 9.4) - 0.5);
        vec4 w0 = waterWaveD(wp, iTime * FLOOD_WAVE, normalize(vec2(0.35, 0.94)), 2.5, 0.009 * FLOOD_WAVE, max(depth, 0.15), wfp);
        vec4 w1 = waterWaveD(wp + vec2(7.3, 4.1), iTime * FLOOD_WAVE, normalize(vec2(-0.72, 0.69)), 1.35, 0.0055 * FLOOD_WAVE, max(depth, 0.15), wfp);
        vec4 w2 = waterWaveD(wp + vec2(-3.1, 11.7), iTime * FLOOD_WAVE, normalize(vec2(0.88, -0.47)), 0.82, 0.0032 * FLOOD_WAVE, max(depth, 0.15), wfp);
        vec2 shoreGrad = vec2(smSampleFieldRaw(p.xz + vec2(0.55, 0.0)).b - smSampleFieldRaw(p.xz - vec2(0.55, 0.0)).b,
                              smSampleFieldRaw(p.xz + vec2(0.0, 0.55)).b - smSampleFieldRaw(p.xz - vec2(0.0, 0.55)).b);
        vec2 shoreDir = length(shoreGrad) > 1e-4 ? normalize(shoreGrad) : vec2(0.0, 1.0);
        vec2 slope = w0.yz + w1.yz + w2.yz + shoreDir * (shoreWM.x * 0.65);
        vec3 wn = normalize(vec3(-slope.x, 1.0, -slope.y));

        vec3 v = -rd;
        float F = fresnelDielectric(max(dot(wn, v), 0.0), 1.0, 1.333);
        vec3 reflDir = reflect(rd, wn);
        vec3 reflCol = smSky(normalize(vec3(reflDir.x, max(reflDir.y, 0.012), reflDir.z)), sun) * (0.72 + 0.28 * vis);

        float optPath = depth / max(abs(rd.y), 0.24);
        vec3 trans = beerTransmittance(SM_EXTINCTION, optPath);
        vec3 waterCol = col * 0.48 * trans + SM_WATER_BODY * (skyAmb + sunCol * 0.32) * (1.0 - trans);
        vec3 glint = specularGGX(wn, v, sun, mix(0.045, 0.16, smoothstep(0.03, 0.22, footprint)), vec3(0.02037)) * sunCol * vis * 2.6;
        vec3 surface = waterCol * (1.0 - F) + reflCol * F + glint;
        // Delicate organic foam wisps breaking up naturally along the wet bank margin
        float foamPatch = smoothstep(0.32, 0.76, valueNoise(p.xz * 1.9 + vec2(iTime * 0.14, -iTime * 0.08)));
        float shoreEdge = (1.0 - smoothstep(0.0, 0.48, shoreDist)) * shoreWM.y * foamPatch;
        surface = mix(surface, vec3(0.76, 0.78, 0.74) * (skyAmb + sunCol * 0.35 * vis), shoreEdge * 0.34);
        col = mix(col * 0.68, surface, smoothstep(0.0, 0.055, depth));
    }

    // In beauty mode, when viewing a failed seed, outline the exact failing cell & conflicting neighbors
    if (smInHexGrid(hx.zw) && cellData.b < -0.5 && cellData.b > -2.5) {
        float edgeDist = hexEdgeDistance(hx.xy / SM_HEX_SPACING);
        float rim = 1.0 - smoothstep(0.02, 0.085, edgeDist);
        float pulse = 0.65 + 0.35 * sin(iTime * 5.0);
        vec3 alertCol = cellData.b > -1.5 ? vec3(1.8, 0.10, 0.12) * pulse : vec3(1.4, 0.55, 0.08);
        col = mix(col, alertCol, rim * 0.90);
    }

    // Subtle warm coastal horizon haze
    float haze = 1.0 - exp(-hit.x * 0.0022);
    col = mix(col, smSky(normalize(vec3(rd.x, 0.03, rd.z)), sun) * 0.90, haze);
    return col;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = renderSaltMarsh(fragCoord);
#if DEBUG_MODE == 0
    col = linearToSrgb(tonemapAgX(col * 1.15));
#endif
    fragColor = vec4(col + ditherTPDF(fragCoord, iFrame), 1.0);
}
