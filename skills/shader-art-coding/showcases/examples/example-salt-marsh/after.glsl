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

const vec3 SM_EXTINCTION = vec3(1.18, 0.86, 1.38); // warm amber-olive estuarine silt attenuation (1/m)
const vec3 SM_WATER_BODY = vec3(0.012, 0.047, 0.053);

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

    float trunkAxis = 2.85 * sin(p.y * 0.285 + 0.5) - 1.5 + 0.65 * sin(p.y * 0.6);
    float dTrunk = abs(p.x - trunkAxis);
    float forkY = -2.0;
    float branchSpan = max(p.y - forkY, 0.0);
    float leftAxis = trunkAxis - 0.62 * branchSpan - 2.2 * sin(branchSpan * 0.14);
    float rightAxis = trunkAxis + 0.58 * branchSpan + 2.7 * sin(branchSpan * 0.25);
    float dLeft = p.y > forkY ? abs(p.x - leftAxis) : length(p - vec2(trunkAxis, forkY));
    float dRight = p.y > forkY ? abs(p.x - rightAxis) : length(p - vec2(trunkAxis, forkY));
    // Join the secondary creek to the lower trunk before it narrows.
    float oxbow = smoothstep(-10.0, -4.5, p.y) * (1.0 - smoothstep(-1.0, 5.8, p.y));
    float sideAxis = rightAxis + (7.0 + 2.5 * sin(p.y * 0.29)) * oxbow;
    float dTributary = abs(p.x - sideAxis) + max(max(-p.y - 10.0, p.y - 5.8), 0.0);

    float mainD = p.y <= forkY ? dTrunk : min(dLeft, dRight);
    float lvl = smoothstep(-6.0, 6.0, p.y);
    float chH = channelCrossSection(mainD, mix(0.65, 0.45, lvl), mix(5.9, 3.15, lvl), mix(SM_BED_L0, SM_BED_L1, lvl), SM_BANK).x;
    float tribH = channelCrossSection(dTributary, 0.35, 2.0, SM_BED_L1, SM_BANK).x;
    h = min(h, min(chH, tribH));

    // Raised dry earthen levee ridge flanking the eastern side of the fork (crest datum SM_LEVEE = 1.48 m)
    float leveeAxis = 13.5 + 2.0 * sin(p.y * 0.08) + 3.5*smoothstep(9.0,19.0,p.y);
    float dLevee = length(vec2(p.x - leveeAxis, max(abs(p.y - 3.0) - 14.0, 0.0)));
    float lvH = channelCrossSection(dLevee, 0.70, 3.10, SM_LEVEE, SM_BANK).x;
    float lvMask = clamp((lvH - SM_BANK) / (SM_LEVEE - SM_BANK), 0.0, 1.0);
    // The ridge profile returns SM_BANK outside its support. A global max
    // would dam every channel. Blend only within the earthen apron.
    h = mix(h, max(h, lvH), 1.0 - smoothstep(2.6, 3.6, dLevee));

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
    float win = hexInteriorWindow(hexLocal / SM_HEX_SPACING, 0.32);
    if (win <= 0.001) return vec2(0.0);
    vec2 seedOff = vec2(SEED * 2.31, SEED * 1.17);
    vec2 w = vec2(valueNoise(xz * 0.16 + seedOff) - 0.5,
                  valueNoise(xz * 0.16 - seedOff + vec2(11.3, 5.7)) - 0.5);
    return w * (1.75 * win);
}

vec4 smSampleField(vec2 xz, vec2 hexLocal) {
#if DEBUG_MODE == 0
    vec2 q = xz + smOrganicWarp(xz, hexLocal);
    if (!smHasBakedMap()) {
        q += vec2(0.79,0.41) * (valueNoise(xz * 0.8) - 0.5)
           + vec2(0.18,-0.16) * (valueNoise(xz * 2.7) - 0.5)
           + vec2(0.044,0.059) * (valueNoise(xz * 7.5) - 0.5);
    }
    vec4 f0 = smSampleFieldRaw(q);
    // Erosion displaces the bed, but the free surface still follows
    // the broad hydraulic grade along the unwarped fallback creek.
    if (!smHasBakedMap()) f0.g=0.14*smoothstep(-16.0,-4.0,xz.y);
    // Broaden steep intertidal bank corners & creek confluences with a gentle 4-tap fillet
    // while keeping raised dry levees (f0.a > 0.04) and deep open water untouched.
    if (smHasBakedMap() && f0.a < 0.04 && f0.r > -0.78 && f0.r < 0.855) {
        const float r = 0.95;
        vec4 fx1 = smSampleFieldRaw(q + vec2(r, 0.0));
        vec4 fx2 = smSampleFieldRaw(q - vec2(r, 0.0));
        vec4 fz1 = smSampleFieldRaw(q + vec2(0.0, r));
        vec4 fz2 = smSampleFieldRaw(q - vec2(0.0, r));
        float smoothH = 0.44 * f0.r + 0.14 * (fx1.r + fx2.r + fz1.r + fz2.r);
        float smoothB = 0.44 * f0.b + 0.14 * (fx1.b + fx2.b + fz1.b + fz2.b);
        float filletW = smoothstep(-0.78, -0.20, f0.r) * (1.0 - smoothstep(0.68, 0.855, f0.r));
        f0.r = mix(f0.r, smoothH, filletW * 0.85);
        f0.b = mix(f0.b, smoothB, filletW * 0.70);
    }
    return f0;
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

// Macro height for distant reflection probes
float smTerrainCoarse(vec2 xz, vec4 field, vec2 hexLocal) {
    float h = field.r;
    float win = hexInteriorWindow(hexLocal / SM_HEX_SPACING, 0.24);
    float bankMask = smoothstep(0.18, 0.78, h);
    float leveeMask = max(field.a, 0.0);
    float n0 = valueNoise(xz * 0.24 + vec2(SEED * 1.7, SEED * 0.9)) - 0.5;
    float bankZone = smoothstep(-0.35, 0.20, h) * (1.0 - smoothstep(0.56, 0.90, h));
    float asym = (valueNoise(xz * 0.13 + vec2(SEED * 0.71, -SEED * 0.43)) - 0.5) * 0.30;
    return h + win * (0.16 * n0 * bankMask * (1.0 - 0.72 * leveeMask)) + asym * bankZone * (1.0 - leveeMask);
}

// Lean C1-continuous macro terrain height for bisection & macro normals (world-space seamless across hex joins;
// fine micro-relief is applied analytically once at the hit point for sharper detail & higher GPU speed).
float smTerrainHeight(vec2 xz, vec4 field, vec2 hexLocal) {
    float h = field.r;
    float win = hexInteriorWindow(hexLocal / SM_HEX_SPACING, 0.24);
    float leveeMask = max(field.a, 0.0);
    float bankMask = smoothstep(0.18, 0.78, h);
    vec2 seedOff = vec2(SEED * 1.7, SEED * 0.9);
    float n0 = valueNoise(xz * 0.24 + seedOff) - 0.5;
    float n1 = valueNoise(xz * 0.62 - seedOff * 0.5) - 0.5;

    // Seamless world-space creek bank sculpting: inner point-bar mud deposition shelf vs terraced outer scarp
    float bankZone = smoothstep(-0.35, 0.20, h) * (1.0 - smoothstep(0.56, 0.90, h)) * (1.0 - leveeMask);
    float asym = valueNoise(xz * 0.13 + vec2(SEED * 0.71, -SEED * 0.43)) - 0.5;
    // Flatten the accumulating bank at mean high water. Cut narrow
    // drainage grooves through that bench with smaller slumps above.
    float berm = 0.20 + field.g;
    float shelf = smoothstep(-0.30,0.32,asym);
    float rill = valueNoise(xz*3.3+2.6*n1);
    float lobes = valueNoise(xz*10.0+2.0*n0);
    float pointBar = bankZone * (0.24*asym + shelf*0.8*(berm-h)
                  -0.059*smoothstep(0.49,0.96,rill)+0.024*(lobes-0.45));
    // Wave-cut micro-terracing & slumped mud shelves along steeper outer banks
    float slumpPhase = (h - 0.08) * 14.0 + 2.4 * n1;
    float terrace = 0.036 * sin(slumpPhase) * bankZone * (1.0 - smoothstep(-0.32, 0.16, asym));

    // Marsh plain broad undulation + world-space tussock hummocks
    float plainBroad = 0.24 * n0 * win;
    float plainMicro = 0.19 * n1 * bankMask * (1.0 - 0.80 * leveeMask);

    // Sculpted dry levee: compacted crown micro-relief (>= 0 so dry crest never drops below SM_LEVEE = 1.48 m)
    float crownMask = smoothstep(0.52, 0.92, leveeMask);
    float shoulderMask = smoothstep(0.08, 0.45, leveeMask) * (1.0 - crownMask);
    float leveeCrown = (0.060 * (1.0 - abs(2.0 * valueNoise(xz * 0.55 + seedOff) - 1.0)) + 0.024 * abs(n1)) * crownMask;
    float leveeShoulder = 0.055 * n1 * shoulderMask;

    return h + (1.0 - crownMask) * (plainBroad * bankMask * (1.0 - 0.72 * leveeMask) + plainMicro) + pointBar + terrace + leveeCrown + leveeShoulder;
}

float smWaterLevel(vec4 field) {
    float surge = 0.035 * FLOOD_WAVE * sin(iTime * 0.55);
    return TIDE + field.g + surge;
}

vec3 smSunDir() {
    float a = -0.692 + SUN_ANGLE;
    return normalize(vec3(sin(a) * 0.95, 0.103 + 0.045 * cos(SUN_ANGLE), cos(a) * 0.95));
}

// Low sun, wind-sheared cloud deck and overlapping distant tidal islands.
vec3 smSky(vec3 rd, vec3 sun) {
    float y = max(rd.y,0.0);
    float d = length(rd-sun);
    float halo = exp(-3.6*d);
    vec3 col = mix(vec3(2.5,0.72,0.16),vec3(0.033,0.175,0.32),smoothstep(0.01,0.192,y));
    col += vec3(3.4,0.91,0.12)*halo*halo;
    vec2 q = rd.xz/(y+0.065);
    q = rot2(0.32)*q*vec2(1.04,2.38) + vec2(-0.024*iTime,3.1);
    float cl = fbm(q*0.65+0.72*fbm(q*0.36,3),6)+0.24*fbm(q*4.5,3);
    float cover = smoothstep(-0.11,0.18,cl)*smoothstep(0.007,0.125,y);
    vec3 vapor = mix(vec3(0.94,0.37,0.18)+halo*vec3(5.0,2.0,0.42),vec3(0.09,0.14,0.22)+halo*vec3(0.76,0.28,0.18),smoothstep(-0.12,0.27,cl));
    col = mix(col,vapor,cover*0.98);
    col += vec3(19.0,5.6,0.64)*exp(-22.0*d)+vec3(42.0,30.0,14.0)*sunDisk(rd,sun,0.014,0.0014);
    for(int i=0;i<3;i++){
        float k=float(i);
        vec2 a=normalize(rd.xz+vec2(0.00001,0.0));
        float h=0.018-0.019*k+(0.048-0.018*k)*fbm(a*(3.5+k*4.0)+k*17.0,5);
        h+=0.004*valueNoise(a*177.0+k)+0.003*valueNoise(a*537.0)+0.0025*valueNoise(a*1045.0);
        vec3 hill=mix(vec3(0.61,0.38,0.24),vec3(0.052,0.087,0.138),k*0.5);
        col=mix(col,hill+vec3(1.79,0.62,0.17)*halo*halo*(1.0-0.24*k),1.0-smoothstep(h-0.002,h+0.002,rd.y));
    }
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
        float surf = max(smTerrainHeight(p.xz, f, hx.xy), smWaterLevel(f));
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
        t += max(0.016 + 0.0028 * t, min(gap / closing, 3.0));
        if (t > SM_FAR) break;
    }
    return vec3(-1.0, 0.0, float(SM_STEPS));
}

// Occupancy is set by time above mean water, not instantaneous wash.
float smHabitat(vec4 f, float root) {
    return smoothstep(0.20,0.54,root-f.g-SM_TEST_TIDE)*(1.0-smoothstep(0.16,0.62,f.a));
}

// Gusts advect across the channel. Water responds before the bending stems.
float smGust(vec2 x, float time) {
    vec2 w=rot2(-0.57)*x;
    return smoothstep(0.16,0.86,valueNoise(w*vec2(0.44,0.21)-vec2(time*0.86,0.0))
                              +0.16*sin(w.x*3.35-5.72*time+sin(w.y)));
}

float smShadow(vec3 p, vec3 sun) {
    float vis = 1.0;
    float t = 0.065;
    for (int i = 0; i < 18; i++) {
        vec3 q = p + sun * t;
        if (q.y > SM_LEVEE + 0.25) break;
        vec4 hxq = smWorldToHex(q.xz);
        vec4 fq = smSampleField(q.xz, hxq.xy);
        float bed=smTerrainHeight(q.xz,fq,hxq.xy);
        float canopy=smHabitat(fq,bed)*(0.095+0.28*valueNoise(q.xz*1.27+SEED));
        float g = q.y - bed - canopy;
        vis = min(vis, clamp(0.5 + g / (0.11 + 0.051 * t), 0.0, 1.0));
        if (vis < 0.01) break;
        t += clamp(g * 0.72, 0.094 + 0.112 * t, 2.8);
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
    float ang = dot(local,local) > 0.0 ? atan(local.y, local.x) : 0.0;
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

// Trace through the entire reed layer, independent of the ground hit.
// Otherwise a distant water hit can clip the tips of a nearer reed bed.
// Composite from front to back, terminating once the row is opaque.
vec3 smReeds(vec3 col, vec3 ro, vec3 rd, float angularPixel, vec3 sun, float dist, vec2 forward) {
    vec2 across=vec2(forward.y,-forward.x);
    float speed=dot(rd.xz,forward);
    if(speed<0.01 || rd.y>=-0.002) return col;
    float pitch=0.070;
    float first=max(0.0,(ro.y-2.08)/(-rd.y));
    float last=min(dist,(ro.y-0.45)/(-rd.y));
    if(first>last || first>67.0) return col;
    // Keep pitch constant across all rays so the roots remain in place.
    float axis=dot(ro.xz,forward);
    float row=floor((axis+first*speed)/pitch);
    float light=pow(max(0.0,dot(sun,rd)),4.0);
    float thru=1.0;
    vec3 scatter=vec3(0.0);
    for(int j=0;j<192;j++,row+=1.0){
        float along=dot(ro.xz+rd.xz*((row*pitch-axis)/speed),across);
        float jitter=0.85*(valueNoise(vec2(along*4.2,row))-0.5);
        float travel=((row+jitter)*pitch-axis)/speed;
        if(travel>last || thru<0.006) break;
        if(travel<first) continue;
        vec3 q=ro+rd*travel;
        float fp=angularPixel*travel;
        float lod=1.0-smoothstep(27.0,67.0,travel);
        vec4 hx=smWorldToHex(q.xz);
        vec4 field=smSampleField(q.xz,hx.xy);
        if(field.r<0.44 || field.a>0.74) continue;
        float root=smTerrainHeight(q.xz,field,hx.xy);
        float y=q.y-root;
        if(y<0.0 || y>0.92) continue;
        float patchiness=valueNoise(q.xz*1.27+SEED);
        float bunch=valueNoise(q.xz*4.5+vec2(3.0,SEED));
        float spread=smHabitat(field,root+0.19*(patchiness-0.5)+0.23*(bunch-0.5));
        // Isolated pioneer clumps colonize the lower margin.
        float pioneer=smoothstep(0.66,0.96,bunch)*smoothstep(0.12,0.29,root-field.g-SM_TEST_TIDE);
        spread=max(spread,0.63*pioneer*(1.0-smoothstep(0.0,0.22,field.a)));
        if(spread<0.014) continue;
        float glass=smoothstep(-0.035,0.22,fbm(q.xz*0.112+vec2(4.2,-2.7),3)+0.12*(bunch-0.5));
        float height=(0.145+0.41*patchiness+0.16*bunch)*(1.0-0.56*glass)*mix(0.45,1.0,spread);
        float h=y/max(0.001,height);
        if(h>1.36) continue;
        float gust=smGust(q.xz,iTime-0.16);
        float bend=y*y*(0.50+1.07*gust+0.13*sin(5.0*iTime+row))*dot(across,vec2(0.84,0.54));
        float x=dot(across,q.xz)-bend;
        float u=x*6.7+hash12(vec2(row,SEED));
        float gold=smoothstep(-0.14,0.18,fbm(q.xz*0.14-SEED*0.73,3)+0.12*(patchiness-0.5));
        vec3 leaf=mix(vec3(0.046,0.094,0.014),vec3(0.38,0.192,0.045),gold);
        leaf=mix(leaf,vec3(0.25,0.024,0.012),glass);
        // Occlusion along the light direction determines which stems catch the rim.
        float ahead=valueNoise((q.xz+sun.xz*0.56)*1.27+SEED);
        float lit=smoothstep(-0.13,0.23,y+0.56*sun.y-0.15-0.37*ahead);
        vec3 irradiance=vec3(0.22,0.33,0.46)+vec3(1.75,0.94,0.31)*lit*(0.55+light);
        for(int b=0;b<7;b++){
            float side=float(b)-3.0;
            float lean=hash12(vec2(row,side+9.0))-0.5;
            float offset=u-side*(0.041+0.34*y+0.8*y*y)-lean*(0.34+0.83*y+1.24*y*y);
            vec2 id=vec2(floor(offset),row+float(b)*381.0);
            vec2 r=hash22(id);
            float tip=0.49+0.72*r.y+0.13*smoothstep(0.91,1.0,r.y);
            float t=h/tip;
            float edge=abs(fract(offset)-0.22-0.56*r.x)/6.7;
            float width=mix(0.0031,0.007,glass)*(0.65+0.82*r.x)*(1.0-0.88*min(t,1.0));
            float plume=step(0.938,r.y)*smoothstep(0.72,0.83,t)*(1.0-glass);
            width+=plume*0.0046*(0.82+0.18*sin(t*108.0));
            float aa=0.53*fp;
            float alpha=max(0.0,min(aa,edge+width)-max(-aa,edge-width))/(2.0*aa);
            alpha*=(1.0-smoothstep(0.86,1.0,t))*smoothstep(0.0,0.28,spread-r.x*0.67);
            vec3 blade=mix(leaf,vec3(0.60,0.38,0.145),plume);
            float fold=smoothstep(0.0,width+fp,edge);
            blade*=0.76+0.61*fold;
            blade=mix(vec3(0.23,0.166,0.092),blade,smoothstep(0.02,0.48,t));
            blade*=irradiance*(0.26+0.84*t)*(0.40+1.05*r.x);
            alpha*=lod*smoothstep(0.0,0.068,y);
            scatter+=alpha*thru*blade;
            thru*=1.0-alpha;
        }
    }
    return scatter+thru*col;
}

// A loose skein of shorebirds crossing the inlet. Angular coordinates
// keep the flock on the horizon through changes of camera bearing.
float smFlight(vec3 rd, float pixel) {
    if (rd.y<0.025) return 0.0;
    float mask=0.0;
    vec2 angle=vec2(atan(rd.x,rd.z),asin(clamp(rd.y,0.0,1.0)));
    for(int i=0;i<11;i++){
        float k=float(i);
        vec2 r=hash22(vec2(k,13.0));
        float phase=(13.0+3.0*r.y)*iTime+21.0*r.x;
        float wing=0.54*sin(phase)*smoothstep(-0.95,0.12,sin(iTime*1.85+13.0*r.y))+0.18;
        float course=mod(iTime*0.041+1.18,TAU)-1.38;
        vec2 bird=vec2(course+k*0.036+0.017*r.x,
            0.066+0.027*r.y+0.011*sin(k*0.63+iTime*0.51)+0.0015*sin(phase));
        float span=0.0055+0.009*r.x;
        vec2 delta=angle-bird;
        delta.x=mod(delta.x+PI,TAU)-PI;
        vec2 p=delta/span;
        float x=abs(p.x);
        float y=p.y+0.13*p.x;
        float arc=x*(wing+0.62*(1.0-x));
        float edge=max(abs(y-arc)-(0.133-0.102*x),x-1.0);
        edge=min(edge,length(p*vec2(0.58,1.0))-0.135);
        float aa=pixel/span;
        mask=max(mask,1.0-smoothstep(-aa,aa,edge));
    }
    return mask;
}

// Saline wrack. Split hollow stems follow the high-water contour, with
// a thin contact shadow on the down-light side of each lodged fragment.
vec3 smWrack(vec3 mud, vec2 xz, vec2 grad, float wet, float fp, float vis) {
    if(wet<0.001 || fp>0.038) return mud;
    vec2 cell=floor(xz*5.0);
    for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++) {
        vec2 id=cell+vec2(i,j);
        vec2 r=hash22(id+SEED);
        vec2 d=xz-(id+r)*0.2;
        vec2 slope=smTerrainNormal((id+r)*0.2,0.13).xz;
        vec2 normal=rot2((r.x-0.5)*1.6)*(length(slope)>0.01 ? normalize(slope) : grad);
        vec2 tangent=vec2(-normal.y,normal.x);
        float u=dot(d,tangent);
        float v=dot(d,normal)+u*u*(r.y-0.5)*3.0;
        float halfLen=0.032+0.11*r.y;
        float halfW=0.0026+0.0032*r.x;
        float ends=1.0-smoothstep(halfLen-fp,halfLen+fp,abs(u));
        float mask=wet*ends*min(1.0,halfW/fp);
        float shade=1.0-smoothstep(0.0,0.006+fp,abs(v-0.006));
        float stalk=1.0-smoothstep(max(0.0,halfW-fp),halfW+fp,abs(v));
        mud*=1.0-0.67*mask*shade;
        vec3 straw=mix(vec3(0.029,0.018,0.012),vec3(0.42,0.24,0.094),r.y);
        mud=mix(mud,straw*(0.39+0.96*vis),mask*stalk);
    }
    return mud;
}

vec3 renderSaltMarsh(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float yaw = CAMERA_YAW * 0.85;
#if DEBUG_MODE == 0
    vec3 target = vec3(-2.1, 0.71, -2.55);
    vec2 orbit = rot2(yaw)*vec2(2.49,-10.8);
    vec3 ro = vec3(target.x+orbit.x,2.74,target.z+orbit.y);
    const float focal = 2.29;
#else
    vec3 target = vec3(0.5, 0.35, 3.0);
    vec2 orbit = rot2(yaw) * vec2(-16.0, -37.0);
    vec3 ro = vec3(orbit.x, 12.2, orbit.y);
    const float focal = 1.65;
#endif
    vec3 rd = cameraRay(cameraMatrix(ro, target, 0.0), uv, focal);
    vec3 sun = smSunDir();
    vec3 skyCol = smSky(rd, sun);

    vec3 hit = smTrace(ro, rd);
    if (hit.x < 0.0) {
#if DEBUG_MODE != 0
        return linearToSrgb(tonemapAgX(skyCol * 0.82));
#else
        return mix(skyCol,vec3(0.023,0.019,0.018),smFlight(rd,1.65/(iResolution.y*focal)));
#endif
    }

    vec3 p = ro + rd * hit.x;
    float footprint = max(0.002, 2.0 * hit.x / (iResolution.y * focal));
    vec4 hx = smWorldToHex(p.xz);
    vec4 field = smSampleField(p.xz, hx.xy);
    vec4 cellData = smSampleCell(hx.zw);
    float ground = smTerrainHeight(p.xz, field, hx.xy);
    float waterLvl = smWaterLevel(field);
    float depth = max(waterLvl - ground, 0.0);
    vec3 n = smTerrainNormal(p.xz, max(0.017, footprint * 0.90));

#if DEBUG_MODE != 0
    vec3 dbg = smDebugOverlay(p, n, field, hx, cellData, ground, waterLvl, footprint);
    return mix(dbg, vec3(0.14, 0.17, 0.21), 1.0 - exp(-hit.x * 0.0024));
#endif

    // Rich coastal salt-marsh materials in linear space (world-space continuous across all hex tile boundaries)
    float seedShift = SEED * 0.73;
    float micro = 0.5 + 0.5 * fbm(p.xz * 1.35 + seedShift, 3);
    float patchN = 0.5 + 0.5 * fbm(p.xz * 0.14 - seedShift, 3);
    float glassN = 0.5 + 0.5 * fbm(p.xz * 0.085 + vec2(4.2, -2.7), 3);
    float tussockN = ridgedFbm(p.xz * 1.35 + vec2(seedShift, -seedShift * 0.5), 3);
    float detailFade = 1.0 - smoothstep(0.025, 0.22, footprint);
    float fineFade = 1.0 - smoothstep(0.012, 0.11, footprint);
    float leveeMask = max(field.a, 0.0);
    float slopeAmt = clamp(1.0 - n.y, 0.0, 1.0);

    // Multi-scale Spartina cordgrass & russet glasswort drifts with tussock micro-clumping & trough AO
    vec3 oliveSward = vec3(0.048, 0.102, 0.022);
    vec3 goldenSward = vec3(0.31, 0.215, 0.052);
    vec3 cordgrass = mix(oliveSward, goldenSward, clamp((patchN - 0.4) * 4.4 + 0.35 * (micro - 0.5) + 0.18 * (tussockN - 0.5), 0.0, 1.0));
    vec3 glasswort = vec3(0.23, 0.078, 0.034);
    vec3 sward = mix(cordgrass, glasswort, smoothstep(0.49, 0.64, glassN) * 0.93);
    // Tussock root darkening in shaded hollows + footprint-filtered anisotropic grass blades
    float clumpAO = 0.74 + 0.26 * smoothstep(0.18, 0.82, tussockN);
    float bladeVal = valueNoise(vec2(p.x + 0.42 * p.z, p.z) * vec2(9.0, 2.6) + 2.4 * micro);
    sward *= clumpAO * (0.84 + 0.38 * bladeVal * detailFade);

    // Exposed intertidal mudflat & slumped bank scarp: capillary darkening + mineral silt banding
    float heightAboveWater = ground - waterLvl;
    float capillaryWet = exp(-max(heightAboveWater, 0.0) / 0.26);
    float dampZone = 1.0 - smoothstep(0.04, 0.72, heightAboveWater);
    float mudRipple = 0.5 + 0.5 * sin(field.b * 8.5 + 3.2 * fbm(p.xz * 0.95, 2));
    vec3 drySilt = mix(vec3(0.145, 0.118, 0.082), vec3(0.225, 0.182, 0.122), micro);
    vec3 wetSilt = mix(vec3(0.032, 0.027, 0.021), vec3(0.068, 0.056, 0.042), micro * 0.7 + 0.3 * mudRipple);
    vec3 mud = mix(drySilt, wetSilt, clamp(0.45 * dampZone + 0.65 * capillaryWet, 0.0, 1.0));
    // Darker humic peat strata exposed on steep eroded scarp faces
    float scarpStrata = smoothstep(0.08, 0.34, slopeAmt) * smoothstep(0.20, 0.78, ground);
    mud = mix(mud, vec3(0.042, 0.032, 0.022), scarpStrata * (0.45 + 0.35 * sin(ground * 22.0 + micro * 3.0)));

    // Tufted grass shoulder & dark wrack line along high-tide bank edge and levee toe
    float shoulderNoise = 0.22 * (tussockN - 0.5) + 0.14 * (micro - 0.5);
    float grassMask = smHabitat(field,ground+shoulderNoise) * (1.0 - smoothstep(0.20, 0.48, slopeAmt));
    // Wrack drift (dried dark sea-reeds & kelp litter at mean high-water line ~0.78 m)
    float wrackBand = exp(-((ground - 0.78) * (ground - 0.78)) / 0.014) * smoothstep(0.45, 0.78, fbm(p.xz * 0.85 + 3.1, 2));
    vec3 wrackCol = vec3(0.052, 0.042, 0.025);

    // Sculpted dry levee: grass-tufted lower shoulders transitioning organically to compacted clay-loam & shell-hash crown
    float crownNoise = 0.24 * (micro - 0.5) + 0.14 * (tussockN - 0.5);
    float crownMask = smoothstep(0.46, 0.84, leveeMask + crownNoise);
    float shoulderTufts = smoothstep(0.24, 0.70, tussockN * 0.70 + 0.40 * patchN) * (1.0 - crownMask) * smoothstep(0.05, 0.40, leveeMask);
    float shellHash = smoothstep(0.78, 0.94, valueNoise(p.xz * 9.5 + vec2(3.1 * micro, -2.4 * micro))) * fineFade;
    float crownTrack = smoothstep(0.32, 0.85, ridgedFbm(p.xz * 0.85 + seedShift, 2));
    vec3 leveeClay = mix(vec3(0.145, 0.112, 0.070), vec3(0.275, 0.218, 0.132), micro * 0.60 + 0.40 * crownTrack);
    // Warm compacted earth with subtle pale shell-hash flecks & dry wind-bleached upland sedge
    vec3 leveeCrown = mix(leveeClay, vec3(0.42, 0.37, 0.26), shellHash * 0.36);
    leveeCrown = mix(leveeCrown, vec3(0.24, 0.195, 0.085), smoothstep(0.52, 0.84, patchN) * 0.38);
    // Subtle moist toe darkening where levee base meets marsh plain
    float leveeToe = smoothstep(0.03, 0.18, leveeMask) * (1.0 - smoothstep(0.18, 0.44, leveeMask));
    vec3 leveeCol = mix(sward * 0.94, leveeCrown, crownMask);
    leveeCol = mix(leveeCol, cordgrass * 1.06, shoulderTufts * 0.72);
    leveeCol *= 1.0 - 0.18 * leveeToe * dampZone;

    vec3 albedo = mix(mud, sward, grassMask * (1.0 - 0.88 * crownMask));
    albedo = mix(albedo, leveeCol, smoothstep(0.08, 0.52, leveeMask));
    albedo = mix(albedo, wrackCol, wrackBand * 0.62 * (1.0 - crownMask));

    // Seamless world-space multi-scale micro-bump normal: wind-combed Spartina blades, compacted levee grain,
    // and smooth slumped wet-mud rills (carefully scaled so close-ups read organic, never pebbly/gravelly).
    vec2 grassCoord = rot2(0.42) * p.xz * vec2(1.45, 3.20) + seedShift;
    vec2 earthCoord = p.xz * mix(2.2, 3.4, crownMask) - seedShift * 0.6;
    vec3 gnGrass = gradientNoiseD(grassCoord);
    vec3 gnEarth = gradientNoiseD(earthCoord);
    vec3 gnFine = gradientNoiseD(p.xz * 6.8 + seedShift * 0.3);
    vec2 grassBump = rot2(-0.42) * gnGrass.yz * 0.105 + gnFine.yz * (0.045 * fineFade);
    vec2 earthBump = gnEarth.yz * 0.052 + gnFine.yz * (0.064 * fineFade) + gradientNoiseD(p.xz*23.0).yz*0.079*fineFade;
    vec2 microGrad = mix(earthBump, grassBump, grassMask * (1.0 - crownMask));
    // Gentle intertidal mud-ripple micro-ridges & drainage rills on exposed wet banks
    vec3 gnRill = gradientNoiseD(p.xz * vec2(1.6, 3.0) + vec2(field.b * 1.2, -field.b * 0.7));
    float mudRillW = dampZone * (1.0 - grassMask) * (1.0 - leveeMask) * 0.045 * detailFade;
    n = normalize(n + vec3(microGrad.x, 0.0, microGrad.y) * detailFade + vec3(gnRill.y, 0.0, gnRill.z) * mudRillW);

    // Warm late-afternoon sun + cool coastal sky hemisphere + soft shadows
    float vis = smShadow(p + (depth>0.0 ? vec3(0.0,0.02,0.0) : n*0.043), sun);
    vec3 sunCol = vec3(5.2, 2.55, 0.92);
    vec3 skyAmb = hemisphereLight(n, vec3(0.21, 0.34, 0.52), vec3(0.09, 0.075, 0.05));
    float ndl = max(dot(n, sun), 0.0);
    ndl = mix(ndl,0.12 + 0.35*ndl,crownMask);
    // Alternating silt and peat follow the slump contour. Fine granules
    // catch cool skylight in the pores left between wet drainage ribs.
    float siltMask=(1.0-grassMask)*(1.0-crownMask);
    float deposit=ground+0.016*fbm(p.xz*5.0,3);
    float seam=(1.0-smoothstep(0.012,0.040,footprint))*smoothstep(0.54,0.93,0.5+0.5*sin(94.0*deposit+micro*3.0));
    float grit=fbm(p.xz*37.0,3)*(1.0-smoothstep(0.006,0.022,footprint));
    // Raised lips of cohesive mud collect around fine runoff grooves.
    float channels=ridgedFbm(p.xz*vec2(9.0,4.5)+vec2(ground*4.0,0.0),3);
    float wetClay=smoothstep(0.16,0.78,channels);
    float grey=0.62+0.23*seam+0.48*grit+0.39*micro;
    albedo*=mix(1.0,max(0.18,grey)*(0.81+0.42*wetClay),siltMask);
    // Wide diffuse lobe for sky-lit wet clay below the direct sun.
    float nl=dot(n,sun);
    ndl=mix(ndl,0.36*(nl+sqrt(nl*nl+0.058)),siltMask);
    vec3 col = albedo * (skyAmb + sunCol * ndl * vis);
    col+=siltMask*vec3(0.006,0.012,0.019)*max(0.0,grey)*n.y;

    // Limit the microfacet peak on wet mud and weight reflected sky by pore saturation.
    float wetSpecMask = (1.0-smoothstep(0.22,0.46,heightAboveWater))*clamp(0.38 * dampZone + 0.85 * capillaryWet, 0.0, 1.0) * (1.0 - grassMask) * (1.0 - crownMask);
    float scarpTame = 1.0 - 0.57 * smoothstep(0.18, 0.48, slopeAmt);
    float mudRough = mix(0.58, 0.32, capillaryWet)*(1.13-0.28*wetClay);
    wetSpecMask*=mix(0.36,1.0,wetClay)*max(0.4,grey);
    vec3 gloss=specularGGX(n,-rd,sun,mudRough,vec3(0.036));
    col += gloss/(1.0+41.0*gloss) * sunCol * vis * wetSpecMask * scarpTame;
    float mudFres = fresnelDielectric(max(dot(n, -rd), 0.0), 1.0, 1.333) * capillaryWet * wetSpecMask * (0.45 + 0.55 * scarpTame);
    vec3 mudRefl = smSky(normalize(vec3(reflect(rd, n).x, max(reflect(rd, n).y, 0.025), reflect(rd, n).z)), sun);
    col = mix(col, col + min(mudRefl,vec3(1.3)), mudFres * 0.39);
    float swardBack = grassMask * (1.0 - crownMask) * pow(clamp(dot(rd, sun), 0.0, 1.0), 3.0) * vis;
    col += albedo * vec3(1.55, 1.25, 0.45) * swardBack * 0.55;

    float wrack=smoothstep(0.045,0.21,heightAboveWater)*(1.0-smoothstep(0.53,0.79,heightAboveWater));
    vec2 crossBank=length(n.xz)>0.001 ? normalize(n.xz) : vec2(1.0,0.0);
    col=smWrack(col,p.xz,crossBank,wrack*(1.0-0.47*grassMask),footprint,vis);

    // Reflective tidal water with non-periodic multi-scale capillary ripples (gradientNoiseD) + shallow Beer-Lambert silt glow
    if (depth > 0.0) {
        float organicWarp = 0.65 * (valueNoise(p.xz * 0.55 + vec2(iTime * FLOOD_WAVE * 0.10, 0.0)) - 0.5);
        float shoreDist = max(mix(3.0*depth,field.b+organicWarp,smoothstep(0.0,0.48,depth)),0.0);
        vec2 shoreWM = shorelineWaveMask(shoreDist, depth, iTime * FLOOD_WAVE, 1.55, footprint);
        float wfp = footprint / max(abs(rd.y), 0.15);
        float rippleFade = 1.0 - smoothstep(0.02, 0.25, wfp);
        float fineRippleFade = 1.0 - smoothstep(0.023, 0.127, wfp);
        float tFlow = iTime * FLOOD_WAVE;

        // Rotate each local derivative back into world space after scaling the two axes.
        vec2 q0 = rot2(0.76) * p.xz * vec2(0.91, 3.1) + vec2(-tFlow * 0.12, -tFlow * 1.12);
        vec2 q1 = rot2(0.13) * p.xz * vec2(1.8, 7.8) + vec2(-tFlow * 0.53, -tFlow * 1.43);
        vec2 q2 = rot2(0.47) * p.xz * vec2(3.9, 14.4) + vec2(-tFlow * 0.45, -tFlow * 2.17);
        vec3 rn0 = gradientNoiseD(q0);
        vec3 rn1 = gradientNoiseD(q1);
        vec3 rn2 = gradientNoiseD(q2);
        vec2 capSlope = (rot2(-0.76) * (rn0.yz * vec2(0.014,0.039)) + rot2(-0.13) * (rn1.yz * vec2(0.014,0.035))) * rippleFade
                      + (rot2(-0.47) * (rn2.yz * vec2(0.011,0.024))) * fineRippleFade;
        capSlope *= (0.35 + 0.65 * FLOOD_WAVE)*(0.51+0.96*smGust(p.xz,tFlow))
                  *smoothstep(0.0,0.095,depth);

        // Gentle non-periodic shoreline lapping wavelet strictly near wet bank margin
        vec2 shoreGrad = vec2(smSampleFieldRaw(p.xz + vec2(0.65, 0.0)).b - smSampleFieldRaw(p.xz - vec2(0.65, 0.0)).b,
                              smSampleFieldRaw(p.xz + vec2(0.0, 0.65)).b - smSampleFieldRaw(p.xz - vec2(0.0, 0.65)).b);
        vec2 shoreDir = length(shoreGrad) > 1e-4 ? normalize(shoreGrad) : vec2(0.0, 1.0);
        float shoreAtten = exp(-shoreDist * 0.95) * (0.55 + 0.45 * rn0.x);
        vec2 slope = capSlope + shoreDir * (shoreWM.x * 0.42 * shoreAtten);
        if (!smHasBakedMap()) {
            float hydraulic=clamp((p.z+16.0)/12.0,0.0,1.0);
            slope.y+=0.07*hydraulic*(1.0-hydraulic);
        }
        vec3 wn = normalize(vec3(-slope.x, 1.0, -slope.y));

        vec3 v = -rd;
        float F = fresnelDielectric(max(dot(wn, v), 0.0), 1.0, 1.333);
        vec3 reflDir = reflect(rd, wn);
        vec3 reflCol = smSky(normalize(vec3(reflDir.x, max(reflDir.y, 0.012), reflDir.z)), sun) * (0.76 + 0.24 * vis);

        // Beer-Lambert shallow silt translucency: warm rippled submerged mud glows cleanly through shallow margins
        // before attenuating into deep olive-teal estuarine water
        float optPath = 4.5 * depth / max(abs(refract(rd,wn,0.75).y),0.4);
        vec3 trans = beerTransmittance(SM_EXTINCTION, optPath);
        vec3 subBed = mix(vec3(0.039, 0.035, 0.029), vec3(0.078, 0.065, 0.042), wetClay) * (skyAmb + sunCol * 0.095 * vis);
        vec3 waterCol = subBed * trans + SM_WATER_BODY * (skyAmb + sunCol * 0.09 * vis) * (1.0 - trans);
        vec3 glint = specularGGX(wn, v, sun, mix(0.038, 0.14, smoothstep(0.02, 0.20, footprint)), vec3(0.02037)) * sunCol * vis * 2.4;
        // Trace a short reflected ray to pick up opposite-bank silhouettes.
        float occ = 0.0;
        vec3 bankLight=vec3(0.037,0.049,0.058);
        float reach = 0.12;
        for(int i=0;i<16;i++){
            vec3 b=p+reflDir*reach;
            if(b.y>1.85) break;
            vec4 bh=smWorldToHex(b.xz);
            vec4 bf=smSampleField(b.xz,bh.xy);
            // Resolve the exact lip first. Fade to macro relief farther out.
            float land=smTerrainCoarse(b.xz,bf,bh.xy);
            if(reach<1.5) land=mix(smTerrainHeight(b.xz,bf,bh.xy),land,smoothstep(0.6,1.5,reach));
            float reeds=smHabitat(bf,land);
            float tuft=valueNoise(b.xz*1.27+SEED);
            float top=land+reeds*(0.12+0.32*tuft);
            float blockage=smoothstep(-0.031-0.015*reach,0.031+0.015*reach,top-b.y);
            float stem=smoothstep(-0.08,0.15,b.y-land)*reeds;
            vec3 bounce=mix(vec3(0.042,0.055,0.073),vec3(0.24,0.118,0.025)*tuft,stem);
            bankLight=mix(bankLight,bounce,blockage*(1.0-occ));
            occ=max(occ,blockage);
            if(occ>0.995) break;
            reach=reach*1.26+0.061;
        }
        reflCol=mix(reflCol,bankLight,occ);
        vec3 surface = waterCol * (1.0 - F) + reflCol * F + min(glint,vec3(14.0))*(1.0-occ);

        // Delicate patchy sea-foam wisps strictly hugging the shallow meniscus
        float foamPatch = smoothstep(0.47, 0.81, valueNoise(p.xz * 4.1 + vec2(tFlow * 0.16, -tFlow * 0.09)));
        float shoreEdge = (1.0 - smoothstep(0.0, 0.27, shoreDist)) * shoreWM.y * foamPatch;
        surface = mix(surface, vec3(0.80, 0.82, 0.78) * (skyAmb + sunCol * 0.38 * vis), shoreEdge * 0.18);
        // Smooth capillary meniscus transition at water contact (no hard dark seam)
        col = mix(col * 0.82, surface, smoothstep(0.0, 0.008, depth));
    }

    col=smReeds(col,ro,rd,footprint/hit.x,sun,hit.x,normalize(target.xz-ro.xz));

    // In beauty mode, when viewing a failed seed, outline the exact failing cell & conflicting neighbors
    if (smInHexGrid(hx.zw) && cellData.b < -0.5 && cellData.b > -2.5) {
        float edgeDist = hexEdgeDistance(hx.xy / SM_HEX_SPACING);
        float rim = 1.0 - smoothstep(0.02, 0.085, edgeDist);
        float pulse = 0.65 + 0.35 * sin(iTime * 5.0);
        vec3 alertCol = cellData.b > -1.5 ? vec3(1.8, 0.10, 0.12) * pulse : vec3(1.4, 0.55, 0.08);
        col = mix(col, alertCol, rim * 0.90);
    }

    // Veiling light integrates the broad solar aureole, never the
    // silhouettes above it. A second, low stratum collects in the channels.
    float glow = exp(-4.2*length(vec3(rd.x,0.0,rd.z)/max(length(rd.xz),0.0001)-sun));
    float opticalDepth=max(0.0,hit.x-4.0)*(0.002+0.007*glow);
    float mist=0.55+0.45*fbm(vec2(8.0*rd.x-iTime*0.032,hit.x*0.067),3);
    opticalDepth+=smoothstep(11.0,43.0,hit.x)*mist*0.68*exp(-0.77*max(0.0,p.y));
    opticalDepth += 0.000106*hit.x*hit.x;
    vec3 air=vec3(0.063,0.102,0.163)+vec3(1.04,0.42,0.105)*glow;
    col=mix(col,air,1.0-exp(-opticalDepth));
    col=mix(col,skyCol,smoothstep(66.0,133.0,hit.x));
    return col;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
#if DEBUG_MODE == 0
    // Rotated pixel quadrature for fine foliage and grazing reflections.
    vec3 col=vec3(0.0);
    vec2 film=fragCoord/iResolution.xy-0.5;
    for(int i=0;i<4;i++){
        vec2 off=rot2(0.463648)*vec2(float(i%2)-0.5,float(i/2)-0.5)*0.559017;
        vec3 sampleCol=renderSaltMarsh(fragCoord+off);
        sampleCol *= 1.0-0.76*dot(film,film);
        col+=tonemapAgX(sampleCol * 1.08);
    }
    col=linearToSrgb(0.25*col);
    col = clamp((col-0.37)*1.16+0.37,0.0,1.0);
#else
    vec3 col=renderSaltMarsh(fragCoord);
#endif
    fragColor = vec4(col + ditherTPDF(fragCoord, iFrame), 1.0);
}
