# Mesh SDF baker • Copper and cobalt

## Native viewer

Overlay the single file under `native/` at the matching path in a working shader-skills checkout. From that checkout run `python3 skills/shader-art-coding/scripts/build_viewer.py studies.html`, open studies.html in WebGL2 and select `mesh-sdf-volume`. The similarly named mesh-sdf-baker template is a separate scene.

The original Common and Buffer A still evaluate the oriented 72 × 36 torus mesh with closest-triangle tests and the analytic cutaway. Bake once at frame zero and again on wall or cut changes. Keep the original feedback binding for Shadertoy retention. Image reads Buffer A on iChannel0, a 1024 × 512 RGBA16F linear clamp atlas without mipmaps. Its 8 × 8 tiles hold 128 × 64 × 64 samples. Geometry, reference distances, IDs, naive and refined tracing, and debug modes 1–6 remain available.

The camera uses a longer lens and a three-second arc centered 0.58 radians left of the orbit control. The key swings gently around the light control plus 1.61 radians. Motion reveals the wall through the opening and moves highlights across the static bake. Symmetric differences span roughly one cell on either side, shrinking on thin walls. Mode 2 shows this normal before material texture. Machining follows the tube section. The porcelain wash follows local height, with gilding evaluated against the actual wedge and rounded lip. Studio cards and a 34-step secondary field trace approximate glossy reflection using closest cone clearance and simplified secondary shading. This adds work, as does two-sample AA. Set AA to 1 for a cheaper preview.

## Portable review

Before and after are self-contained mainImage adaptations using the same lens, camera and timing. Before retains the original lighting and materials. Both use the bundled library and no textures. Within 0.052 units of the analytic surface they reconstruct eight grid corners and interpolate in XYZ. Torus nodes use polygon face-plane projections in two angular coordinates. This approximates mesh distances near edges and vertices. The separated subjects allow a node split at x = 0.05. Farther away the analytic field accelerates traversal. There is no persistent atlas, half-float rounding, baked sign channel or interactive diagnostic UI in these reviews.

Pass 1 paired polished bronze with a jade shell. The broad highlights exaggerated voxel steps and the pale stage weakened contact. The final design uses a darker ruled plinth, brushed copper, cobalt slip and a gold section edge. The reflected ring now receives directional shading.

## Checks and limits

From the shared root run `python3 work/skills/render.py pass-mesh-sdf-baker`. Ran this for the first and final versions, including glslangValidator and Chrome WebGL2. Inspected the 960 × 540 stills and six 384 × 216 frames per design. Both final manifests report six distinct frames. Camera and key are periodic, while the library's frame-indexed output dither varies.

A temporary Chrome WebGL2 harness used the viewer's bundling order, the original Common and Buffer A, and the modified Image. Drew the real float atlas and a 960 × 540 image at 1.2 s, then all six diagnostic views at 384 × 216. Rebaked a closed 0.022-unit wall and rendered with naive stepping. Restoring the default bake reproduced the initial PNG byte for byte. The naive thin-wall stress view showed conspicuous breakup near one voxel of thickness. Default error views also showed occasional silhouette differences from the analytic reference. The material pass cannot restore unsampled surfaces. The harness tested shader constants and explicit frame-zero rebakes, not the viewer controls or Shadertoy feedback playback. No full repository test suite or frame-time benchmark was run.
