//! volume: participating media (fog, smoke, clouds, haze) and sparse volumetric transport.
//! mu = dot(rd, l): the cosine between the view ray and the direction TOWARD the light, so forward scattering peaks
//! when looking at the light.
//! Integration follows Hillaire (Frostbite, SIGGRAPH 2015/2016); cloud tricks follow Schneider (Horizon Zero Dawn, 2015);
//! null-scattering and finite-cap tracking separation follow MuTracer (volumeTracking.wgsl.ts) and Novak et al. (2014).

/// Isotropic phase function (scatters equally in all directions).
/// @use dusty fog, thick smoke interiors
float phaseIsotropic() { return 1.0 / (4.0 * PI); }

/// Rayleigh phase function.
/// @use sky scattering by air molecules (blue sky)
float phaseRayleigh(float mu) { return 3.0 / (16.0 * PI) * (1.0 + mu * mu); }

/// Henyey-Greenstein phase function. g in (-1, 1): > 0 forward (silver linings), < 0 backward.
/// @use clouds (g ~ 0.6-0.85), fog glow around lights, underwater light shafts
float phaseHG(float mu, float g) {
    float g2 = g * g;
    return (1.0 - g2) / (4.0 * PI * pow(max(1.0 + g2 - 2.0 * g * mu, 1e-6), 1.5));
}

/// Two-lobe Henyey-Greenstein: a forward lobe gF and a backward lobe gB, mixed by w (weight of the forward lobe).
/// Keeps the silver lining while clouds lit from behind the camera still show detail.
/// @use clouds, smoke lit from varying angles
float phaseDualHG(float mu, float gF, float gB, float w) {
    return mix(phaseHG(mu, gB), phaseHG(mu, gF), w);
}

/// Cornette-Shanks phase (a better-normalized Mie approximation). g = 0.8 for atmospheric haze.
/// @use sun halo in hazy skies, aerosols
float phaseCornetteShanks(float mu, float g) {
    float g2 = g * g;
    return 3.0 / (8.0 * PI) * (1.0 - g2) * (1.0 + mu * mu)
         / ((2.0 + g2) * pow(max(1.0 + g2 - 2.0 * g * mu, 1e-6), 1.5));
}

/// Beer-Powder lighting term for clouds: 2 e^-d (1 - e^-2d), where d is optical depth toward the sun.
/// Darkens cloud edges that face the light like powdered sugar. Not energy-conserving; use it on the direct term only.
/// @use cumulus clouds, puffy smoke
float beerPowder(float d) { return 2.0 * exp(-d) * (1.0 - exp(-2.0 * d)); }

/// One energy-conserving step of volume integration. sigmaT is extinction per unit length (RGB for tinted media),
/// inScatter is in-scattered radiance at this point (including sigmaS, phase and light), ds is step length.
/// Accumulates into radiance and transmittance. At zero extinction the source contributes inScatter * ds.
/// @use any raymarched volume: clouds, smoke, fog, fire, nebulae
void volumeStep(inout vec3 radiance, inout vec3 transmittance, vec3 sigmaT, vec3 inScatter, float ds) {
    vec3 tau = sigmaT * ds;
    vec3 stepT = exp(-tau);
    // (1 - exp(-x)) / x loses precision near zero. Use its Taylor limit per channel.
    vec3 x = min(tau, vec3(0.05));
    vec3 thin = 1.0 + x * (x * (1.0 / 6.0 - x / 24.0) - 0.5);
    vec3 weight = mix(thin, (1.0 - stepT) / max(tau, vec3(0.05)), step(vec3(0.05), tau));
    radiance += transmittance * inScatter * (ds * weight);
    transmittance *= stepT;
}

/// Distance fog amount (0 = clear, 1 = fully fogged) for distance t.
/// @use depth cueing, haze, underwater murk
float distanceFog(float t, float density) { return 1.0 - exp(-t * density); }

/// Analytic height fog for density a * exp(-b * y) along the ray segment [0, t]. Thick near the ground, thin above.
/// Returns the fog amount in [0,1].
/// @use valley mist, ground fog, layered haze in landscapes
/// @see https://iquilezles.org/articles/fog/
float heightFog(vec3 ro, vec3 rd, float t, float a, float b) {
    if (a <= 0.0 || t <= 0.0) return 0.0;
    // Integrate from the denser end so the exponential in the ratio never grows.
    float rise = t * rd.y * b;
    float x = abs(rise);
    float mean = x < 0.01 ? 1.0 - x * (0.5 - x / 6.0) : (1.0 - exp(-x)) / x;
    float peak = a * exp(-ro.y * b - min(rise, 0.0));
    return 1.0 - exp(-peak * t * mean);
}

/// Analytic uniform slab transmission exp(-sigmaT * distance) for scalar extinction sigmaT >= 0.
/// Negative inputs are clamped to zero so homogeneous analytical baselines never exceed 1.
/// @use homogeneous fog slabs, analytical validation baselines, uniform optical segments
/// @range [0,1]
/// @see https://www.pbr-book.org/4ed/Volume_Scattering/Transmittance
float slabTransmittance(float sigmaT, float distance) {
    return exp(-max(sigmaT, 0.0) * max(distance, 0.0));
}

/// Clip a ray (ro, rd) to the axis-aligned box [boxMin, boxMax] and [0, tMax].
/// Returns vec2(tEnter, tExit), or vec2(-1.0) when the clipped interval is empty.
/// @use bounding heterogeneous density grids, clipping volumetric marches to an AABB
vec2 volumeBoxBounds(vec3 ro, vec3 rd, vec3 boxMin, vec3 boxMax, float tMax) {
    vec3 center = 0.5 * (boxMin + boxMax);
    vec3 halfExtents = max(0.5 * (boxMax - boxMin), vec3(1e-6));
    vec2 hit = iBox(ro - center, rd, halfExtents);
    if (hit.y < 0.0) return vec2(-1.0);
    float tEnter = max(hit.x, 0.0);
    float tExit = min(hit.y, tMax);
    if (tExit <= tEnter) return vec2(-1.0);
    return vec2(tEnter, tExit);
}

/// Accumulate one deterministic quadrature step into opticalDepth and return updated transmittance exp(-opticalDepth).
/// @use deterministic fine-step quadrature reference for heterogeneous media
/// @range [0,1]
float quadratureStep(inout float opticalDepth, float sigmaT, float ds) {
    opticalDepth += max(sigmaT, 0.0) * max(ds, 0.0);
    return exp(-opticalDepth);
}

/// Exponential free-flight distance -ln(1 - u) / majorant for delta and ratio tracking in bounded media.
/// Clamps u away from 1 and majorant away from 0 to prevent NaN or division by zero.
/// @use delta tracking (Woodcock) and ratio tracking shadow transmittance
/// @see https://pbr-book.org/4ed/Volume_Scattering/Transmittance
float deltaTrackFreeFlight(float majorant, float u) {
    float xi = clamp(u, 0.0, 0.999999);
    return -log(max(1.0 - xi, 1e-6)) / max(majorant, 1e-6);
}

/// Ratio-tracking null-collision weight (1 - sigmaT / majorant) with explicit majorant bound checking.
/// Increments boundViolations when sigmaT exceeds majorant beyond floating-point tolerance.
/// @use ratio-tracked shadow transmission in heterogeneous grids with brick or global majorants
/// @range [0,1]
/// @see Novak et al., "Residual Ratio Tracking for Estimating Attenuation in Participating Media" (SIGGRAPH Asia 2014)
float ratioTrackNullWeight(float sigmaT, float majorant, inout int boundViolations) {
    float maj = max(majorant, 1e-6);
    if (sigmaT > maj + 1e-5) boundViolations += 1;
    return clamp(1.0 - max(sigmaT, 0.0) / maj, 0.0, 1.0);
}

/// Apply one ratio-tracking null-scattering event, updating transmittance, randomEvents and boundViolations.
/// @use unbiased finite-cap ratio tracking along shadow and camera segments
/// @see https://github.com/pissang/mutracer/blob/84bb2849f98906156100b7be81ca93c0515af640/src/renderer/wgsl/chunks/volumeTracking.wgsl.ts#L16
void ratioTrackStep(inout float transmittance, float sigmaT, float majorant, inout int randomEvents, inout int boundViolations) {
    randomEvents += 1;
    transmittance *= ratioTrackNullWeight(sigmaT, majorant, boundViolations);
}

/// Evaluate one delta-tracking (Woodcock) collision test against uAccept in [0,1).
/// Returns true on a real collision (scatter/absorption) and false on a null collision, while logging events and bound checks.
/// @use unbiased single-scattering free-flight sampling in heterogeneous media
/// @see https://github.com/pissang/mutracer/blob/84bb2849f98906156100b7be81ca93c0515af640/src/renderer/wgsl/chunks/volumeTracking.wgsl.ts#L1
bool deltaTrackAccept(float sigmaT, float majorant, float uAccept, inout int randomEvents, inout int boundViolations) {
    randomEvents += 1;
    float maj = max(majorant, 1e-6);
    if (sigmaT > maj + 1e-5) boundViolations += 1;
    return clamp(uAccept, 0.0, 0.999999) * maj < max(sigmaT, 0.0);
}

/// Map a 3D lattice index idx in [0, dims - 1] to a 2D texture coordinate packed with slicesPerRow z-slices per row.
/// @use packing 3D density lattices and brick majorant tables into 2D floating-point buffers
ivec2 atlasCoord3D(ivec3 idx, ivec3 dims, int slicesPerRow) {
    ivec3 c = clamp(idx, ivec3(0), dims - 1);
    int sx = c.z % slicesPerRow;
    int sy = c.z / slicesPerRow;
    return ivec2(sx * dims.x + c.x, sy * dims.y + c.y);
}

/// Maximum of the 8 corner densities of a trilinear cell, giving its exact trilinear upper bound.
/// @use computing and verifying rigorous cell and brick majorants on trilinearly interpolated grids
float trilinearCornerMax(float c000, float c100, float c010, float c110,
                         float c001, float c101, float c011, float c111) {
    return max(max(max(c000, c100), max(c010, c110)),
               max(max(c001, c101), max(c011, c111)));
}

/// Sample a trilinearly interpolated scalar density field from a 2D atlas storing (cellDims + 1) lattice nodes in .r.
/// Clamping cell indices to [minCell, maxCell] keeps all 8 corners inside the brick's +1-padded sample block.
/// @use rigorous brick-bounded density reconstruction in sparse volume tracking
float sampleTrilinearAtlas(sampler2D atlas, vec3 p, vec3 boxMin, vec3 boxMax, ivec3 cellDims,
                           int slicesPerRow, ivec3 minCell, ivec3 maxCell) {
    vec3 u = clamp((p - boxMin) / max(boxMax - boxMin, vec3(1e-6)), vec3(0.0), vec3(1.0)) * vec3(cellDims);
    ivec3 c = clamp(ivec3(floor(u)), minCell, maxCell);
    vec3 f = clamp(u - vec3(c), vec3(0.0), vec3(1.0));
    ivec3 sampleDims = cellDims + 1;
    float c000 = texelFetch(atlas, atlasCoord3D(c + ivec3(0, 0, 0), sampleDims, slicesPerRow), 0).r;
    float c100 = texelFetch(atlas, atlasCoord3D(c + ivec3(1, 0, 0), sampleDims, slicesPerRow), 0).r;
    float c010 = texelFetch(atlas, atlasCoord3D(c + ivec3(0, 1, 0), sampleDims, slicesPerRow), 0).r;
    float c110 = texelFetch(atlas, atlasCoord3D(c + ivec3(1, 1, 0), sampleDims, slicesPerRow), 0).r;
    float c001 = texelFetch(atlas, atlasCoord3D(c + ivec3(0, 0, 1), sampleDims, slicesPerRow), 0).r;
    float c101 = texelFetch(atlas, atlasCoord3D(c + ivec3(1, 0, 1), sampleDims, slicesPerRow), 0).r;
    float c011 = texelFetch(atlas, atlasCoord3D(c + ivec3(0, 1, 1), sampleDims, slicesPerRow), 0).r;
    float c111 = texelFetch(atlas, atlasCoord3D(c + ivec3(1, 1, 1), sampleDims, slicesPerRow), 0).r;
    float x00 = mix(c000, c100, f.x);
    float x10 = mix(c010, c110, f.x);
    float x01 = mix(c001, c101, f.x);
    float x11 = mix(c011, c111, f.x);
    return mix(mix(x00, x10, f.y), mix(x01, x11, f.y), f.z);
}
float sampleTrilinearAtlas(sampler2D atlas, vec3 p, vec3 boxMin, vec3 boxMax, ivec3 cellDims, int slicesPerRow) {
    return sampleTrilinearAtlas(atlas, p, boxMin, boxMax, cellDims, slicesPerRow, ivec3(0), cellDims - 1);
}

/// Fetch a precomputed brick majorant stored in .r of a 2D atlas starting at row yOffset.
/// @use skipping empty bricks and choosing per-brick majorants in 3D DDA traversal
float brickMajorantFetch(sampler2D atlas, ivec3 brick, ivec3 brickDims, int slicesPerRow, int yOffset) {
    return texelFetch(atlas, ivec2(0, yOffset) + atlasCoord3D(brick, brickDims, slicesPerRow), 0).r;
}

/// Initialize Amanatides-Woo 3D DDA brick traversal at ray parameter tEnter inside [boxMin, boxMax].
/// Sets the starting brick index, integer step sign, distance to next brick boundary tNext, and per-axis step tDelta.
/// @use empty-brick skipping in sparse volumetric tracking and raymarching
/// @see Amanatides and Woo, "A Fast Voxel Traversal Algorithm for Ray Tracing" (Eurographics 1987)
void brickDdaInit(vec3 ro, vec3 rd, float tEnter, vec3 boxMin, vec3 boxMax, ivec3 brickDims,
                  out ivec3 brick, out ivec3 stepDir, out vec3 tNext, out vec3 tDelta) {
    vec3 extent = max(boxMax - boxMin, vec3(1e-6));
    vec3 brickSize = extent / vec3(brickDims);
    vec3 pStart = ro + rd * (tEnter + 1e-5);
    vec3 g = clamp((pStart - boxMin) / brickSize, vec3(0.0), vec3(brickDims) - 1e-4);
    brick = clamp(ivec3(floor(g)), ivec3(0), brickDims - 1);
    for (int a = 0; a < 3; a++) {
        float d = rd[a];
        if (abs(d) < 1e-8) {
            stepDir[a] = 1;
            tDelta[a] = 1e20;
            tNext[a] = 1e20;
        } else if (d > 0.0) {
            stepDir[a] = 1;
            float nextPlane = boxMin[a] + float(brick[a] + 1) * brickSize[a];
            tDelta[a] = brickSize[a] / d;
            tNext[a] = max(tEnter, (nextPlane - ro[a]) / d);
        } else {
            stepDir[a] = -1;
            float nextPlane = boxMin[a] + float(brick[a]) * brickSize[a];
            tDelta[a] = -brickSize[a] / d;
            tNext[a] = max(tEnter, (nextPlane - ro[a]) / d);
        }
    }
}

/// Ray parameter t where the DDA exits the current brick.
/// @use clamping per-brick ratio tracking or quadrature to the brick exit boundary
float brickDdaNextT(vec3 tNext) {
    return min(tNext.x, min(tNext.y, tNext.z));
}

/// Advance the 3D DDA state by one brick across the nearest exit plane.
/// @use stepping through sparse brick grids
void brickDdaStep(inout ivec3 brick, ivec3 stepDir, inout vec3 tNext, vec3 tDelta) {
    if (tNext.x <= tNext.y && tNext.x <= tNext.z) {
        brick.x += stepDir.x;
        tNext.x += tDelta.x;
    } else if (tNext.y <= tNext.z) {
        brick.y += stepDir.y;
        tNext.y += tDelta.y;
    } else {
        brick.z += stepDir.z;
        tNext.z += tDelta.z;
    }
}

/// Return true if brick lies inside [0, brickDims - 1].
/// @use terminating 3D DDA brick loops cleanly
bool brickInBounds(ivec3 brick, ivec3 brickDims) {
    return all(greaterThanEqual(brick, ivec3(0))) && all(lessThan(brick, brickDims));
}
