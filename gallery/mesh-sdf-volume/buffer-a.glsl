// Shared world bounds, grid metadata, mesh evaluators, and analytic references for the 2-pass 3D SDF atlas study.

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float TAU = 6.28318530717959;
mat2 rot2(float a) {
    vec2 cs = normalize(vec2(cos(a), sin(a)));
    return mat2(cs.x, cs.y, -cs.y, cs.x);
}

// ---- shader-skills library: sdf3d ----
float sdTorus(vec3 p, vec2 t) {
    vec2 q = vec2(length(p.xz) - t.x, p.y);
    return length(q) - t.y;
}
vec3 closestPointOnTriangle(vec3 p, vec3 a, vec3 b, vec3 c) {
    vec3 ab = b - a;
    vec3 ac = c - a;
    vec3 ap = p - a;
    float d1 = dot(ab, ap);
    float d2 = dot(ac, ap);
    if (d1 <= 0.0 && d2 <= 0.0) return a;

    vec3 bp = p - b;
    float d3 = dot(ab, bp);
    float d4 = dot(ac, bp);
    if (d3 >= 0.0 && d4 <= d3) return b;

    float vc = d1 * d4 - d3 * d2;
    if (vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0) {
        float v = d1 / max(d1 - d3, 1e-12);
        return a + v * ab;
    }

    vec3 cp = p - c;
    float d5 = dot(ab, cp);
    float d6 = dot(ac, cp);
    if (d6 >= 0.0 && d5 <= d6) return c;

    float vb = d5 * d2 - d1 * d6;
    if (vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0) {
        float w = d2 / max(d2 - d6, 1e-12);
        return a + w * ac;
    }

    float va = d3 * d6 - d5 * d4;
    if (va <= 0.0 && (d4 - d3) >= 0.0 && (d5 - d6) >= 0.0) {
        float w = (d4 - d3) / max((d4 - d3) + (d5 - d6), 1e-12);
        return b + w * (c - b);
    }

    float denom = 1.0 / max(va + vb + vc, 1e-12);
    float v = vb * denom;
    float w = vc * denom;
    return a + ab * v + ac * w;
}

// ---- shader ----
const float WALL_THICKNESS = 0.068;  // hollow seed-capsule wall thickness in world units
const float CUTAWAY = 0.35;          // 0 closed capsule | >0 split-shell cutaway revealing inner wall

const vec3  VOL_MIN = vec3(-1.22, -0.02, -0.66);
const vec3  VOL_MAX = vec3(1.22, 1.26, 0.66);
const vec3  VOL_DIMS = vec3(128.0, 64.0, 64.0);
const float VOL_TILES_PER_ROW = 8.0; // 8 x 8 tiles of 128 x 64 slices = 1024 x 512 isotropic atlas (~0.020 voxel)

const vec3  TORUS_POS = vec3(-0.62, 0.56, 0.04);
const vec2  TORUS_RAD = vec2(0.40, 0.145);
const vec3  CAPSULE_POS = vec3(0.58, 0.66, -0.02);
const float CAPSULE_HALF_H = 0.22;
const float CAPSULE_MID_R = 0.36;
const float CAPSULE_CUT_Y = 0.18;

const float MAT_FLOOR = 1.0;
const float MAT_PLINTH = 2.0;
const float MAT_TORUS = 3.0;
const float MAT_CAPSULE = 4.0;

float sdfVoxelSpacing() {
    vec3 spacing = (VOL_MAX - VOL_MIN) / max(VOL_DIMS - 1.0, vec3(1.0));
    return max(spacing.x, max(spacing.y, spacing.z));
}

vec3 torusMeshVertex(float iu, float iv, float nu, float nv) {
    float u = TAU * iu / nu;
    float v = TAU * iv / nv;
    float rr = TORUS_RAD.x + TORUS_RAD.y * cos(v);
    return vec3(rr * cos(u), TORUS_RAD.y * sin(v), rr * sin(u));
}

// Local-patch closest-triangle query on a closed 72 x 36 oriented torus mesh (5,184 tris, matching bake_mesh_sdf.py).
// Returns vec2(signedMeshDist, signDisagreementFlag).
vec2 meshTorusSigned(vec3 p) {
    const float NU = 72.0;
    const float NV = 36.0;
    float rXZ = length(p.xz);
    float angU = (rXZ > 1e-6) ? atan(p.z, p.x) : 0.0;
    if (angU < 0.0) angU += TAU;
    float angV = atan(p.y, rXZ - TORUS_RAD.x);
    if (angV < 0.0) angV += TAU;

    float uCenter = floor(angU / TAU * NU + 0.5);
    float vCenter = floor(angV / TAU * NV + 0.5);

    float bestD = 1e9;
    vec3 bestQ = vec3(0.0);
    vec3 bestN = vec3(0.0, 1.0, 0.0);

    for (int du = -1; du <= 0; du++) {
        for (int dv = -1; dv <= 0; dv++) {
            float iu0 = mod(uCenter + float(du), NU);
            float iu1 = mod(iu0 + 1.0, NU);
            float iv0 = mod(vCenter + float(dv), NV);
            float iv1 = mod(iv0 + 1.0, NV);

            vec3 v00 = torusMeshVertex(iu0, iv0, NU, NV);
            vec3 v01 = torusMeshVertex(iu0, iv1, NU, NV);
            vec3 v11 = torusMeshVertex(iu1, iv1, NU, NV);
            vec3 v10 = torusMeshVertex(iu1, iv0, NU, NV);

            vec3 q1 = closestPointOnTriangle(p, v00, v01, v11);
            float d1 = length(p - q1);
            if (d1 < bestD) {
                bestD = d1;
                bestQ = q1;
                bestN = normalize(cross(v01 - v00, v11 - v00));
            }

            vec3 q2 = closestPointOnTriangle(p, v00, v11, v10);
            float d2 = length(p - q2);
            if (d2 < bestD) {
                bestD = d2;
                bestQ = q2;
                bestN = normalize(cross(v11 - v00, v10 - v00));
            }
        }
    }

    // Independent sign check: compare closest-triangle normal sign against torus tube-center radial sign.
    vec3 tubeCenter = (rXZ > 1e-6) ? vec3(p.xz / rXZ * TORUS_RAD.x, 0.0).xzy : vec3(TORUS_RAD.x, 0.0, 0.0);
    vec3 smoothOut = normalize(bestQ - tubeCenter);
    float signSmooth = (dot(p - bestQ, smoothOut) >= 0.0) ? 1.0 : -1.0;
    float signFace = (dot(p - bestQ, bestN) >= 0.0) ? 1.0 : -1.0;
    float disagree = (bestD > 0.004 && signSmooth != signFace) ? 1.0 : 0.0;
    return vec2(signSmooth * bestD, disagree);
}

float sdHollowCapsuleExact(vec3 p, float halfH, float midR, float cutY, float wallThick) {
    vec2 q = vec2(length(p.xz), p.y);
    float dRim = length(q - vec2(midR, cutY));
    float dSide = abs(q.x - midR);
    float dBot = abs(length(vec2(q.x, q.y + halfH)) - midR);
    float dCenter = (q.y >= cutY) ? dRim : ((q.y >= -halfH) ? dSide : dBot);
    return dCenter - 0.5 * wallThick;
}

float smaxCut(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / max(k, 1e-5);
    return max(a, b) + h * h * k * 0.25;
}

float analyticCapsuleWithCutaway(vec3 p) {
    vec3 pc = p - CAPSULE_POS;
    pc.xz = rot2(-0.38) * pc.xz;
    float dc = sdHollowCapsuleExact(pc, CAPSULE_HALF_H, CAPSULE_MID_R, CAPSULE_CUT_Y, WALL_THICKNESS);
    if (CUTAWAY > 0.01) {
        float angle = mix(0.02, 1.12, clamp(CUTAWAY, 0.0, 1.0));
        float wedge = abs(pc.x) * cos(angle) - pc.z * sin(angle);
        float cutFloor = -0.34 - pc.y;
        float cutRegion = smaxCut(wedge, cutFloor, 0.028);
        dc = smaxCut(dc, -cutRegion, 0.014);
    }
    return dc;
}

vec2 analyticSubjects(vec3 p) {
    vec3 pt = p - TORUS_POS;
    pt.xz = rot2(-0.28) * pt.xz;
    pt.yz = rot2(1.18) * pt.yz;
    float dt = sdTorus(pt, TORUS_RAD);
    float dc = analyticCapsuleWithCutaway(p);
    return (dt < dc) ? vec2(dt, MAT_TORUS) : vec2(dc, MAT_CAPSULE);
}

// Evaluates the baked subjects (faceted torus mesh + hollow capsule) and returns vec3(dBaked, dAnalytic, signDisagree).
vec3 evaluateBakeVoxel(vec3 p) {
    vec3 pt = p - TORUS_POS;
    pt.xz = rot2(-0.28) * pt.xz;
    pt.yz = rot2(1.18) * pt.yz;
    vec2 mt = meshTorusSigned(pt);
    float dtRef = sdTorus(pt, TORUS_RAD);
    float dc = analyticCapsuleWithCutaway(p);

    float dBaked = min(mt.x, dc);
    float dRef = min(dtRef, dc);
    float disagree = ((dBaked < 0.0) != (dRef < 0.0)) ? 1.0 : mt.y;
    return vec3(dBaked, dRef, disagree);
}

// Buffer A: Bakes a 128 x 64 x 64 isotropic 3D signed distance field into a 1024 x 512 2D Z-slice tile atlas (8 x 8 tiles).
// Bind Buffer A to itself on iChannel0 for Shadertoy feedback retention; the offline viewer draws this once
// into an RGBA16F linearly filtered 1024 x 512 texture and re-bakes whenever WALL_THICKNESS or CUTAWAY changes.

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 px = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    if (iFrame > 0 && all(equal(size, ivec2(1024, 512)))) {
        fragColor = texelFetch(iChannel0, px, 0);
        return;
    }

    vec2 tileDims = VOL_DIMS.xy;
    vec2 tileIdx = floor(vec2(px) / tileDims);
    vec2 localXY = vec2(px) - tileIdx * tileDims;
    float sliceZ = tileIdx.y * VOL_TILES_PER_ROW + tileIdx.x;

    vec3 uvw = clamp(vec3(localXY, sliceZ) / max(VOL_DIMS - 1.0, vec3(1.0)), 0.0, 1.0);
    vec3 worldP = mix(VOL_MIN, VOL_MAX, uvw);
    vec3 baked = evaluateBakeVoxel(worldP);
    fragColor = vec4(baked, 1.0);
}
