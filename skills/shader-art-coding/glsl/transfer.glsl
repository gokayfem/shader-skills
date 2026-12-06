//! transfer: real spherical harmonics and thin-surface light transfer helpers. Directions are unit length.
//! Real orthonormal SH bands follow standard Condon-Shortley-free real basis ordering:
//! L=0: Y00; L=1: Y1,-1(y), Y1,0(z), Y1,1(x); L=2: Y2,-2(xy), Y2,-1(yz), Y2,0(3z^2-1), Y2,1(xz), Y2,2(x^2-y^2);
//! L=3: Y3,-3..Y3,+3.

/// Real orthonormal Spherical Harmonics basis for bands L=0 and L=1 (4 coefficients).
/// @use directional irradiance, diffuse probes, low-order precomputed radiance transfer
/// @see Sloan, Kautz and Snyder, "Precomputed Radiance Transfer for Real-Time Rendering in Dynamic, Low-Frequency Lighting Environments", SIGGRAPH 2002
vec4 shBasisL1(vec3 d) {
    return vec4(0.28209479, 0.48860251 * d.y, 0.48860251 * d.z, 0.48860251 * d.x);
}

/// Real orthonormal Spherical Harmonics basis through order 2 (L=0..2, 9 coefficients packed as b0, b1, b2).
/// @use relightable diffuse transfer, curled-leaf bounce, light probes, ambient occlusion transfer
/// @see Ramamoorthi and Hanrahan, "An Efficient Representation for Irradiance Environment Maps", SIGGRAPH 2001
void shBasisL2(vec3 d, out vec4 b0, out vec4 b1, out float b2) {
    b0 = shBasisL1(d);
    b1 = vec4(
        1.09254843 * d.x * d.y,
        1.09254843 * d.y * d.z,
        0.31539157 * (3.0 * d.z * d.z - 1.0),
        1.09254843 * d.x * d.z
    );
    b2 = 0.54627422 * (d.x * d.x - d.y * d.y);
}

/// Real orthonormal Spherical Harmonics band L=3 basis (7 extra coefficients packed as b3a, b3b).
/// Pair with shBasisL2 for full order-3 (16-coefficient) directional transfer.
/// @use higher-order relightable transfer, sharper grazing shadows and crease bounce
/// @see Sloan, "Stupid Spherical Harmonics (SH) Tricks", GDC 2008
void shBasisL3(vec3 d, out vec4 b3a, out vec3 b3b) {
    float xx = d.x * d.x, yy = d.y * d.y, zz = d.z * d.z;
    float fz = 5.0 * zz - 1.0;
    b3a = vec4(
        0.59004359 * d.y * (3.0 * xx - yy),
        2.89061144 * d.x * d.y * d.z,
        0.45704580 * d.y * fz,
        0.37317633 * d.z * (5.0 * zz - 3.0)
    );
    b3b = vec3(
        0.45704580 * d.x * fz,
        1.44530572 * d.z * (xx - yy),
        0.59004359 * d.x * (xx - 3.0 * yy)
    );
}

/// Evaluate a scalar order-2 real Spherical Harmonics signal at unit direction d.
/// @use reconstructing baked directional transfer for one color channel
/// @see Sloan, Kautz and Snyder, SIGGRAPH 2002
float shEvalL2(vec3 d, vec4 c0, vec4 c1, float c2) {
    vec4 b0, b1;
    float b2;
    shBasisL2(d, b0, b1, b2);
    return dot(c0, b0) + dot(c1, b1) + c2 * b2;
}

/// Evaluate a scalar order-2 SH signal with Hanning-style band damping (window in [0,1]; 1 = unwindowed).
/// Lowering window suppresses Gibbs ringing and negative lobes under bright grazing lights at the cost of softness.
/// @use anti-ringing relightable transfer under harsh directional or grazing lamps
/// @see Sloan, "Stupid Spherical Harmonics (SH) Tricks", GDC 2008
float shEvalL2Windowed(vec3 d, vec4 c0, vec4 c1, float c2, float window) {
    float w = clamp(window, 0.0, 1.0);
    float w1 = 0.5 + 0.5 * w;
    vec4 b0, b1;
    float b2;
    shBasisL2(d, b0, b1, b2);
    return c0.x * b0.x + w1 * dot(c0.yzw, b0.yzw) + w * (dot(c1, b1) + c2 * b2);
}

/// Evaluate a scalar order-3 real Spherical Harmonics signal (16 coefficients) at unit direction d.
/// @use higher-order directional transfer baseline comparison
/// @see Sloan, GDC 2008
float shEvalL3(vec3 d, vec4 c0, vec4 c1, float c2, vec4 c3a, vec3 c3b) {
    vec4 b0, b1, b3a;
    float b2;
    vec3 b3b;
    shBasisL2(d, b0, b1, b2);
    shBasisL3(d, b3a, b3b);
    return dot(c0, b0) + dot(c1, b1) + c2 * b2 + dot(c3a, b3a) + dot(c3b, b3b);
}

/// Analytic order-2 SH projection of an unoccluded clamped cosine lobe max(dot(n, w), 0) (artist units).
/// Useful as an analytic diffuse reference and for validating SH reconstruction accuracy.
/// @use diffuse hemisphere baseline, SH irradiance validation, thin-leaf direct transfer
/// @see Ramamoorthi and Hanrahan, SIGGRAPH 2001
void shProjectLambertL2(vec3 n, out vec4 c0, out vec4 c1, out float c2) {
    vec4 b0, b1;
    float b2;
    shBasisL2(n, b0, b1, b2);
    // Zonal harmonic weights for max(cos(theta), 0): A0 = pi, A1 = 2*pi/3, A2 = pi/4.
    c0 = vec4(3.14159265 * b0.x, 2.09439510 * b0.yzw);
    c1 = 0.78539816 * b1;
    c2 = 0.78539816 * b2;
}

/// Beer-Lambert thin-leaf chlorophyll transmittance attenuated by a normalized vein/thickness mask in [0,1].
/// @use backlit leaves, petals, thin botanical membranes, subsurface transmission masks
/// @see Jacquemoud and Baret, PROSPECT leaf optical properties model (1990)
vec3 leafBeerTransmittance(vec3 baseTrans, vec3 absorbRate, float thicknessMask) {
    float m = max(thicknessMask, 0.0);
    return max(baseTrans, vec3(0.0)) * exp(-m * max(absorbRate, vec3(0.0)));
}

/// Select front or back transfer radiance for a thin two-sided surface and clamp optional negative ringing.
/// Pass minValue = 0.0 for physical display, or a negative sentinel when inspecting raw SH negative lobes.
/// @use two-sided foliage, thin shells, cloth, paper and botanical relightable transfer
/// @see Thin-surface dual-sided precomputed radiance transfer
vec3 shThinLeafTransfer(vec3 frontTransfer, vec3 backTransfer, bool isFront, float minValue) {
    vec3 raw = isFront ? frontTransfer : backTransfer;
    return max(raw, vec3(minValue));
}
