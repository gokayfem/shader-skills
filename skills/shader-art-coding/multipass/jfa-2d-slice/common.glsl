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
