# Forest LOD and temporal shimmer diagnostics

Benchmarking tree representations requires generating one seeded tree as both an exact 3D triangle mesh and a GPU-baked multi-view atlas, sharing lighting, sun, sky, and root-anchored wind across bands, and measuring shimmer separately from disocclusion. Open `multipass/forest-lod/` in `gallery/studies.html` to compare `all-mesh`, `upright-cards`, `parallax-impostors`, and `lod-2band`.

## Contents

- [Dual representation from one seed](#dual-representation-from-one-seed)
- [Parallax impostor marching](#parallax-impostor-marching)
- [Two-band LOD and shared wind](#two-band-lod-and-shared-wind)
- [Motion-compensated shimmer and disocclusion](#motion-compensated-shimmer-and-disocclusion)

## Dual representation from one seed

Generate the canonical tree once per seed with root at `(0, 0, 0)` and normalized height `[0, 1]`. Store trunk, articulated boughs, and needle clusters with vertex normals, vertex AO, material ID (`0` wood, `1` foliage), translucency thickness, and root-anchored wind weights.

Bake the exact GPU mesh into an `8 × 8` full-sphere octahedral atlas (`64` views at `128 × 128` texels = `1024 × 1024`):
- **Albedo + coverage (`RGBA8`)**: `linearToSrgb` base albedo and binary silhouette alpha (`4,194,304` bytes).
- **Normal + AO (`RGBA8`)**: object-space normal and baked vertex AO (`4,194,304` bytes).
- **Depth + material (`RGBA16F`)**: orthographic signed depth `dot(p - center, viewDir) / radius` in `[-1, 1]`, material ID, and thickness (`8,388,608` bytes).

Total steady-state atlas footprint is `16,777,216` bytes (`16.00 MiB`). Using `NEAREST` filtering on depth avoids smearing empty sky depth across branch silhouettes.

## Parallax impostor marching

Rasterize an instanced bounding box expanded slightly for wind sway (`cullFace(FRONT)` so rays entering the box remain valid). Transform the camera ray into canonical un-rotated tree space, intersect the box with `iBox`, and encode the view direction into octahedral grid coordinates to select the nearest atlas slice from the enclosing octahedral triangle.

March the selected view across the box interval in canonical coordinates:

```glsl
// Sample orthographic slice depth at a ray position and test against a thin surface shell.
bool impostorShellHit(float rayDepthNorm, float atlasDepthNorm, float atlasCov, float shellWidth) {
    return atlasCov > 0.5 && rayDepthNorm <= atlasDepthNorm && rayDepthNorm >= atlasDepthNorm - shellWidth;
}
```

When the ray crosses into a view's shell (`shellWidth` around `0.15` in normalized radius units), refine the hit with five binary-search steps, perform a coverage-weighted `2 × 2` filter for albedo and normal within the tile, and write `gl_FragDepth` from the reconstructed world hit so impostors intersect terrain slopes and adjacent 3D meshes accurately.

By contrast, an `upright-cards` baseline rotates a single front slice around Y to face the camera without depth offset or view blending, exposing silhouette error and luminance shimmer under vertical or lateral camera motion.

## Two-band LOD and shared wind

Select near 3D meshes versus far parallax impostors per instance using `projectedErrorPx` from `glsl/camera.glsl`:

```glsl
// Partition tree instances by projected geometric detail error in screen pixels.
bool useNearTreeMesh(float treeScale, float forwardDepth, float focal, float imageHeight, float thresholdPx) {
    float detailErrorWorld = 0.024 * treeScale;
    return projectedErrorPx(detailErrorWorld, forwardDepth, focal, imageHeight) >= thresholdPx;
}
```

Apply the same root-anchored macro bend (`pow(yNorm, 1.45)`) in canonical space to both the 3D mesh vertices and the ray coordinates inside the parallax impostor march so crowns sway together across the LOD boundary. Evaluate `shadeForestSurface` identically on mesh, impostor, upright card, and terrain fragments with warm backlit foliage translucency and aerial fog.

## Motion-compensated shimmer and disocclusion

To distinguish temporal flicker from legitimate camera parallax, output each fragment's previous-frame deformed world position (`prevWorldPos`) and representation ID (`0` sky, `1` terrain, `2` mesh, `3` impostor, `4` card). Reproject `prevWorldPos` with the previous frame's view-projection matrix, reject out-of-bounds UVs, sky/foreground mismatches, or depth discontinuities (`abs(prevDepth - expectedPrevDist) > 0.10 * expectedPrevDist + 0.45`), and compute `abs(curLum - prevLum)` only on mutually visible pixels.

Use the viewer's deterministic fixture paths (`still`, `strafe`, `wind-only`, `disocclusion`, `cut`) and diagnostic modes (`0` final, `1` silhouette/coverage, `2` world normals, `3` LOD band, `4` luminance shimmer error, `5` disocclusion mask) to inspect failing frames before tuning thresholds or adding a coarser canopy band.
