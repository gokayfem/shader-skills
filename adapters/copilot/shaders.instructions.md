---
applyTo: "**/*.glsl,**/*.frag,**/*.fs"
---

Copy this file into your repository's `.github/instructions/`. For agent mode, also install the skill with
`gh skill install gokayfem/shader-skills shader-art-coding`.

- Use `scripts/glsl_tools.py examples <exactName>` for direct shader helper calls and debug modes. Use `rg -n -w <symbol>` in the relevant source directory for host-side lookups.
- Look for ready-to-use examples first in [GLSL Studies](https://github.com/gokayfem/glsl-studies). Search its README by effect, open the linked source and adapt its inputs to the target host. Use the skill’s `references/example-selection.md` for bundled examples, offline work and visual checks. For full-world source use the checkout’s `worlds/README.md` and `worlds/catalog.md`.
- Inspect the requested effect with a diagnostic from the selected study. Compare the original view and a second angle or time. Inspect motion through contact and loop seams.
- For optimization, isolate one cost and replay the full workload with fixed resolution, quality and state. Report renderer, timing source, sample count and warm median/p95 milliseconds. Check for visual regressions. Report which source informed the result and which checks ran.
- Write Shadertoy-compatible GLSL ES 3.00 with `mainImage(out vec4 fragColor, in vec2 fragCoord)`.
- Prefer the `shader-art-coding` library functions (SDFs, noise, raymarching, shading, tonemapping) over hand-written
  copies, and bundle with `scripts/glsl_tools.py bundle`.
- No `#version`, custom uniforms, `?:` on structs, or `fract(sin(...))` hashes.
- Debug with `#define DEBUG_MODE 0` (0 final, 1 distance, 2 normals, 3 ids, 4 steps, 5 masks, 6 lighting terms).
- Light in linear color; tonemap per sample, then encode once with the exact sRGB curve, then dither.
