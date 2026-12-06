//! splat: anisotropic 3D Gaussian primitives, EWA covariance projection, finite eigenvalue validation,
//! minimum screen footprint clamping with energy-preserving opacity compensation, and near-plane guards.
//! Formulas follow Zwicker et al. (EWA Splatting, 2001/2002) and Kerbl et al. (3DGS, 2023), with
//! near-plane rejection and eigenvalue checks inspired by Michael Moroz (VRChatGaussianSplatting).

/// Build a symmetric 3D covariance matrix aligned to `axis` with longitudinal std-dev `sigmaAlong`
/// and transverse std-dev `sigmaAcross` (both in world units).
/// @use anisotropic filaments, grass blades, hair segments, stretched pollen grains
mat3 splatCov3D(vec3 axis, float sigmaAlong, float sigmaAcross) {
    float len2 = dot(axis, axis);
    vec3 u = (len2 > 1e-12) ? axis * inversesqrt(len2) : vec3(0.0, 1.0, 0.0);
    float s1 = max(sigmaAlong, 1e-6);
    float s2 = max(sigmaAcross, 1e-6);
    float v1 = s1 * s1;
    float v2 = s2 * s2;
    return v2 * mat3(1.0) + (v1 - v2) * outerProduct(u, u);
}

/// Build a symmetric 3D covariance matrix from an orthonormal frame `basis` and per-axis std-devs `sigma`.
/// @use oriented 3D ellipsoids with three distinct semi-axes
mat3 splatCov3D(mat3 basis, vec3 sigma) {
    vec3 s = max(sigma, vec3(1e-6));
    mat3 m = mat3(basis[0] * s.x, basis[1] * s.y, basis[2] * s.z);
    return m * transpose(m);
}

/// Eigenvalues (lambdaMax, lambdaMin) of a symmetric 2x2 covariance stored as vec3(xx, xy, yy).
/// Uses the sum-of-squares discriminant to avoid catastrophic cancellation when eigenvalues are close.
/// @use ellipse semi-axis bounds, anisotropy diagnostics, footprint validation
vec2 splatEigenvalues2D(vec3 cov2D) {
    float mid = 0.5 * (cov2D.x + cov2D.z);
    float halfDiff = 0.5 * (cov2D.x - cov2D.z);
    float rad = sqrt(max(halfDiff * halfDiff + cov2D.y * cov2D.y, 0.0));
    return vec2(mid + rad, mid - rad);
}

/// Validate that a projected 2x2 covariance has finite entries, strictly positive eigenvalues,
/// and major variance at most `maxVarPx` (guarding against near-plane giant-quad blowups).
/// @use rejecting degenerate or exploding splats before rasterization
/// @see Michael Moroz, VRChatGaussianSplatting GSMath.cginc#L74 (original GLSL validation)
bool splatValidCov2D(vec3 cov2D, float maxVarPx) {
    if (isnan(cov2D.x) || isnan(cov2D.y) || isnan(cov2D.z) ||
        isinf(cov2D.x) || isinf(cov2D.y) || isinf(cov2D.z)) {
        return false;
    }
    vec2 lam = splatEigenvalues2D(cov2D);
    return lam.x > 0.0 && lam.y > 0.0 && lam.x <= maxVarPx;
}

/// Clamp a projected 2D covariance (in px^2) with an isotropic low-pass variance `minVarPx`,
/// returning vec4(invCovXX, invCovXY, invCovYY, radius3SigmaPx) and the energy-preserving
/// `opacityScale` = sqrt(det(raw) / det(clamped)). Returns vec4(0) and opacityScale = 0 on invalid input.
/// @use preventing subpixel shimmer and vanishing while conserving integrated screen opacity
/// @see Zwicker et al. (2002) EWA low-pass filter; Yu et al. (2024) Mip-Splatting energy compensation
vec4 splatClampFootprint(vec3 cov2D, float minVarPx, float maxVarPx, out float opacityScale) {
    opacityScale = 0.0;
    if (!splatValidCov2D(cov2D, maxVarPx)) return vec4(0.0);
    vec2 lamRaw = splatEigenvalues2D(cov2D);
    float vMin = max(minVarPx, 1e-6);
    vec3 covF = cov2D + vec3(vMin, 0.0, vMin);
    vec2 lamF = splatEigenvalues2D(covF);
    if (lamF.x > maxVarPx || lamF.y <= 0.0) return vec4(0.0);
    float detRaw = max(lamRaw.x * lamRaw.y, 0.0);
    float detF = max(lamF.x * lamF.y, 1e-12);
    opacityScale = clamp(sqrt(detRaw / detF), 0.0, 1.0);
    vec3 conic = vec3(covF.z, -covF.y, covF.x) / detF;
    if (isnan(conic.x) || isnan(conic.y) || isnan(conic.z) ||
        isinf(conic.x) || isinf(conic.y) || isinf(conic.z)) {
        opacityScale = 0.0;
        return vec4(0.0);
    }
    return vec4(conic, 3.0 * sqrt(max(lamF.x, 0.0)));
}

/// Project a world-space 3D Gaussian (pWorld, cov3D) into screen-pixel EWA ellipse parameters.
/// `cam` is cameraMatrix(ro, ta, roll); `focal` is fovToFocal(fovDeg); `resolution` is iResolution.xy.
/// Rejects splats crossing or behind `nearZ` BEFORE Jacobian evaluation, fades smoothly across `nearFade`,
/// clamps peripheral Jacobian slopes, validates finite positive eigenvalues, and compensates opacity.
/// Outputs `centerPx` (relative to screen center), `conic` (inv cov2D), `radiusPx`, `viewDepth`, `opacityComp`.
/// @use real-time 3D Gaussian splatting of filaments, pollen, hair, particles
/// @see Zwicker et al. (2002); Michael Moroz, VRChatGaussianSplatting GSMath.cginc#L74 (original GLSL)
bool splatProject2D(
    vec3 pWorld, mat3 cov3D, vec3 ro, mat3 cam, float focal, vec2 resolution,
    float nearZ, float nearFade, float minVarPx, float maxRadiusPx,
    out vec2 centerPx, out vec3 conic, out float radiusPx, out float viewDepth, out float opacityComp
) {
    centerPx = vec2(0.0);
    conic = vec3(0.0);
    radiusPx = 0.0;
    opacityComp = 0.0;

    vec3 t = transpose(cam) * (pWorld - ro);
    viewDepth = t.z;
    if (isnan(t.x) || isnan(t.y) || isnan(t.z) || isinf(t.x) || isinf(t.y) || isinf(t.z)) {
        return false;
    }
    float nz = max(nearZ, 1e-4);
    if (t.z <= nz) return false;

    mat3 covView = transpose(cam) * cov3D * cam;
    float sigmaZ = sqrt(max(covView[2][2], 0.0));
    float fadeSpan = max(nearFade, 1.25 * sigmaZ);
    float nearAlpha = (fadeSpan > 1e-5) ? smoothstep(nz, nz + fadeSpan, t.z) : 1.0;
    if (nearAlpha <= 1e-4) return false;

    float f = max(focal, 1e-4);
    float aspect = resolution.x / max(resolution.y, 1.0);
    float limY = 1.35 / f;
    float limX = limY * aspect;
    float invZ = 1.0 / t.z;
    float tx = clamp(t.x * invZ, -limX, limX) * t.z;
    float ty = clamp(t.y * invZ, -limY, limY) * t.z;

    float fPx = 0.5 * f * resolution.y;
    centerPx = fPx * t.xy * invZ;

    float invZ2 = invZ * invZ;
    vec3 J0 = vec3(fPx * invZ, 0.0, -fPx * tx * invZ2);
    vec3 J1 = vec3(0.0, fPx * invZ, -fPx * ty * invZ2);
    vec3 cov2D = vec3(dot(J0, covView * J0), dot(J0, covView * J1), dot(J1, covView * J1));

    float maxVarPx = (maxRadiusPx / 3.0) * (maxRadiusPx / 3.0);
    float comp = 0.0;
    vec4 clamped = splatClampFootprint(cov2D, minVarPx, maxVarPx, comp);
    if (comp <= 0.0 || clamped.w <= 0.0) return false;

    if (abs(centerPx.x) > 0.5 * resolution.x + clamped.w ||
        abs(centerPx.y) > 0.5 * resolution.y + clamped.w) {
        return false;
    }

    conic = clamped.xyz;
    radiusPx = clamped.w;
    opacityComp = comp * nearAlpha;
    return opacityComp > 1e-4;
}

/// Evaluate the 2D elliptical Gaussian weight at `pixelOffsetPx = fragPx - centerPx` for `conic` = inv(cov2D).
/// Smoothly tapers to 0 at 3 sigma (Mahalanobis^2 = 9) to avoid hard bounding-ellipse rings.
/// @use rasterizing projected 2D Gaussian splats
float splatEval2D(vec2 pixelOffsetPx, vec3 conic) {
    float q = conic.x * pixelOffsetPx.x * pixelOffsetPx.x
            + 2.0 * conic.y * pixelOffsetPx.x * pixelOffsetPx.y
            + conic.z * pixelOffsetPx.y * pixelOffsetPx.y;
    if (q < 0.0 || q >= 9.0) return 0.0;
    return exp(-0.5 * q) * (1.0 - smoothstep(6.25, 9.0, q));
}

/// Accumulate one front-to-back alpha-blended splat contribution into radiance and transmittance.
/// @use compositing depth-sorted Gaussian splats in front-to-back order
void splatFrontToBackStep(inout vec3 accumCol, inout float transmittance, vec3 radiance, float alpha) {
    float a = clamp(alpha, 0.0, 1.0);
    accumCol += transmittance * a * radiance;
    transmittance *= (1.0 - a);
}
