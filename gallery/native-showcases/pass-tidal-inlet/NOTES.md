# Tidal inlet — low sun at the sluice

## Native study

Only `native/skills/shader-art-coding/multipass/tidal-inlet/image.glsl` changes. Overlay that file at the same relative path in a shader-skills checkout. From its root run `python3 skills/shader-art-coding/scripts/build_viewer.py studies.html`. Open studies.html and select Tidal Inlet. For the downstream view use camera 1 and gate 0.48. Reset with initial mode 0 and let the bore advance over the dry channel. Mode 1 starts with water on both sides.

The original 256×144 nearest RGBA32F ping-pong targets run at 0.008 s per step with four substeps per frame. Channel order is unchanged.

| Stage | Inputs from channel 0 upward | Output |
| --- | --- | --- |
| Flux | previous state, previous flux, previous diag | current flux |
| State | previous state, current flux, previous diag | current state |
| Diag | previous state, current state, current flux, previous diag | current diag |
| Image | current state, current diag | display |

All controls, initialization, bed evolution, ledgers and diagnostics stay in the original pipeline. Render-only relief adds irregular riprap and grass to the sampled bed, plus fasteners and wheel details to the original structure SDF. The solver still sees the canonical bed and opening. The final view uses two subpixel rays, a low sun, weathered enamel, damp blocks and atmospheric ridge silhouettes. The first design in pass1 uses daylight, red steel and blue-green oxidized sheet.

Water normals combine wet-neighbor surface gradients, nine footprint-filtered waterWaveD components and current-oriented chop. Wave frequencies use a representative 0.6 m depth and round to integral cycles in three seconds. Two staggered noise windows follow local velocity with cosine blending to bound stretching. Speed, slope, distance from the opening and depth control foam coverage. Reflections trace the structure for up to 25 steps with an approximate sky and bank fallback. Three relaxed depth updates along the refracted ray estimate the bed intersection before sediment-dependent Beer attenuation. Foam, ripples and distant landscape are shading approximations. Reflections omit terrain tracing. Fine grass, foam and highlights can shimmer at reduced resolution. Two samples and secondary rays increase display cost. No frame-time benchmark was run.

## Gallery adaptations

before.glsl and after.glsl are self-contained mainImage sources with bundled MIT shader-skills functions. Both use the same tighter downstream camera, fixed 48% gate, canonical analytic bed and three-second periodic surrogate for a developed flow. A smooth head drop, traveling tailwater oscillation and spreading jet replace the feedback textures. Wetness follows elevation and sediment concentration is fixed. The baseline retains the original shading with periodic timing substitutions. Neither review shader reproduces simulated initial conditions, erosion, boundary interactions or conservation. Native simulation time continues through the loop.

## Checks

- Ran `python3 work/skills/render.py pass-tidal-inlet` from the shared root for both designs and refinements. glslangValidator and Chrome WebGL2 succeeded. Inspected 960×540 stills and six distinct 384×216 frames per design at half-second intervals. Separate WebGL2 draws at 0 and 3 seconds produced identical 960×540 PNG data for each final review shader.
- Built an isolated single-scene HTML test using the repository viewer, build_viewer.pipeline_scene and bundler, reading the original common, flux, state and diag sources with the replacement image. Chrome WebGL2 at 640×360 reached step 201 including initialization after 200 advances. Flux, state and diag readbacks were finite. State changed and reset reproduced the initial state float-for-float. Modes 1–5 produced distinct canvas byte sums with zero WebGL errors. Inspected the downstream advancing bore and wide reset view. The temporary harness was removed.
- No full repository suite, long-term simulation stability, exhaustive slider combinations or cross-device tests were run.
