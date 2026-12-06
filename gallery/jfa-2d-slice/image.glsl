// Image pass: Visualizes the 2D JFA slice distance field and characterizes its pixel/world error vs the exact 2D slice.
// Bind Buffer A to iChannel0 with NEAREST filtering and RGBA32F storage.

#define DEBUG_MODE 0   // 0 split JFA vs exact | 1 JFA contours | 2 nearest-seed vectors | 3 sign & seed check | 4 error heatmap | 5 >1px artifact mask

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;

// ---- shader-skills library: sdf2d ----
float jfaDistance2D(vec2 pixelCenter, vec4 jfaSample, float pixelWorldSize) {
    if (jfaSample.z <= 0.5) return 1e6;
    float s = (jfaSample.w < 0.0) ? -1.0 : 1.0;
    return s * length(pixelCenter - jfaSample.xy) * max(pixelWorldSize, 0.0);
}

// ---- shader-skills library: debug ----
vec3 debugDistance(float d) {
    vec3 col = (d > 0.0) ? vec3(0.9, 0.6, 0.3) : vec3(0.4, 0.7, 0.85);
    col *= 1.0 - exp(-4.0 * abs(d));
    col *= 0.8 + 0.2 * cos(TAU * d / 0.1);
    return mix(col, vec3(1.0), 1.0 - smoothstep(0.0, 0.01, abs(d)));
}
vec3 debugHeat(float t) {
    t = clamp(t, 0.0, 1.0);
    return clamp(vec3(1.5 * t, 1.6 * t * t * t - 0.1, 0.9 * sin(PI * t) + 0.2 * t * t), 0.0, 1.0);
}

// ---- shader ----
// Shared exact 2D slice geometry for the 2D Jump Flooding Algorithm (JFA) slice experiment.
// Evaluates exact 2D Euclidean cross-sections of the closed torus (2D annulus slice at z = SLICE_Z) and
// the hollow thin-walled seed capsule (2D U-shaped meridian shell), so 2D JFA nearest-seed propagation
// error is measured directly against true 2D Euclidean distance with zero off-plane 3D bias.

const float SLICE_Z = 0.0;           // Z cross-section offset in world units (-0.12..0.12)
const float WALL_THICKNESS = 0.068;  // hollow capsule wall thickness in world units
const float CUTAWAY = 0.0;           // 0 symmetric U-shell | >0 clips upper right lip to test corners

// Square isotropic 2D domain so pixel spacing dx == dy == SLICE_SPAN / 256.
const vec2  SLICE_ORIGIN = vec2(-1.35, -0.75);
const float SLICE_SPAN = 2.70;

const vec2  TORUS_CENTER_2D = vec2(-0.62, 0.56);
const vec2  TORUS_RAD_2D = vec2(0.40, 0.145);
const vec2  CAPSULE_CENTER_2D = vec2(0.58, 0.62);
const float CAPSULE_HALF_H = 0.22;
const float CAPSULE_MID_R = 0.36;
const float CAPSULE_CUT_Y = 0.18;

// Exact 2D Euclidean SDF of the hollow seed-capsule cross-section in the slice plane z = zPos.
float sdHollowCapsuleSlice2D(vec2 p, float zPos, float halfH, float midR, float cutY, float wallThick) {
    float az = abs(zPos);
    float rEff = sqrt(max(midR * midR - az * az, 0.0004));
    vec2 q = vec2(abs(p.x), p.y);
    float dRim = length(q - vec2(rEff, cutY));
    float dSide = abs(q.x - rEff);
    float dBot = abs(length(vec2(q.x, q.y + halfH)) - rEff);
    float dCenter = (q.y >= cutY) ? dRim : ((q.y >= -halfH) ? dSide : dBot);
    return dCenter - 0.5 * wallThick;
}

// Exact 2D Euclidean SDF of the torus (in the XY plane) + hollow seed capsule cross-section at z = zPos.
float exactSlice2D(vec2 xy, float zPos) {
    float tubeR = sqrt(max(TORUS_RAD_2D.y * TORUS_RAD_2D.y - zPos * zPos, 0.0004));
    float dt = abs(length(xy - TORUS_CENTER_2D) - TORUS_RAD_2D.x) - tubeR;

    vec2 pc = xy - CAPSULE_CENTER_2D;
    float dc = sdHollowCapsuleSlice2D(pc, zPos, CAPSULE_HALF_H, CAPSULE_MID_R, CAPSULE_CUT_Y, WALL_THICKNESS);
    if (CUTAWAY > 0.01) {
        float cutX = mix(0.42, 0.05, clamp(CUTAWAY, 0.0, 1.0));
        float cutBox = max(pc.x - cutX, pc.y - 0.05);
        dc = max(dc, cutBox);
    }
    return min(dt, dc);
}

vec2 slicePixelToWorld(vec2 pixelCenter, vec2 texSize) {
    return SLICE_ORIGIN + (pixelCenter / max(texSize, vec2(1.0))) * SLICE_SPAN;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 jfaSize = textureSize(iChannel0, 0);
    vec2 fSize = vec2(jfaSize);
    float pxWorld = SLICE_SPAN / max(fSize.x, 1.0);

    // Map display canvas cleanly into the square slice domain (centered horizontally with a 16:9 viewport).
    vec2 aspectUV = (fragCoord - 0.5 * iResolution.xy) / iResolution.y + 0.5;
    vec2 jfaCoord = clamp(aspectUV * fSize, vec2(0.5), fSize - 0.5);
    ivec2 cell = clamp(ivec2(floor(jfaCoord)), ivec2(0), jfaSize - 1);
    vec2 cellCenter = vec2(cell) + 0.5;

    vec4 jfaSample = texelFetch(iChannel0, cell, 0);
    float dJfa = jfaDistance2D(cellCenter, jfaSample, pxWorld);
    float dExact = exactSlice2D(slicePixelToWorld(cellCenter, fSize), SLICE_Z);
    float absErr = abs(dJfa - dExact);
    float pxErr = absErr / max(pxWorld, 1e-6);

    vec3 col;
#if DEBUG_MODE == 1
    col = debugDistance(dJfa);
#elif DEBUG_MODE == 2
    vec2 toSeed = jfaSample.xy - cellCenter;
    float lenS = length(toSeed);
    vec2 dir = (lenS > 1e-4) ? (toSeed / lenS) : vec2(0.0);
    col = vec3(0.5 + 0.5 * dir, clamp(lenS / (0.35 * fSize.x), 0.0, 1.0));
    if (jfaSample.z <= 0.5) col = vec3(1.0, 0.0, 0.4);
#elif DEBUG_MODE == 3
    // Compare stored JFA sign (.w) rather than dJfa < 0.0 so -0.0 on interior seed pixels keeps its negative sign.
    bool signBad = (jfaSample.w < 0.0) != (dExact < 0.0);
    bool missing = jfaSample.z <= 0.5;
    col = (dExact < 0.0) ? vec3(0.20, 0.48, 0.72) : vec3(0.14, 0.19, 0.23);
    if (signBad || missing) col = vec3(1.0, 0.12, 0.40);
    col = mix(col, vec3(1.0), 1.0 - smoothstep(0.0, 0.6 * pxWorld, abs(dExact)));
#elif DEBUG_MODE == 4
    col = debugHeat(clamp(pxErr / 2.5, 0.0, 1.0));
    col = mix(col, vec3(0.2, 1.0, 0.55), 0.65 * (1.0 - smoothstep(0.0, 0.7 * pxWorld, abs(dExact))));
#elif DEBUG_MODE == 5
    float subRidge = smoothstep(0.50, 0.90, pxErr);
    float over1px = smoothstep(0.95, 1.25, pxErr);
    col = mix(vec3(0.08, 0.11, 0.15), vec3(0.32, 0.18, 0.45), 0.85 * subRidge);
    col = mix(col, vec3(1.0, 0.22, 0.18), over1px);
    col = mix(col, vec3(0.15, 0.95, 0.55), 1.0 - smoothstep(0.0, 0.7 * pxWorld, abs(dExact)));
#else
    // Split comparison: left = JFA 2D slice SDF, right = exact 2D slice SDF, bottom strip = error heatmap.
    float split = fragCoord.x / max(iResolution.x, 1.0);
    float dShow = (split < 0.5) ? dJfa : dExact;
    col = debugDistance(dShow);
    float seam = 1.0 - smoothstep(0.0, 1.5 / max(iResolution.x, 1.0), abs(split - 0.5));
    col = mix(col, vec3(0.95), seam);
    float barY = 0.14 * iResolution.y;
    if (fragCoord.y < barY) {
        col = debugHeat(clamp(pxErr / 2.5, 0.0, 1.0));
    }
    float hSeam = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - barY));
    col = mix(col, vec3(0.95), hSeam);
#endif

    // Subtle letterbox frame outside [0, 1] square slice domain
    if (aspectUV.x < 0.0 || aspectUV.x > 1.0 || aspectUV.y < 0.0 || aspectUV.y > 1.0) {
        col = vec3(0.08, 0.10, 0.12);
    }
    fragColor = vec4(col, 1.0);
}
