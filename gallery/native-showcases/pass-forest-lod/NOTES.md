# Forest LOD · Sunbreak

## Native renderer

The five files under `native/` are an overlay for the matching shader-skills repository. In a working checkout, apply them at their relative paths, run `python3 skills/shader-art-coding/scripts/build_viewer.py studies.html` from its root and open `studies.html?scene=forest-lod` in WebGL2 with floating-point color buffers. Use the wind-only or strafe path to see motion. The original still path deliberately stays still.

- The canonical mesh builder rasterizes the indexed triangles into 16 hemisphere depth grids at 192². A biased per-vertex visibility test modulates the existing AO component before both mesh upload and atlas baking. This adds CPU work at seed changes. It preserves the vertex layout, geometry, normals, wind weights and indices.
- Common shading places a low sun between crowns, adds directional alpine ridges, snow, cloud structure, height-dependent haze and forward scattering through thin foliage. The sky backdrop is infinitely distant. The mesh adds filtered shoot striations from interpolated vertex attributes and world-space bark grain. Fine grain can slide under strong wind.
- Terrain uses six fixed foreground anchors with representative heights for contact shade and tapering projected shadows. Distant canopy gaps and shafts are procedural. These are static approximations, without a dynamic forest shadow map.
- The parallax impostor keeps the point depth test, dominant octahedral cell, 52 steps and five refinements. Filter coordinates now use texel centers. Material mismatches are rejected and depth discontinuities downweighted inside the tile. Single-view switching can still pop.
- Unchanged host sequence and bindings. Bake the 8×8 atlas of 128² tiles on seed rebuild. Draw sky, terrain and selected trees into HDR/coverage, normal/depth, previous position/representation and metadata. The original ping-pong metric pass compares reprojected display luminance with prior depth validation. Display modes 0–5 remain beauty, coverage, normals, representation, shimmer and disocclusion. Camera cuts and resets invalidate history as before.

## Standalone gallery

Run `python3 work/skills/render.py pass-forest-lod` from the shared can-x20 root. The two GLSL files already include the MIT library functions they use, including hash22, valueNoise, tonemapAgX and linearToSrgb. Each exposes mainImage and needs only iTime and iResolution. The still is at 0.1 s.

These are single-pass review approximations. Both use the same 45° camera, mirror world X into screen-right coordinates, evaluate the original hillside height and anchor six foreground trees at corresponding locations. The other trees use sparse depth rows in place of the native seeded instance list. The loop combines lateral movement and height-weighted wind at integer harmonics of a three-second cycle. Projected tree height controls the blend from detailed sprays to coarser bough envelopes. There is no atlas, mesh rasterizer, G-buffer or temporal metric in these adaptations.

The baseline uses seven tiers and broad olive shoots. The first design in pass1 keeps that structure with a blue overcast fill and the light at the right edge. The final shifts the light into the clearing, adds an alpine skyline, varies branch length and whorl count, tests adjacent tiers, bends individual tips, fades subpixel grain and projects bent grass blades ahead of the terrain hit. The extra whorls and grass are gallery geometry approximations. The native benchmark retains its original tree topology.

## Checks performed

- Ran the shared render script for the first and final passes. glslangValidator reported zero errors and warnings. Inspected 960×540 stills and six distinct 384×216 frames per design in Chrome WebGL2. Compared 960×540 loop endpoints at 0 and 3 s. Maximum absolute 8-bit channel differences were 1 for before and 2 for after.
- Used a temporary local Playwright harness loading the original renderer, manifest, viewer camera functions and original sources with the five native files overlaid in memory. Rendered the original and upgraded hero views at 960×540 with seed 1337. Both reported 124 instances, 66 mesh and 58 impostors, 6,177 vertices and 5,065 triangles per tree. Rendered all four representations and all six modes across still, wind-only, strafe, cut and disocclusion paths, without WebGL errors. These were selected combinations, not a full matrix.
- Separate mode 5 sequence had visible disocclusion during strafe and zero bright mask pixels on both a cut and an independent reset. Seed 2026 rebuilt and produced distinct wind frames. Node comparisons at seeds 0, 1337 and 2026 confirmed identical indices and every vertex field except AO against the original. Repeated upgraded builds were byte-identical.
- No full repository regression suite, viewer UI automation, sustained frame timing or cross-device validation was run. Temporary harness and captures removed.
