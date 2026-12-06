//! raymarch: sphere tracing, normals, soft shadows and ambient occlusion for SDF scenes.
//! SCENE CONTRACT: your shader defines   vec2 map(vec3 p)   returning vec2(distance, materialId).
//! Packing the material into a vec2 avoids structs (WebGL forbids ?: on structs) and works with every helper here.
//! Loops start at ZERO, a zero the compiler cannot prove. That stops it inlining map() into every loop, which
//! keeps compile times sane and avoids WebGL compiler crashes on large scenes.

#define ZERO (min(iFrame, 0))

vec2 map(vec3 p);

const int RAYMARCH_MAX_STEPS = 256;

/// Sphere-trace from ro along unit rd between tmin and tmax.
/// Returns vec3(t, materialId, stepCount). t is -1 on a miss.
/// The hit threshold grows with t (about one pixel's footprint), so distant surfaces don't burn steps.
/// stepScale is 1 for exact or bound fields. Use < 1 (e.g. 0.6) when map() has Lipschitz > 1 (displacement, warps, twist).
/// @use every SDF raymarcher
/// @see https://iquilezles.org/articles/raymarchingdf/
vec3 raymarch(vec3 ro, vec3 rd, float tmin, float tmax, float stepScale) {
    float t = tmin;
    for (int i = ZERO; i < RAYMARCH_MAX_STEPS; i++) {
        vec2 h = map(ro + rd * t);
        if (abs(h.x) < max(0.0002 * t, 1e-5)) return vec3(t, h.y, float(i));
        t += h.x * stepScale;
        if (t > tmax) break;
    }
    return vec3(-1.0, -1.0, float(RAYMARCH_MAX_STEPS));
}

/// Conservative step size for a sampled 3D SDF with voxel spacing voxelSize.
/// Uses stepScale * d outside the narrow band and caps steps near zero to avoid skipping thin walls
/// or grazing silhouettes under trilinear interpolation error.
/// @use sampled SDF raymarching, thin-shell sphere tracing, error-budgeted distance volumes
float sdfConservativeStep(float d, float stepScale, float voxelSize, float hitEps) {
    float s = clamp(stepScale, 0.1, 1.0);
    float ad = max(d, 0.0);
    if (ad <= hitEps) return 0.0;
    float baseStep = ad * s;
    if (voxelSize > 0.0 && ad < 1.5 * voxelSize) {
        float bandStep = min(baseStep, 0.35 * voxelSize);
        return max(bandStep, min(0.15 * voxelSize, max(0.5 * ad, hitEps)));
    }
    return max(baseStep, hitEps);
}

/// Conservative sphere trace with zero-crossing detection and bisection refinement for sampled distance fields.
/// Returns vec3(t, materialId, stepCount) with t = -1 on a miss.
/// Whenever a step crosses from positive to negative distance, refines the bracket [tPrev, t] with refineSteps
/// bisection iterations so hit depth and normals stay accurate on thin shells and grazing rays.
/// @use baked 3D SDF raymarching, thin-walled shells, trilinear volume fields
/// @see https://github.com/gkjohnson/three-mesh-bvh/blob/4b838772d70b34482cf9042c1fd60414c706a615/example/utils/RayMarchSDFMaterial.js
vec3 raymarchRefined(vec3 ro, vec3 rd, float tmin, float tmax, float stepScale, float voxelSize, int refineSteps) {
    float t = tmin;
    float tPrev = tmin;
    float dPrev = 1e9;
    for (int i = ZERO; i < RAYMARCH_MAX_STEPS; i++) {
        vec2 h = map(ro + rd * t);
        float hitEps = max(0.0002 * t, 1e-5);
        if (h.x <= 0.0 && dPrev > 0.0 && i > 0) {
            float tLo = tPrev;
            float tHi = t;
            float matId = h.y;
            int nRef = clamp(refineSteps, 0, 12);
            for (int j = ZERO; j < nRef; j++) {
                float tMid = 0.5 * (tLo + tHi);
                vec2 hm = map(ro + rd * tMid);
                if (hm.x > 0.0) {
                    tLo = tMid;
                } else {
                    tHi = tMid;
                    matId = hm.y;
                }
            }
            return vec3(0.5 * (tLo + tHi), matId, float(i + nRef));
        }
        if (abs(h.x) <= hitEps || h.x <= 0.0) {
            return vec3(t, h.y, float(i));
        }
        tPrev = t;
        dPrev = h.x;
        t += sdfConservativeStep(h.x, stepScale, voxelSize, hitEps);
        if (t > tmax) break;
    }
    return vec3(-1.0, -1.0, float(RAYMARCH_MAX_STEPS));
}

/// Surface normal from 4 tetrahedral samples (cheaper than 6 central differences, and still centered).
/// eps should scale with distance, e.g. 0.0005 * t: that filters distant detail and avoids sparkling.
/// @use shading any SDF hit
/// @see https://iquilezles.org/articles/normalsSDF/
vec3 calcNormal(vec3 p, float eps) {
    vec3 n = vec3(0.0);
    for (int i = ZERO; i < 4; i++) {
        vec3 e = 0.5773 * (2.0 * vec3((((i + 3) >> 1) & 1), ((i >> 1) & 1), (i & 1)) - 1.0);
        n += e * map(p + e * eps).x;
    }
    return normalize(n);
}

/// Soft shadow toward a light along unit rd. k controls sharpness (k is about 1 / light angular size: 8 soft, 32 hard).
/// Uses the "closest approach between samples" estimate, which removes banding from sharp-cornered occluders.
/// Returns 0 (full shadow) .. 1 (lit).
/// @use sun shadows, contact shadows, penumbrae
/// @see https://iquilezles.org/articles/rmshadows/
float softShadow(vec3 ro, vec3 rd, float tmin, float tmax, float k) {
    float res = 1.0;
    float t = tmin;
    float ph = 1e10;
    for (int i = ZERO; i < 64; i++) {
        float h = map(ro + rd * t).x;
        if (h < 0.0001) return 0.0;
        float y = h * h / (2.0 * ph);
        float d = sqrt(max(h * h - y * y, 0.0));
        res = min(res, k * d / max(t - y, 1e-4));
        ph = h;
        t += clamp(h, 0.005, 0.5);
        if (res < 0.001 || t > tmax) break;
    }
    res = clamp(res, 0.0, 1.0);
    return res * res * (3.0 - 2.0 * res);
}

/// Ambient occlusion from 5 distance samples along the normal. Compares the expected distance with the actual one.
/// scale is the sampling reach in scene units (about 0.12 for a unit-sized object). Returns 0 (occluded) .. 1 (open).
/// @use crevices, contact darkening, grounding objects on floors
/// @see https://iquilezles.org/articles/nvscene2008/rwwtt.pdf
float calcAO(vec3 p, vec3 n, float scale) {
    float occ = 0.0;
    float weight = 1.0;
    for (int i = ZERO; i < 5; i++) {
        float h = 0.01 + scale * float(i) / 4.0;
        float d = map(p + h * n).x;
        occ += (h - d) * weight;
        weight *= 0.95;
    }
    return clamp(1.0 - 3.0 * occ / max(scale / 0.12, 1e-3), 0.0, 1.0);
}

/// Thickness behind a surface point, estimated by sampling the SDF inside along -n (an "inverse AO").
/// Returns 0 (thin, light passes through) .. 1 (thick). maxDepth is the deepest sample in scene units.
/// @use translucency, subsurface tint, wax and jade, glowing thin edges
float sdfThickness(vec3 p, vec3 n, float maxDepth) {
    float acc = 0.0;
    for (int i = ZERO; i < 4; i++) {
        float h = maxDepth * (float(i) + 1.0) / 4.0;
        acc += clamp(-map(p - n * h).x / h, 0.0, 1.0);
    }
    return acc / 4.0;
}
