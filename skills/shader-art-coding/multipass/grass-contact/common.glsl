// Shared constants, art controls, terrain heightfield, and probe path for the grass-contact simulation.
// Bind Buffer A to its own channel 0 and to Image channel 0 (RGBA32F, nearest filtering).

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
