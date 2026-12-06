// Buffer A: Bakes a 128 x 64 x 64 isotropic 3D signed distance field into a 1024 x 512 2D Z-slice tile atlas (8 x 8 tiles).
// Bind Buffer A to itself on iChannel0 for Shadertoy feedback retention; the offline viewer draws this once
// into an RGBA16F linearly filtered 1024 x 512 texture and re-bakes whenever WALL_THICKNESS or CUTAWAY changes.

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 px = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    if (iFrame > 0 && all(equal(size, ivec2(1024, 512)))) {
        fragColor = texelFetch(iChannel0, px, 0);
        return;
    }

    vec2 tileDims = VOL_DIMS.xy;
    vec2 tileIdx = floor(vec2(px) / tileDims);
    vec2 localXY = vec2(px) - tileIdx * tileDims;
    float sliceZ = tileIdx.y * VOL_TILES_PER_ROW + tileIdx.x;

    vec3 uvw = clamp(vec3(localXY, sliceZ) / max(VOL_DIMS - 1.0, vec3(1.0)), 0.0, 1.0);
    vec3 worldP = mix(VOL_MIN, VOL_MAX, uvw);
    vec3 baked = evaluateBakeVoxel(worldP);
    fragColor = vec4(baked, 1.0);
}
