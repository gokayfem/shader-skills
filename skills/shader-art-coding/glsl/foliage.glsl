//! foliage: rest-pose wind deformation, world-anchored toroidal contact field, and LOD ground-cover shading.
//! Target: GLSL ES 3.00 (Shadertoy / WebGL2). Original MIT implementation; inspired techniques cited in @see.

/// Harmonic transfer response of a damped spring at frequency ratio n / 3.35.
/// @use periodic wind gust modeling inside foliageWindGust
float foliageSpringHarmonic(float phase, float n) {
    float ratio = n / 3.35;
    float realPart = 1.0 - ratio * ratio;
    float loss = 2.0 * 0.24 * ratio;
    return (realPart * cos(n * phase) + loss * sin(n * phase))
         / (realPart * realPart + loss * loss);
}

/// Orthonormal bending frame whose Z column points along axis and Y column aligns with the transverse part of bendDir.
/// Falls back cleanly when bendDir is zero or parallel to axis.
/// @use anchoring grass blades, stems, kelp and trees before wind/contact deformation
/// @see https://github.com/gokayfem/glsl-studies/blob/main/common/wind.glsl
mat3 foliageWindFrame(vec3 axis, vec3 bendDir) {
    float axisLen = length(axis);
    vec3 z = axisLen > 1e-6 ? axis / axisLen : vec3(0.0, 0.0, 1.0);
    vec3 y = bendDir - z * dot(bendDir, z);
    float bendLen2 = dot(bendDir, bendDir);
    if (dot(y, y) <= 1e-10 * max(bendLen2, 1e-10)) {
        vec3 ref = abs(z.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
        y = ref - z * dot(ref, z);
    }
    y = normalize(y);
    return mat3(cross(y, z), y, z);
}

/// Periodic wind gust response: vec3(dimensionless bend, axial roll radians, dimensionless edge flutter).
/// intensity in [0,1], period in seconds. Returns zero when period <= 0 or intensity <= 0.
/// @use swaying grass meadows, reeds, foliage canopies
/// @see https://github.com/gokayfem/glsl-studies/blob/main/common/wind.glsl
vec3 foliageWindGust(float seconds, float period, float intensity, float flutterPhase) {
    float strength = clamp(intensity, 0.0, 1.0);
    if (strength <= 0.0 || period <= 0.0) return vec3(0.0);
    float phase = TAU * (mod(seconds, period) / period);
    float gust = 0.5 - 0.5 * cos(phase);
    gust *= gust;
    gust *= gust;
    float bend = (35.0 - 56.0 * foliageSpringHarmonic(phase, 1.0)
                + 28.0 * foliageSpringHarmonic(phase, 2.0)
                - 8.0 * foliageSpringHarmonic(phase, 3.0)
                + foliageSpringHarmonic(phase, 4.0)) / 128.0;
    float load = strength * gust;
    float flutter = smoothstep(0.18, 0.76, load);
    return vec3(strength * bend,
                0.16 * load + 0.43 * flutter * sin(8.0 * phase + flutterPhase - 0.55),
                flutter * sin(8.0 * phase + flutterPhase - 1.18));
}

/// Feed contact displacement and trample weight into a rest-pose wind vector.
/// Damps ambient wind sway and twist under heavy contact and adds the contact push.
/// Returns vec4(combinedDispXZ, dampedRoll, flatten in [0,1]).
/// @use combining wind gusts with persistent character/probe contact trails
vec4 foliageCombineWindContact(vec2 windBendXZ, float windRoll, vec2 contactDispXZ, float contactWeight) {
    float w = clamp(contactWeight, 0.0, 1.0);
    vec2 totalXZ = windBendXZ * (1.0 - 0.75 * w) + contactDispXZ;
    float roll = windRoll * (1.0 - 0.80 * w);
    return vec4(totalXZ, roll, w);
}

/// Deform a rest-pose point along frame[2] over [0, span] with tip bend pose.x, twist pose.y, and vertical flatten [0,1].
/// Coordinates behind the anchor (local z <= 0) stay fixed. Exact inverse is foliageRestPoint.
/// @use bending grass blades, leaves and stems from wind and contact trails
/// @see https://github.com/gokayfem/glsl-studies/blob/main/common/wind.glsl
vec3 foliageDeformPoint(vec3 point, vec3 anchor, mat3 frame, float span, vec2 pose, float flatten) {
    float scaleZ = 1.0 - 0.42 * clamp(flatten, 0.0, 1.0);
    if (span <= 0.0 || (all(equal(pose, vec2(0.0))) && scaleZ == 1.0)) return point;
    vec3 p = transpose(frame) * (point - anchor);
    if (p.z <= 0.0) return point;
    float s = smoothstep(0.0, span, p.z);
    if (pose.y != 0.0) p.xy = rot2(pose.y * s) * p.xy;
    p.xy += vec2(0.0, pose.x * s);
    p.z *= scaleZ;
    return anchor + frame * p;
}

/// Apply the inverse-transpose Jacobian of foliageDeformPoint to a unit rest-pose normal.
/// Pass the undeformed point and its unit normal in the same coordinate space as anchor and frame.
/// @use smooth shading on wind- and contact-bent grass blades
vec3 foliageDeformNormal(vec3 point, vec3 normal, vec3 anchor, mat3 frame, float span, vec2 pose, float flatten) {
    float scaleZ = 1.0 - 0.42 * clamp(flatten, 0.0, 1.0);
    if (span <= 0.0 || (all(equal(pose, vec2(0.0))) && scaleZ == 1.0)) return normal;
    vec3 p = transpose(frame) * (point - anchor);
    if (p.z <= 0.0) return normal;
    float u = clamp(p.z / span, 0.0, 1.0);
    float slope = 6.0 * u * (1.0 - u) / span;
    float angle = pose.y * smoothstep(0.0, span, p.z);
    vec2 radial = pose.y != 0.0 ? rot2(angle) * p.xy : p.xy;
    vec2 shear = slope * (pose.y * vec2(-radial.y, radial.x) + vec2(0.0, pose.x));
    vec3 n = transpose(frame) * normal;
    if (pose.y != 0.0) n.xy = rot2(angle) * n.xy;
    n.z = (n.z - dot(n.xy, shear)) / scaleZ;
    return normalize(frame * n);
}

/// Recover the rest-pose point corresponding to a deformed point from foliageDeformPoint.
/// @use raymarching implicit foliage SDFs deformed by wind and contact fields
vec3 foliageRestPoint(vec3 point, vec3 anchor, mat3 frame, float span, vec2 pose, float flatten) {
    float scaleZ = 1.0 - 0.42 * clamp(flatten, 0.0, 1.0);
    if (span <= 0.0 || (all(equal(pose, vec2(0.0))) && scaleZ == 1.0)) return point;
    vec3 p = transpose(frame) * (point - anchor);
    if (p.z <= 0.0) return point;
    p.z /= scaleZ;
    float s = smoothstep(0.0, span, p.z);
    p.xy = rot2(-pose.y * s) * (p.xy - vec2(0.0, pose.x * s));
    return anchor + frame * p;
}

/// Conservative sphere-tracing step scale for an SDF evaluated at foliageRestPoint.
/// queryRadius bounds transverse distance from the anchor axis inside the marched volume.
/// @use preventing overstepping when raymarching wind- and contact-bent foliage
float foliageMarchScale(float queryRadius, float span, vec2 pose, float flatten) {
    if (span <= 0.0) return 1.0;
    float scaleZ = 1.0 - 0.42 * clamp(flatten, 0.0, 1.0);
    float shear = (1.5 / span) * (abs(pose.x) + abs(pose.y) * (max(0.0, queryRadius) + abs(pose.x)));
    float lip = 0.5 * (shear + sqrt(4.0 / (scaleZ * scaleZ) + shear * shear));
    return min(1.0, 1.0 / max(lip, 1.0));
}

/// Wrap an arbitrary signed world cell index into toroidal texture coordinates [0, dim - 1].
/// Avoids undefined negative integer modulo in GLSL ES 3.00.
/// @use world-anchored scrollable grass contact grids and toroidal caches
ivec2 foliageToroidalTexel(ivec2 cell, ivec2 dim) {
    ivec2 safeDim = max(dim, ivec2(1));
    ivec2 q = ivec2(floor(vec2(cell) / vec2(safeDim)));
    ivec2 r = cell - q * safeDim;
    if (r.x < 0) r.x += safeDim.x;
    if (r.x >= safeDim.x) r.x -= safeDim.x;
    if (r.y < 0) r.y += safeDim.y;
    if (r.y >= safeDim.y) r.y -= safeDim.y;
    return r;
}

/// Map a toroidal texel [0, dim - 1] back to its unique active world cell inside [originCell, originCell + dim - 1].
/// @use Buffer A update passes for world-anchored toroidal contact fields
ivec2 foliageCellToWorld(ivec2 texel, ivec2 originCell, ivec2 dim) {
    return originCell + foliageToroidalTexel(texel - originCell, dim);
}

/// Test whether worldCell lies inside the active grid window [originCell, originCell + dim).
/// Returns false for newly exposed rows/cols after scroll or all cells after a teleport.
/// @use clearing newly exposed toroidal cells and preventing out-of-bounds wrap sampling
bool foliageCellInWindow(ivec2 worldCell, ivec2 originCell, ivec2 dim) {
    return all(greaterThanEqual(worldCell, originCell))
        && all(lessThan(worldCell, originCell + dim));
}

/// Pack 2D velocity in [-maxSpeed, maxSpeed] into a float32-exact integer (0.0 encodes zero velocity).
/// Uses 2x11-bit quantization so cleared vec4(0.0) texels decode directly to (0.0, 0.0).
/// @use storing 2D contact velocity alongside displacement and weight in one RGBA32F buffer
float foliagePackVelocity(vec2 vel, float maxSpeed) {
    float s = max(maxSpeed, 1e-4);
    vec2 n = clamp(vel / s, -1.0, 1.0) * 0.5 + 0.5;
    ivec2 q = ivec2(clamp(floor(n * 2046.0 + 0.5), 0.0, 2046.0));
    return float((q.x - 1023) * 2048 + (q.y - 1023));
}

/// Unpack a 2D velocity encoded by foliagePackVelocity.
/// @use reading previous velocity in a toroidal contact field simulation pass
vec2 foliageUnpackVelocity(float packed, float maxSpeed) {
    float s = max(maxSpeed, 1e-4);
    float shifted = clamp(floor(packed + 0.5) + 2096127.0, 0.0, 4192254.0);
    float qx = floor(shifted / 2048.0);
    float qy = shifted - qx * 2048.0;
    vec2 n = vec2(qx, qy) / 2046.0;
    return (n * 2.0 - 1.0) * s;
}

/// Advance one fixed timestep of the grass contact field using exact analytical critically damped recovery.
/// prevState stores (disp.x, disp.z, contactWeight, packedVel). Returns updated vec4 state.
/// @use fixed-timestep Buffer A simulation of trampled grass trails with smooth overshoot-free recovery
/// @see SamG-Coder/BakedVoxelLighting (toroidal contact grid, weight and critically damped recovery)
vec4 foliageContactStep(vec4 prevState, vec2 pushDisp, float pushWeight, float contactMask,
                        float dt, float omega, float weightDecay, float maxDisp, float maxSpeed) {
    float m = clamp(contactMask, 0.0, 1.0);
    float safeDt = max(dt, 0.0);
    float w = max(omega, 0.0);
    vec2 disp = prevState.rg;
    vec2 vel = foliageUnpackVelocity(prevState.a, maxSpeed);
    float weight = clamp(prevState.b, 0.0, 1.0);

    float e = exp(-w * safeDt);
    vec2 j = vel + w * disp;
    disp = e * (disp + j * safeDt);
    vel = e * (vel - j * w * safeDt);
    weight *= exp(-max(weightDecay, 0.0) * safeDt);

    if (m > 0.0) {
        vec2 targetDisp = pushDisp;
        float tLen = length(targetDisp);
        if (tLen > maxDisp && tLen > 1e-6) targetDisp *= maxDisp / tLen;
        vec2 delta = targetDisp - disp;
        disp = mix(disp, targetDisp, clamp(m * 0.85, 0.0, 1.0));
        vec2 impulseVel = delta / max(safeDt, 1e-3) * 0.22;
        vel = mix(vel, impulseVel, clamp(m * 0.45, 0.0, 1.0));
        weight = max(weight, clamp(pushWeight, 0.0, 1.0));
    }

    float dLen = length(disp);
    if (dLen > maxDisp && dLen > 1e-6) disp *= maxDisp / dLen;
    float vLen = length(vel);
    if (vLen > maxSpeed && vLen > 1e-6) vel *= maxSpeed / vLen;
    return vec4(disp, clamp(weight, 0.0, 1.0), foliagePackVelocity(vel, maxSpeed));
}

/// Bilinearly sample the world-anchored toroidal contact field at worldXZ via texelFetch.
/// Returns vec3(disp.x, disp.z, contactWeight), faded at window borders and zero outside the active grid.
/// @use shared lookup by both near individual grass blades and far ground cover across LOD boundaries
vec3 foliageSampleContact(sampler2D field, vec2 worldXZ, ivec2 originCell, float cellSize, ivec2 dim) {
    vec2 gridCoord = worldXZ / max(cellSize, 1e-5) - 0.5;
    vec2 local = gridCoord - vec2(originCell);
    vec2 fdim = vec2(dim);
    vec2 edge = smoothstep(vec2(0.0), vec2(1.5), local)
              * (1.0 - smoothstep(fdim - 2.5, fdim - 1.0, local));
    float windowMask = edge.x * edge.y;
    if (windowMask <= 0.0) return vec3(0.0);
    vec2 baseF = floor(gridCoord);
    vec2 f = gridCoord - baseF;
    ivec2 c00 = ivec2(baseF);
    vec3 s00 = foliageCellInWindow(c00, originCell, dim)
             ? texelFetch(field, foliageToroidalTexel(c00, dim), 0).rgb : vec3(0.0);
    vec3 s10 = foliageCellInWindow(c00 + ivec2(1, 0), originCell, dim)
             ? texelFetch(field, foliageToroidalTexel(c00 + ivec2(1, 0), dim), 0).rgb : vec3(0.0);
    vec3 s01 = foliageCellInWindow(c00 + ivec2(0, 1), originCell, dim)
             ? texelFetch(field, foliageToroidalTexel(c00 + ivec2(0, 1), dim), 0).rgb : vec3(0.0);
    vec3 s11 = foliageCellInWindow(c00 + ivec2(1, 1), originCell, dim)
             ? texelFetch(field, foliageToroidalTexel(c00 + ivec2(1, 1), dim), 0).rgb : vec3(0.0);
    return mix(mix(s00, s10, f.x), mix(s01, s11, f.x), f.y) * windowMask;
}

/// Tilt a far ground-cover normal in the direction of total grass bend (contact + wind) for LOD continuity.
/// @use far ground cover shading responding to the same contact field as near 3D blades
vec3 foliageCoverNormal(vec3 groundNormal, vec2 totalDispXZ, float contactWeight, float tiltStrength) {
    float scale = max(tiltStrength, 0.0) * (0.45 + 0.55 * clamp(contactWeight, 0.0, 1.0));
    vec3 tilted = groundNormal + vec3(totalDispXZ.x, 0.0, totalDispXZ.y) * scale;
    float len = length(tilted);
    return len > 1e-6 ? tilted / len : vec3(0.0, 1.0, 0.0);
}

/// Ambient-occlusion brightness factor for crushed/trampled ground cover in [minAO, 1].
/// @use darkening trampled trails in far ground cover to match near bent-blade shadowing
/// @range [0,1]
float foliageCoverAO(float contactWeight, float minAO) {
    float floorAO = clamp(minAO, 0.0, 1.0);
    return mix(1.0, floorAO, clamp(contactWeight, 0.0, 1.0));
}
