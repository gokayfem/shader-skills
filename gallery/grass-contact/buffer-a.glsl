// Shared constants, art controls, terrain heightfield, and probe path for the grass-contact simulation.
// Bind Buffer A to its own channel 0 and to Image channel 0 (RGBA32F, nearest filtering).

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float TAU = 6.28318530717959;

// ---- shader-skills library: hash ----
uint pcgHash(uint v) {
    uint state = v * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}
float uintToUnit(uint h) { return float(h >> 8u) * (1.0 / 16777216.0); }
vec2 uintToUnit(uvec2 h) { return vec2(h >> 8u) * (1.0 / 16777216.0); }
vec3 uintToUnit(uvec3 h) { return vec3(h >> 8u) * (1.0 / 16777216.0); }
vec4 uintToUnit(uvec4 h) { return vec4(h >> 8u) * (1.0 / 16777216.0); }
float hash12(vec2 p) {
    uvec2 q = uvec2(ivec2(floor(p)));
    return uintToUnit(pcgHash(q.x + pcgHash(q.y)));
}
float hash13(vec3 p) {
    uvec3 q = uvec3(ivec3(floor(p)));
    return uintToUnit(pcgHash(q.x + pcgHash(q.y + pcgHash(q.z))));
}

// ---- shader-skills library: noise ----
vec2 quinticFade(vec2 f) { return f * f * f * (f * (f * 6.0 - 15.0) + 10.0); }
vec3 quinticFade(vec3 f) { return f * f * f * (f * (f * 6.0 - 15.0) + 10.0); }
vec2 quinticFadeDeriv(vec2 f) { return 30.0 * f * f * (f * (f - 2.0) + 1.0); }
vec3 quinticFadeDeriv(vec3 f) { return 30.0 * f * f * (f * (f - 2.0) + 1.0); }
vec3 valueNoiseD(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = quinticFade(f), du = quinticFadeDeriv(f);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    float k1 = b - a, k2 = c - a, k3 = a - b - c + d;
    return vec3(a + k1 * u.x + k2 * u.y + k3 * u.x * u.y,
                du * vec2(k1 + k3 * u.y, k2 + k3 * u.x));
}
float valueNoise(vec2 p) { return valueNoiseD(p).x; }
float valueNoise(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = quinticFade(f);
    return mix(mix(mix(hash13(i + vec3(0, 0, 0)), hash13(i + vec3(1, 0, 0)), u.x),
                   mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x), u.y),
               mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x),
                   mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x), u.y), u.z);
}

// ---- shader-skills library: foliage ----
ivec2 foliageToroidalTexel(ivec2 cell, ivec2 dim) {
    ivec2 safeDim = max(dim, ivec2(1));
    ivec2 q = ivec2(floor(vec2(cell) / vec2(safeDim)));
    ivec2 r = cell - q * safeDim;
    if (r.x < 0) r.x += safeDim.x;
    if (r.x >= safeDim.x) r.x -= safeDim.x;
    if (r.y < 0) r.y += safeDim.y;
    if (r.y >= safeDim.y) r.y -= safeDim.y;
    return r;
}
ivec2 foliageCellToWorld(ivec2 texel, ivec2 originCell, ivec2 dim) {
    return originCell + foliageToroidalTexel(texel - originCell, dim);
}
bool foliageCellInWindow(ivec2 worldCell, ivec2 originCell, ivec2 dim) {
    return all(greaterThanEqual(worldCell, originCell))
        && all(lessThan(worldCell, originCell + dim));
}
float foliagePackVelocity(vec2 vel, float maxSpeed) {
    float s = max(maxSpeed, 1e-4);
    vec2 n = clamp(vel / s, -1.0, 1.0) * 0.5 + 0.5;
    ivec2 q = ivec2(clamp(floor(n * 2046.0 + 0.5), 0.0, 2046.0));
    return float((q.x - 1023) * 2048 + (q.y - 1023));
}
vec2 foliageUnpackVelocity(float packed, float maxSpeed) {
    float s = max(maxSpeed, 1e-4);
    float shifted = clamp(floor(packed + 0.5) + 2096127.0, 0.0, 4192254.0);
    float qx = floor(shifted / 2048.0);
    float qy = shifted - qx * 2048.0;
    vec2 n = vec2(qx, qy) / 2046.0;
    return (n * 2.0 - 1.0) * s;
}
vec4 foliageContactStep(vec4 prevState, vec2 pushDisp, float pushWeight, float contactMask,
                        float dt, float omega, float weightDecay, float maxDisp, float maxSpeed) {
    float m = clamp(contactMask, 0.0, 1.0);
    float safeDt = max(dt, 0.0);
    float w = max(omega, 0.0);
    vec2 disp = prevState.rg;
    vec2 vel = foliageUnpackVelocity(prevState.a, maxSpeed);
    float weight = clamp(prevState.b, 0.0, 1.0);

    float e = exp(-w * safeDt);
    vec2 j = vel + w * disp;
    disp = e * (disp + j * safeDt);
    vel = e * (vel - j * w * safeDt);
    weight *= exp(-max(weightDecay, 0.0) * safeDt);

    if (m > 0.0) {
        vec2 targetDisp = pushDisp;
        float tLen = length(targetDisp);
        if (tLen > maxDisp && tLen > 1e-6) targetDisp *= maxDisp / tLen;
        vec2 delta = targetDisp - disp;
        disp = mix(disp, targetDisp, clamp(m * 0.85, 0.0, 1.0));
        vec2 impulseVel = delta / max(safeDt, 1e-3) * 0.22;
        vel = mix(vel, impulseVel, clamp(m * 0.45, 0.0, 1.0));
        weight = max(weight, clamp(pushWeight, 0.0, 1.0));
    }

    float dLen = length(disp);
    if (dLen > maxDisp && dLen > 1e-6) disp *= maxDisp / dLen;
    float vLen = length(vel);
    if (vLen > maxSpeed && vLen > 1e-6) vel *= maxSpeed / vLen;
    return vec4(disp, clamp(weight, 0.0, 1.0), foliagePackVelocity(vel, maxSpeed));
}

// ---- shader ----
const float PROBE_MODE = 0.0;      // 0 = scripted LOD-crossing path, 1 = manual (PROBE_X, PROBE_Z)
const float PROBE_X = 0.0;
const float PROBE_Z = 6.0;
const float WIND_STRENGTH = 0.65;
const float SUN_AZIMUTH = 0.75;
const float SUN_ELEVATION = 0.42;
const float CAM_YAW = 0.0;
const float CAM_PITCH = 0.24;
const float CAM_DIST = 6.0;
const float LOD_BOUNDARY = 9.5;

const int   CONTACT_RES = 128;
const float CONTACT_CELL_SIZE = 0.25;
const float CONTACT_FIXED_DT = 1.0 / 60.0;
const float CONTACT_OMEGA = 2.5;
const float CONTACT_WEIGHT_DECAY = 0.85;
const float CONTACT_MAX_DISP = 0.62;
const float CONTACT_MAX_SPEED = 6.0;
const float PROBE_RADIUS = 0.42;
const float CONTACT_RADIUS = 0.96;

float grassTerrainHeight(vec2 xz) {
    float hill = 0.24 * sin(0.17 * xz.x + 0.30) * cos(0.15 * xz.y - 0.20);
    float undulation = 0.16 * (valueNoise(xz * 0.14) - 0.5);
    return hill + undulation;
}

vec3 grassTerrainNormal(vec2 xz) {
    float e = 0.06;
    float hx = grassTerrainHeight(xz + vec2(e, 0.0)) - grassTerrainHeight(xz - vec2(e, 0.0));
    float hz = grassTerrainHeight(xz + vec2(0.0, e)) - grassTerrainHeight(xz - vec2(0.0, e));
    return normalize(vec3(-hx, 2.0 * e, -hz));
}

vec2 grassScriptedProbe(float simTime) {
    float angle = TAU * simTime / 7.0;
    return vec2(3.2 * sin(angle), 9.5 - 5.5 * cos(angle));
}

vec2 grassProbeXZ(float simTime) {
    vec2 scripted = grassScriptedProbe(simTime);
    vec2 manual = vec2(PROBE_X, PROBE_Z);
    return mix(scripted, manual, step(0.5, PROBE_MODE));
}

ivec2 grassGridOrigin(vec2 focusXZ, ivec2 gridDim) {
    return ivec2(floor(focusXZ / CONTACT_CELL_SIZE)) - gridDim / 2;
}

// Buffer A: world-anchored toroidal grass contact field with critically damped recovery.
// Row y = gridDim.y stores metadata: (0, gridDim.y) = (originX, originY, simStep, 1),
// (1, gridDim.y) = (probeX, probeZ, simTime, 1).

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 size = ivec2(iResolution.xy);
    ivec2 pixel = ivec2(fragCoord);
    ivec2 gridDim = min(max(size - ivec2(0, 1), ivec2(1)), ivec2(CONTACT_RES));

    if (pixel.x >= gridDim.x || pixel.y > gridDim.y) {
        fragColor = vec4(0.0);
        return;
    }

    int stepIndex = max(iFrame, 0);
    float simTime = float(stepIndex) * CONTACT_FIXED_DT;
    vec2 probeXZ = grassProbeXZ(simTime);
    ivec2 currOrigin = grassGridOrigin(probeXZ, gridDim);

    if (stepIndex == 0) {
        if (pixel.y == gridDim.y) {
            if (pixel.x == 0) fragColor = vec4(vec2(currOrigin), 0.0, 1.0);
            else if (pixel.x == 1) fragColor = vec4(probeXZ, 0.0, 1.0);
            else fragColor = vec4(0.0);
        } else {
            fragColor = vec4(0.0);
        }
        return;
    }

    vec4 meta0 = texelFetch(iChannel0, ivec2(0, gridDim.y), 0);
    vec4 meta1 = texelFetch(iChannel0, ivec2(1, gridDim.y), 0);
    ivec2 prevOrigin = ivec2(floor(meta0.xy + 0.5));
    vec2 prevProbeXZ = meta1.xy;

    if (pixel.y == gridDim.y) {
        if (pixel.x == 0) fragColor = vec4(vec2(currOrigin), float(stepIndex), 1.0);
        else if (pixel.x == 1) fragColor = vec4(probeXZ, simTime, 1.0);
        else fragColor = vec4(0.0);
        return;
    }

    ivec2 worldCell = foliageCellToWorld(pixel, currOrigin, gridDim);
    bool wasInWindow = foliageCellInWindow(worldCell, prevOrigin, gridDim);
    vec4 prevState = wasInWindow ? texelFetch(iChannel0, pixel, 0) : vec4(0.0);

    vec2 cellWorldXZ = (vec2(worldCell) + 0.5) * CONTACT_CELL_SIZE;
    vec2 probeDelta = probeXZ - prevProbeXZ;
    float moveDist = length(probeDelta);
    // Avoid smearing velocity impulses across a grid-scale teleport
    vec2 probeDir = (moveDist > 1e-4 && moveDist < 2.0 * CONTACT_RADIUS)
                  ? probeDelta / moveDist
                  : vec2(0.0);

    vec2 delta = cellWorldXZ - probeXZ;
    float dist = length(delta);
    float contactMask = 1.0 - smoothstep(0.18 * CONTACT_RADIUS, CONTACT_RADIUS, dist);

    vec2 radial = dist > 1e-4 ? delta / dist : vec2(0.0);
    vec2 pushDir = radial;
    if (dot(probeDir, probeDir) > 1e-4) {
        float along = dot(radial, probeDir);
        vec2 perp = radial - probeDir * along;
        vec2 lateral = along < 0.0 ? perp : radial;
        pushDir = lateral + 1.45 * probeDir;
    }
    float pushLen = length(pushDir);
    pushDir = pushLen > 1e-4 ? pushDir / pushLen : vec2(0.0);
    vec2 pushDisp = pushDir * (CONTACT_MAX_DISP * (0.60 + 0.40 * contactMask));

    fragColor = foliageContactStep(
        prevState,
        pushDisp,
        contactMask,
        contactMask,
        CONTACT_FIXED_DT,
        CONTACT_OMEGA,
        CONTACT_WEIGHT_DECAY,
        CONTACT_MAX_DISP,
        CONTACT_MAX_SPEED
    );
}
