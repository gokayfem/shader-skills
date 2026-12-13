// Atlas layout for GPU-baked curled-leaf SH irradiance transfer in iChannel0:
//   Texture dimensions: (16 * 32) x (2 * 32) = 512 x 64 RGBA16F (linear filtering)
//   Horizontal tiles shIdx = 0..15: real SH basis L=0..2 (0..8) and L=3 (9..15)
//   Vertical tiles side = 0 (front/adaxial), side = 1 (back/abaxial)
//   Channels: .rgb = colored indirect crease-bounce irradiance, .a = scalar direct self-shadowed irradiance.

const float LEAF_TILE = 32.0;
const vec2 LEAF_ATLAS_RES = vec2(512.0, 64.0);

vec4 fetchLeafTile4(int shIdx, int side, float u, float v) {
    float vn = clamp(v * 0.5 + 0.5, 0.0, 1.0);
    float uc = clamp(u, 0.0, 1.0);
    // Bake samples at (i + 0.5)/32. Clamp the bilinear footprint to this tile.
    vec2 localPx = clamp(vec2(uc, vn)*LEAF_TILE, vec2(0.5), vec2(LEAF_TILE-0.5));
    vec2 origin = vec2(float(shIdx) * LEAF_TILE, float(side) * LEAF_TILE);
    return texture(iChannel0, (origin + localPx) / LEAF_ATLAS_RES);
}

vec4 fetchLeafTileCoarse8(int shIdx, int side, float u, float v) {
    // Mr.doob-style coarse 8x8 patch interpolation evaluated over the baked atlas
    float vn = clamp(v * 0.5 + 0.5, 0.0, 1.0);
    float uc = clamp(u, 0.0, 1.0);
    float fu = clamp(uc * 8.0 - 0.5, 0.0, 7.0);
    float fv = clamp(vn * 8.0 - 0.5, 0.0, 7.0);
    float u0 = floor(fu), v0 = floor(fv);
    float u1 = min(u0 + 1.0, 7.0), v1 = min(v0 + 1.0, 7.0);
    vec2 f = vec2(fu - u0, fv - v0);
    float su0 = (u0 + 0.5) / 8.0, su1 = (u1 + 0.5) / 8.0;
    float sv0 = (v0 + 0.5) / 8.0 * 2.0 - 1.0, sv1 = (v1 + 0.5) / 8.0 * 2.0 - 1.0;
    vec4 c00 = fetchLeafTile4(shIdx, side, su0, sv0);
    vec4 c10 = fetchLeafTile4(shIdx, side, su1, sv0);
    vec4 c01 = fetchLeafTile4(shIdx, side, su0, sv1);
    vec4 c11 = fetchLeafTile4(shIdx, side, su1, sv1);
    return mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
}

// Returns vec4(bounceIrradRGB, directIrradScalar) evaluated at L=0..2 with optional Hanning windowing
vec4 evalLeafAtlasSplitSH2(float u, float v, int side, vec3 lDir, float shWindow) {
    vec4 c0 = fetchLeafTile4(0, side, u, v);
    vec4 c1 = fetchLeafTile4(1, side, u, v);
    vec4 c2 = fetchLeafTile4(2, side, u, v);
    vec4 c3 = fetchLeafTile4(3, side, u, v);
    vec4 c4 = fetchLeafTile4(4, side, u, v);
    vec4 c5 = fetchLeafTile4(5, side, u, v);
    vec4 c6 = fetchLeafTile4(6, side, u, v);
    vec4 c7 = fetchLeafTile4(7, side, u, v);
    vec4 c8 = fetchLeafTile4(8, side, u, v);
    return vec4(
        shEvalL2Windowed(lDir, vec4(c0.r, c1.r, c2.r, c3.r), vec4(c4.r, c5.r, c6.r, c7.r), c8.r, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.g, c1.g, c2.g, c3.g), vec4(c4.g, c5.g, c6.g, c7.g), c8.g, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.b, c1.b, c2.b, c3.b), vec4(c4.b, c5.b, c6.b, c7.b), c8.b, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.a, c1.a, c2.a, c3.a), vec4(c4.a, c5.a, c6.a, c7.a), c8.a, shWindow)
    );
}

vec4 evalLeafAtlasSplitCoarse(float u, float v, int side, vec3 lDir, float shWindow) {
    vec4 c0 = fetchLeafTileCoarse8(0, side, u, v);
    vec4 c1 = fetchLeafTileCoarse8(1, side, u, v);
    vec4 c2 = fetchLeafTileCoarse8(2, side, u, v);
    vec4 c3 = fetchLeafTileCoarse8(3, side, u, v);
    vec4 c4 = fetchLeafTileCoarse8(4, side, u, v);
    vec4 c5 = fetchLeafTileCoarse8(5, side, u, v);
    vec4 c6 = fetchLeafTileCoarse8(6, side, u, v);
    vec4 c7 = fetchLeafTileCoarse8(7, side, u, v);
    vec4 c8 = fetchLeafTileCoarse8(8, side, u, v);
    return vec4(
        shEvalL2Windowed(lDir, vec4(c0.r, c1.r, c2.r, c3.r), vec4(c4.r, c5.r, c6.r, c7.r), c8.r, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.g, c1.g, c2.g, c3.g), vec4(c4.g, c5.g, c6.g, c7.g), c8.g, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.b, c1.b, c2.b, c3.b), vec4(c4.b, c5.b, c6.b, c7.b), c8.b, shWindow),
        shEvalL2Windowed(lDir, vec4(c0.a, c1.a, c2.a, c3.a), vec4(c4.a, c5.a, c6.a, c7.a), c8.a, shWindow)
    );
}

vec4 evalLeafAtlasSplitSH3(float u, float v, int side, vec3 lDir) {
    vec4 c[16];
    for (int k = 0; k < 16; k++) {
        c[k] = fetchLeafTile4(k, side, u, v);
    }
    return vec4(
        shEvalL3(lDir, vec4(c[0].r, c[1].r, c[2].r, c[3].r), vec4(c[4].r, c[5].r, c[6].r, c[7].r), c[8].r,
                 vec4(c[9].r, c[10].r, c[11].r, c[12].r), vec3(c[13].r, c[14].r, c[15].r)),
        shEvalL3(lDir, vec4(c[0].g, c[1].g, c[2].g, c[3].g), vec4(c[4].g, c[5].g, c[6].g, c[7].g), c[8].g,
                 vec4(c[9].g, c[10].g, c[11].g, c[12].g), vec3(c[13].g, c[14].g, c[15].g)),
        shEvalL3(lDir, vec4(c[0].b, c[1].b, c[2].b, c[3].b), vec4(c[4].b, c[5].b, c[6].b, c[7].b), c[8].b,
                 vec4(c[9].b, c[10].b, c[11].b, c[12].b), vec3(c[13].b, c[14].b, c[15].b)),
        shEvalL3(lDir, vec4(c[0].a, c[1].a, c[2].a, c[3].a), vec4(c[4].a, c[5].a, c[6].a, c[7].a), c[8].a,
                 vec4(c[9].a, c[10].a, c[11].a, c[12].a), vec3(c[13].a, c[14].a, c[15].a))
    );
}
