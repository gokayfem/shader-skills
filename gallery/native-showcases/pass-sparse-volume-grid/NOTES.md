# Sparse volume grid · Split light

## Native implementation

Overlay the two files under `native/` at the shader-skills repository root. From that root run

```sh
python3 skills/shader-art-coding/scripts/build_viewer.py build/studies.html
```

Open `build/studies.html?paused=1#sparse-volume-grid` in WebGL2, then press Play. For separate paste-ready passes run `python3 skills/shader-art-coding/scripts/build_sparse_volume.py build/sparse`. The builder substitutes the new Image renderer in the multipass study only. The single-pass template still supplies the density, controls, transport estimators, camera output transform and diagnostics' supporting functions.

1. Run Buffer A at frame zero, 512 × 256 RGBA32F, nearest, clamp to edge. Rebuild on reset. The viewer bakes once. In a feedback host bind previous A to A channel 0 and retain the original size marker check.
2. Bind current A to Image channel 0. The unchanged 65 × 33 × 33 lattice stores density at t = 1.2. Each 4³-cell brick bounds trilinear interpolation using all 125 padded corners. DDA skips empty bricks. Occupied segments now start at the boundary and jitter only the sample position inside each interval. The final interval is clipped. A 0.017 pitch and 32 iterations cover a 0.30 cube's diagonal. The old jitter omitted a prefix of each occupied segment.

Transport 0 uses local ratio tracking, 1 global ratio tracking, 2 midpoint quadrature. Work cap, extinction scale and shaft gain retain their controls. Views 4, 5 and 6 show evaluation cost, optical depth and estimator difference. Cost excludes the separate air-beam integral as in the original. The finer sampling can saturate the cost display. The additional work includes 24 beam strata instead of 8 and noise evaluation in occupied samples. No frame-rate benchmark.

## Design and approximations

The first design uses a cool diffuse cylinder and wet blue tiles. One plume smeared along sightlines. The final version shapes the aperture in a plane normal to the light, uses amber slits against blue fill and varies the scattering source with rising, warped helical coordinates local to each strand. The camera and shutter rock over three seconds. Extinction stays fixed, so moving detail cannot invalidate the cached bounds. The folds are procedural material motion, not a fluid solve. Fill and indirect air light are artistic approximations. Floor highlights use rough reflected-ray lobes, and dust uses six thin world-space layers with approximate view attenuation. Stochastic shadow grain remains visible around bright intersections.

The channel-free review shaders include their library dependencies. Both use the original template's analytic field frozen at 1.2 and analytic brick bounds in place of atlas interpolation and table fetches. Both use the same tighter camera (focal parameter 2.93 versus 1.82) and orbit. The before retains the old marching and lighting. For a repeating gallery loop use iTime modulo 3 and iFrame = floor(60 × iTime). The portable pair wraps frame-dependent noise at 180 frames. Native stochastic noise follows the host frame counter.

## Checks performed

- Ran `python3 work/skills/render.py pass-sparse-volume-grid` from the shared root for the first and final designs. Reviewed the 960 × 540 stills and six 384 × 216 samples at half-second intervals. Each sequence had six distinct frames. The first design is preserved under `pass1/`.
- Standalone glslang checks with variants compiled modes 0, 4, 5 and 6 for before, pass1 and final without warnings or errors.
- Used the modified builder with temporary local symlinks to unchanged pass sources and the original viewer HTML/JS, limiting the gallery to this study. Ran Chrome WebGL2 via Playwright. Checked the native 800 × 450 image at 1.2 seconds and byte-identical PNG after paused Reset. Rendered views 0, 4, 5, 6 and switched through the three transport settings at 480 × 270. Removed temporary test files. No full-gallery regression run, independent feedback-host test or numerical majorant audit.
