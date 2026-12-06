// Buffer A: bakes the 65x33x33 density lattice (y < 165) and +1-padded 16x8x8 brick majorants (165 <= y < 173).
// Bind Buffer A to its own channel 0 (RGBA32F, NEAREST, CLAMP_TO_EDGE) so it bakes once and caches across frames.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 size = ivec2(iResolution.xy);
    ivec2 px = ivec2(fragCoord);
    ivec2 marker = max(size - 1, ivec2(0));
    if (iFrame > 0 && all(equal(texelFetch(iChannel0, marker, 0).rg, vec2(size)))) {
        fragColor = texelFetch(iChannel0, px, 0);
        return;
    }
    if (all(equal(px, marker))) {
        fragColor = vec4(vec2(size), 0.0, 1.0);
        return;
    }
    if (px.x < SAMPLE_SLICES_PER_ROW * SAMPLE_DIMS.x && px.y < BRICK_Y_OFFSET) {
        int sx = px.x / SAMPLE_DIMS.x;
        int sy = px.y / SAMPLE_DIMS.y;
        int z = sy * SAMPLE_SLICES_PER_ROW + sx;
        if (z < SAMPLE_DIMS.z) {
            ivec3 node = ivec3(px.x % SAMPLE_DIMS.x, px.y % SAMPLE_DIMS.y, z);
            vec3 wp = mix(VOL_MIN, VOL_MAX, vec3(node) / vec3(GRID_CELLS));
            fragColor = vec4(sparseFogDensityExact(wp, VOL_REF_TIME), 0.0, 0.0, 1.0);
            return;
        }
    }
    if (px.x < BRICK_SLICES_PER_ROW * BRICK_DIMS.x && px.y >= BRICK_Y_OFFSET && px.y < BRICK_Y_OFFSET + BRICK_DIMS.y) {
        int bx = px.x % BRICK_DIMS.x;
        int by = px.y - BRICK_Y_OFFSET;
        int bz = px.x / BRICK_DIMS.x;
        if (bz < BRICK_DIMS.z) {
            ivec3 baseNode = ivec3(bx, by, bz) * BRICK_SIZE;
            float bMax = 0.0;
            float bMin = 1e9;
            // Rigorous majorant over all (BRICK_SIZE + 1)^3 = 125 corners of trilinear cells overlapping this brick.
            for (int dz = 0; dz <= BRICK_SIZE; dz++)
            for (int dy = 0; dy <= BRICK_SIZE; dy++)
            for (int dx = 0; dx <= BRICK_SIZE; dx++) {
                ivec3 node = clamp(baseNode + ivec3(dx, dy, dz), ivec3(0), GRID_CELLS);
                vec3 wp = mix(VOL_MIN, VOL_MAX, vec3(node) / vec3(GRID_CELLS));
                float d = sparseFogDensityExact(wp, VOL_REF_TIME);
                bMax = max(bMax, d);
                bMin = min(bMin, d);
            }
            fragColor = vec4(bMax, bMin, bMax > 1e-6 ? 1.0 : 0.0, 1.0);
            return;
        }
    }
    fragColor = vec4(0.0, 0.0, 0.0, 1.0);
}
