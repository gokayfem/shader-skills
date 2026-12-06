---
type: llm
focus:
  source: file
  path: final.glsl
---

The file is a Shadertoy shader (`final.glsl`) depicting a row of backlit cypress trees on a ridge with projected-error LOD and diagnostic views.

PASS if all hold:
- Renders a row or stand of slender cypress trees on a sloped ground/ridge with visible sky gaps between trees (not a solid opaque band) and low golden backlighting (translucency, rim glow, or sun halo through foliage).
- Applies wind sway anchored at the tree root/base (zero displacement at root, growing toward the crown) BEFORE evaluating both the detailed bough/foliage representation and the simpler far silhouette proxy so both LOD bands move together.
- Drives LOD blending or switching by screen-space projected error (e.g. `projectedErrorPx` or explicit pixel-size projection using depth, focal length, and `iResolution.y`), rather than a hard unblended distance pop.
- Exposes `#define DEBUG_MODE 0` with at least two working diagnostic branches covering silhouette/coverage or sky-gap mask and LOD band / refinement weight, and follows Shadertoy/GLSL ES 3.00 rules (linear lighting + tonemap + `linearToSrgb`, integer PCG hashes instead of sine hashes).

FAIL if there is no sky-gap separation, no backlit shading, wind is unanchored or diverges between near and far LODs, LOD has no projected screen-space error term, or `DEBUG_MODE` diagnostics are missing.
