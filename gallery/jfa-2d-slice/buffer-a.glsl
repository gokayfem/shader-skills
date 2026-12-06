// Shared exact 2D slice geometry for the 2D Jump Flooding Algorithm (JFA) slice experiment.
// Evaluates exact 2D Euclidean cross-sections of the closed torus (2D annulus slice at z = SLICE_Z) and
// the hollow thin-walled seed capsule (2D U-shaped meridian shell), so 2D JFA nearest-seed propagation
// error is measured directly against true 2D Euclidean distance with zero off-plane 3D bias.

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
float dot2(vec2 v) { return dot(v, v); }
float dot2(vec3 v) { return dot(v, v); }

// ---- shader-skills library: sdf2d ----
vec4 jfaStep2D(sampler2D seedTex, ivec2 pixel, ivec2 texSize, int jumpDist) {
    vec2 p = vec2(pixel) + 0.5;
    vec4 selfSample = texelFetch(seedTex, clamp(pixel, ivec2(0), texSize - 1), 0);
    vec2 bestSeed = selfSample.xy;
    float bestValid = selfSample.z;
    float bestDist2 = (bestValid > 0.5) ? dot2(p - bestSeed) : 1e20;
    for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            ivec2 q = pixel + ivec2(dx, dy) * jumpDist;
            if (q.x < 0 || q.y < 0 || q.x >= texSize.x || q.y >= texSize.y) continue;
            vec4 cand = texelFetch(seedTex, q, 0);
            if (cand.z > 0.5) {
                float d2 = dot2(p - cand.xy);
                if (d2 < bestDist2) {
                    bestDist2 = d2;
                    bestSeed = cand.xy;
                    bestValid = 1.0;
                }
            }
        }
    }
    return vec4(bestSeed, bestValid, selfSample.w);
}

// ---- shader ----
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

// Buffer A: 2D Jump Flooding Algorithm (JFA+1) solver on a 256 x 256 RGBA32F nearest-filtered ping-pong target.
// Frame 0 detects boundary seed pixels via 4-neighbor sign changes of the 2D slice SDF.
// Frames 1..8 flood with jump steps 128, 64, 32, 16, 8, 4, 2, 1; frame 9 performs the +1 refinement pass.

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 px = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    vec2 fSize = vec2(size);
    vec2 center = vec2(px) + 0.5;

    if (iFrame == 0) {
        float d0 = exactSlice2D(slicePixelToWorld(center, fSize), SLICE_Z);
        float s0 = (d0 < 0.0) ? -1.0 : 1.0;
        float dl = exactSlice2D(slicePixelToWorld(center + vec2(-1.0, 0.0), fSize), SLICE_Z);
        float dr = exactSlice2D(slicePixelToWorld(center + vec2(1.0, 0.0), fSize), SLICE_Z);
        float db = exactSlice2D(slicePixelToWorld(center + vec2(0.0, -1.0), fSize), SLICE_Z);
        float dt = exactSlice2D(slicePixelToWorld(center + vec2(0.0, 1.0), fSize), SLICE_Z);
        bool isSeed = ((dl < 0.0) != (d0 < 0.0))
                   || ((dr < 0.0) != (d0 < 0.0))
                   || ((db < 0.0) != (d0 < 0.0))
                   || ((dt < 0.0) != (d0 < 0.0));
        fragColor = isSeed ? vec4(center, 1.0, s0) : vec4(0.0, 0.0, 0.0, s0);
        return;
    }

    int passIdx = iFrame - 1;
    int jump = (passIdx < 8) ? (128 >> passIdx) : 1;
    if (iFrame > 9) {
        fragColor = texelFetch(iChannel0, px, 0);
        return;
    }
    fragColor = jfaStep2D(iChannel0, px, size, max(jump, 1));
}
