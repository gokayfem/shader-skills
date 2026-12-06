// Image lookup: samples the trilinearly reconstructed density lattice and +1-padded brick majorant table from Buffer A.
float sparseFogDensity(vec3 p) {
    if (any(lessThan(p, VOL_MIN)) || any(greaterThan(p, VOL_MAX))) return 0.0;
    return sampleTrilinearAtlas(iChannel0, p, VOL_MIN, VOL_MAX, GRID_CELLS, SAMPLE_SLICES_PER_ROW) * SIGMA_SCALE;
}

float sparseBrickMajorant(ivec3 brick) {
    return brickMajorantFetch(iChannel0, brick, BRICK_DIMS, BRICK_SLICES_PER_ROW, BRICK_Y_OFFSET) * SIGMA_SCALE;
}

float sparseBrickDensity(vec3 p, ivec3 brick) {
    if (any(lessThan(p, VOL_MIN)) || any(greaterThan(p, VOL_MAX))) return 0.0;
    ivec3 minCell = brick * BRICK_SIZE;
    ivec3 maxCell = min(minCell + BRICK_SIZE - 1, GRID_CELLS - 1);
    return sampleTrilinearAtlas(iChannel0, p, VOL_MIN, VOL_MAX, GRID_CELLS,
                                SAMPLE_SLICES_PER_ROW, minCell, maxCell) * SIGMA_SCALE;
}
