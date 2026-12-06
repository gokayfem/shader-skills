// Geometric coarse-grid Poisson operator bake: builds exact symmetric -Delta_{h_l} at level l+1
// while keeping the interior baffle watertight (non-bridging) down to the coarsest level.
// @see https://github.com/vassvik/vertex-grid-multigrid/blob/a074401020db3eab256111a3e2ae11ee92a8f5a2/main.odin#L522

float coarseKind(ivec2 ij, ivec2 size) {
    if (ij.x < 0 || ij.x >= size.x || ij.y < 0 || ij.y >= size.y) return 0.0;
    vec2 uv = (vec2(ij) + 0.5) / vec2(size);
    vec2 p = uvToDuct(uv);
    float wallPad = 0.52 * DUCT_DOMAIN_SIZE / float(size.x);
    if (ductChannelSDF(p) >= wallPad) return 0.0;
    // Keep baffle at least ~0.65 coarse cell half-diagonal thick so it never develops pinholes.
    float pad = max(0.0, 0.62 * DUCT_DOMAIN_SIZE / float(size.x) - 0.025);
    if (ductBaffleSDF(p) < pad) return 0.0;
    if (ij.y == size.y - 1) return 2.0;
    return 1.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    float c = coarseKind(ij, size);
    if (c < 0.5 || c > 1.5) {
        fragColor = vec4(0.0, 0.0, 0.0, c);
        return;
    }

    float kW = coarseKind(ij + ivec2(-1, 0), size);
    float kE = coarseKind(ij + ivec2(1, 0), size);
    float kS = coarseKind(ij + ivec2(0, -1), size);
    float kN = coarseKind(ij + ivec2(0, 1), size);

    float wW = (kW > 0.5 && kW < 1.5) ? 1.0 : 0.0;
    float wE = (kE > 0.5 && kE < 1.5) ? 1.0 : 0.0;
    float wS = (kS > 0.5 && kS < 1.5) ? 1.0 : 0.0;
    float wN = (kN > 0.5 && kN < 1.5) ? 1.0 : 0.0;
    float wDir = (kN > 1.5 ? 1.0 : 0.0) + (kE > 1.5 ? 1.0 : 0.0)
               + (kS > 1.5 ? 1.0 : 0.0) + (kW > 1.5 ? 1.0 : 0.0);

    float wD = wW + wE + wS + wN + wDir;
    fragColor = vec4(wE, wN, wD, 1.0);
}
