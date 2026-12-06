//! temporal: pinhole reprojection, virtual reflection hits, disocclusion validity, and history clamping/accumulation.
//! Target: GLSL ES 3.00 (Shadertoy / WebGL2). Original MIT implementations informed by SamG-Coder and 0beqz.

/// Project a world-space point into normalized texture UV [0,1]^2 and positive forward depth z.
/// Returns vec3(texUv, forwardDepth); forwardDepth <= 0 means the point is behind the camera.
/// @use temporal reprojection, motion vectors, shadow/reflection validation
/// @see cameraMatrix, fovToFocal
vec3 temporalProjectUV(vec3 worldPos, vec3 ro, mat3 cam, float focal, float aspect) {
    vec3 q = worldPos - ro;
    float z = dot(q, cam[2]);
    if (z <= 1e-5) return vec3(-1.0, -1.0, z);
    vec2 screenUv = focal * vec2(dot(q, cam[0]), dot(q, cam[1])) / z;
    vec2 texUv = 0.5 + 0.5 * vec2(screenUv.x / max(aspect, 1e-5), screenUv.y);
    return vec3(texUv, z);
}

/// Reconstruct a world-space point from normalized texture UV [0,1]^2 and positive forward depth z.
/// Exact inverse of temporalProjectUV for points with forwardDepth > 0.
/// @use reconstructing world/previous positions from a depth buffer
/// @see temporalProjectUV
vec3 temporalUnprojectZ(vec2 texUv, float forwardDepth, vec3 ro, mat3 cam, float focal, float aspect) {
    vec2 screenUv = (texUv * 2.0 - 1.0) * vec2(aspect, 1.0);
    return ro + (forwardDepth / max(focal, 1e-5)) * (cam * vec3(screenUv, focal));
}

/// Project an infinitely distant ray direction (e.g. sky) into normalized texture UV [0,1]^2.
/// Returns vec3(texUv, dot(rd, cam[2])); z <= 0 means the direction is behind the camera.
/// @use reprojecting sky pixels and infinitely distant backgrounds
vec3 temporalProjectDirection(vec3 rd, mat3 cam, float focal, float aspect) {
    float z = dot(rd, cam[2]);
    if (z <= 1e-5) return vec3(-1.0, -1.0, z);
    vec2 screenUv = focal * vec2(dot(rd, cam[0]), dot(rd, cam[1])) / z;
    vec2 texUv = 0.5 + 0.5 * vec2(screenUv.x / max(aspect, 1e-5), screenUv.y);
    return vec3(texUv, z);
}

/// Virtual 3D hit position for specular reflection reprojection using reflected ray length.
/// Places the virtual image at hitPos + normalize(hitPos - ro) * reflRayLen, which equals the
/// mirror reflection of (hitPos + reflect(V, n) * reflRayLen) across the tangent plane at hitPos.
/// @use planar water reflections, wet slate reflections, glossy mirror reprojection
/// @see 0beqz realism-effects (virtual reflection hit via ray length)
vec3 temporalVirtualReflectionHit(vec3 ro, vec3 hitPos, float reflRayLen) {
    vec3 delta = hitPos - ro;
    float len = length(delta);
    vec3 dir = (len > 1e-6) ? (delta / len) : vec3(0.0, 0.0, 1.0);
    return hitPos + dir * max(reflRayLen, 0.0);
}

/// Check whether a reflection ray is flat and long enough for virtual-hit reprojection.
/// High surface curvature breaks planar virtual-image parallax.
/// @use gating reflection reprojection vs surface-hit fallback
bool temporalReflectionValid(float curvature, float reflRayLen, float maxCurvature) {
    return curvature <= maxCurvature && reflRayLen > 0.01;
}

/// True when normalized texture UV lies inside the [0, 1]^2 viewport.
/// @use screen-bounds rejection during temporal reprojection
bool temporalInBounds(vec2 texUv) {
    return texUv.x >= 0.0 && texUv.x <= 1.0 && texUv.y >= 0.0 && texUv.y <= 1.0;
}

/// Disocclusion test comparing expected reprojected depth with sampled previous-frame depth.
/// Negative depths represent sky; sky-to-geometry or geometry-to-sky transitions are rejected.
/// @use disocclusion detection, rejecting stale foreground/background history
/// @see SamG-Coder SmartImposter-WebGPU temporal.wgsl
bool temporalDepthValid(float expectedDepth, float prevDepth, float relTol, float absTol) {
    bool curSky = expectedDepth < 0.0;
    bool prevSky = prevDepth < 0.0;
    if (curSky != prevSky) return false;
    if (curSky && prevSky) return true;
    return abs(prevDepth - expectedDepth) <= relTol * expectedDepth + absTol;
}

/// Feature/material ID match test with tolerance for floating-point render-target storage.
/// @use preventing history bleeding across distinct materials (e.g. reed vs water reflection)
bool temporalFeatureValid(float curId, float prevId) {
    return abs(curId - prevId) < 0.25;
}

/// Update temporal history age in frames, clamping to [1, maxAge] and resetting to 1 on cuts or invalid history.
/// @use tracking convergence age and visualizing disocclusion recovery
float temporalHistoryAge(float prevAge, bool valid, bool reset, float maxAge) {
    if (reset || !valid) return 1.0;
    return clamp(prevAge + 1.0, 1.0, max(maxAge, 1.0));
}

/// Current-frame blend alpha in [clamp(minAlpha, 0, 1), 1]: 1/age while ramping, floored at minAlpha.
/// Returns 1.0 on cut or invalid history so stale frames contribute zero weight.
/// @use exponential moving average with fast cold-start convergence
float temporalBlendWeight(float age, float minAlpha, bool valid, bool reset) {
    if (reset || !valid || age <= 1.0) return 1.0;
    return clamp(max(1.0 / age, minAlpha), 0.0, 1.0);
}

/// Compress linear HDR color by max channel (Reinhard-style) before neighborhood variance clamping.
/// @use preventing bright specular highlights from distorting temporal clamping bounds
/// @see SamG-Coder SmartImposter-WebGPU temporal.wgsl
vec3 temporalToneCompress(vec3 c) {
    vec3 safe = max(c, vec3(0.0));
    float m = max(safe.r, max(safe.g, safe.b));
    return safe / (1.0 + m);
}

/// Exact inverse of temporalToneCompress for clamped HDR colors.
/// @use restoring linear HDR radiance after temporal clamping and blending
vec3 temporalToneExpand(vec3 c) {
    vec3 safe = max(c, vec3(0.0));
    float m = max(safe.r, max(safe.g, safe.b));
    return safe / max(1.0 - m, 1e-4);
}

/// Convert linear RGB to YCoCg for tighter chroma-preserving neighborhood bounds.
/// @use temporal anti-aliasing and variance clamping
vec3 temporalRgbToYCoCg(vec3 c) {
    float co = c.r - c.b;
    float tmp = c.b + 0.5 * co;
    float cg = c.g - tmp;
    float y = tmp + 0.5 * cg;
    return vec3(y, co, cg);
}

/// Convert YCoCg back to linear RGB.
/// @use temporal anti-aliasing and variance clamping
vec3 temporalYCoCgToRgb(vec3 ycocg) {
    float tmp = ycocg.x - 0.5 * ycocg.z;
    float g = ycocg.z + tmp;
    float b = tmp - 0.5 * ycocg.y;
    float r = b + ycocg.y;
    return vec3(r, g, b);
}

/// Clamp history color against a 3x3 neighborhood mean and standard deviation (variance clipping).
/// @use suppressing ghosting trails during wind motion or subpixel parallax
vec3 temporalClipVariance(vec3 hist, vec3 meanVal, vec3 sigmaVal, float gamma) {
    vec3 lo = meanVal - gamma * max(sigmaVal, vec3(0.0));
    vec3 hi = meanVal + gamma * max(sigmaVal, vec3(0.0));
    return clamp(hist, lo, hi);
}

/// Rec.709 linear luminance for motion-compensated shimmer and flicker evaluation.
/// @use temporal stability metrics, LOD shimmer comparison
float temporalLuminance(vec3 linearRgb) {
    return dot(linearRgb, vec3(0.2126, 0.7152, 0.0722));
}
