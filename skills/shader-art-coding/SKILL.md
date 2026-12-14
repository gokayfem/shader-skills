---
name: shader-art-coding
description: >-
  Create, debug, optimize, port and explain procedural GLSL fragment shaders for Shadertoy
  (mainImage) and WebGL2 (GLSL ES 3.00). Use for .frag or .glsl code, SDF raymarching,
  procedural textures, terrain, water, volumetric clouds, generative graphics, lighting and
  multipass feedback. Includes a tested shader library, bundler, checker and offline preview.
  Excludes HLSL, Unity ShaderLab, CSS-only graphics and non-graphics compute tasks.
license: MIT
metadata:
  hermes:
    tags:
      - shader
      - glsl
      - shadertoy
      - procedural-art
      - raymarching
      - sdf
    category: development
---

# Shader Art Coding

Start from the intended image and the target host. For a repair, reproduce the failure with the original
camera and inputs. For an explanation, trace the relevant function and caller. Preserve the user's interface,
including existing uniforms and texture bindings, unless a port requires changing them.

## Workflow

1. **Choose a representation.** For a new visual, identify its subject, framing, material, lighting and motion.
   Look for ready-to-use examples first in [GLSL Studies](https://github.com/gokayfem/glsl-studies). Match a
   preview by subject, then check the source, license, uniforms and dependencies. For offline work, diagnostics
   or a missing match, use [the bundled examples](references/example-selection.md).
2. **Find the working code.** Run `python3 scripts/glsl_tools.py search <words>` and
   `python3 scripts/glsl_tools.py examples <exactName>` from this skill's directory. Read the closest
   implementation and its actual debug branches. Call the library helpers by name.
3. **Review the image.** Save the initial view and inspect the largest visible error. Test shape, contact and
   motion before adding detail. Change its cause, render the same view and challenge the fix with a second
   angle or time. Watch moving edges, reversals and resets. See the [visual review](references/shader-workflow.md#5-refinement-strategy).
   For [cinematic shots](references/cinematic-shots.md), track a contact or highlight across consecutive
   frames. Check the camera, pose and light at the same shutter time before adjusting surface detail.
4. **Measure changes.** For optimization, isolate the costly pass and compare the complete workload at fixed
   size, quality, inputs and camera path. Separate startup from warm runs. Report the renderer, timing source,
   sample count, median and p95 milliseconds. Compare matched crops and motion. Label unmeasured expectations.
   Use the [benchmark procedure](references/frame-budgets.md#compare-two-versions-of-a-shader).

For a focused comparison, look up a function signature in [the showcase catalog](showcases/catalog.json).
Each entry has a baseline and an applied example. Function baselines are new demonstrations. The multipass
and world comparisons are single-pass adaptations. Check the native host for buffer and simulation behavior.
Run `python3 scripts/build_showcases.py` in this skill directory to build an offline comparison viewer.

## Validate and preview

For a single Shadertoy image pass, run these commands from the installed skill folder with paths to your working files.
Keep the editable source separate from the output.

```sh
python3 scripts/glsl_tools.py bundle shader.glsl -o out.glsl
python3 scripts/glsl_tools.py check out.glsl --standalone
python3 scripts/build_viewer.py preview.html --shader out.glsl
```

The scripts use Python 3's standard library. The checker injects the Shadertoy host wrapper. `--standalone`
prevents it from silently adding missing library functions. Without glslangValidator it only lints.
Add `--require-compiler` when compilation is required. Use `--variants` to compile all combinations of
the annotated presets and defaults. Fix errors before delivery.

Open the HTML in a WebGL2 browser. Try `preview.html?paused=1&mode=2` for the normal view if defined.
Use `// @render time=4.0` to choose the initial time. Pair `#define QUALITY 2 // 1 fast | 2 balanced | 3 detailed` with separate
`// @variant QUALITY=1` and `// @variant QUALITY=3` lines to enable a preset selector.
The single-file preview has no external textures or feedback. For the bundled multipass studies run
`python3 scripts/build_viewer.py studies.html` and trace the writer, sampler and first frame after reset.

## Conventions

- **Coordinates:** `vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;`, so one pixel is
  `2.0 / iResolution.y`.
- **Scene contract:** `vec2 map(vec3 p)` returns `vec2(distance, materialId)`. `raymarch`, `calcNormal`,
  `softShadow`, `calcAO` and `sdfThickness` all use it.
- **Debug:** `#define DEBUG_MODE 0` with 0 final, 1 distance field, 2 normals, 3 ids, 4 steps, 5 masks,
  6 lighting terms.
- **Color pipeline:** light in linear and decode picked colors with `srgbToLinear`. Then exposure, then the
  tonemap (`tonemapAgX` by default, per AA sample), then the average, then `linearToSrgb` once, then
  `ditherTPDF`.
- **Distances:** respect the `@exact` / `@bound` / `@approx` tags. If a deformation pushes Lipschitz above 1,
  divide the distance or lower the `stepScale` of `raymarch`.

## Shadertoy and portability checks

- For Shadertoy, omit `#version`, custom uniforms, `gl_FragColor`, `texture2D` and `iGlobalTime`.
  A standalone WebGL2 fragment shader needs its own version, precision, uniforms, output and `main` wrapper.
- No `?:` on structs. Use `vec2(distance, id)` or `if`.
- Write float literals: `2.0 * PI`, `clamp(x, 0.0, 1.0)`.
- Prefer `hash12`, `hash22` or `hash33` on integer cell IDs. The checker rejects sine hashes.
  When porting, compare density and contrast because changing the hash changes individual features.
- Keep `smoothstep` edges increasing. Use `1.0 - smoothstep(lo, hi, x)` for a falling ramp.
- Guard NaN sources: `atan(0, 0)`, `pow` of negatives, `sqrt` of negatives, `normalize(vec3(0))`.
- Keep `dFdx` / `fwidth` out of non-uniform branches and loops, or use an explicit pixel size.

## Reference routing

Read only what the task needs:

| File | Read when |
|---|---|
| `references/subject-routing.md` | starting from a subject ("a jellyfish", "mountains"); maps formal names to subjects |
| `references/library-index.md` | choosing functions: every library function with signature, exactness and uses |
| `references/sdf-library-guide.md` | modeling: exactness tiers, blends, neighbor-checked repetition, deformation limits, WebGL pitfalls |
| `references/rendering-pipeline.md` | lighting rigs, shadows/AO, sky and fog, volumes, tonemapping, AA, performance |
| `references/noise-use-cases.md` | choosing Perlin/value/simplex/cellular noise, fBm/ridged/billow/warp/hybrid recipes, game use cases and primary-source code links |
| `references/procedural-buildings.md` | parcel IDs, building massing, setbacks/roofs, facade filtering, city repetition and game integration |
| `references/terrain-production.md` | terrain representations, designed valleys, slope/altitude materials, tracing limits, chunks and LOD |
| `references/research-studies.md` | optics, null geodesics, streamline engraving, reaction-diffusion, terrain caching and offline playback |
| `references/cinematic-shots.md` | framing motion, testing contact and optics, shutter sampling, GPU pass reuse and WebGL2 playback |
| `references/frame-budgets.md` | diagnosing low FPS, GPU timing, foliage culling, half-resolution shafts, cache invalidation, streaming budgets and adaptive resolution |
| `references/vegetation-habitats.md` | placing tree groves, wet-bank species and understory from shared fields |
| `references/forest-lod-temporal.md` | dual mesh/octahedral-atlas trees, parallax impostors, 2-band projected-error LOD, and motion-compensated shimmer/disocclusion metrics |
| `references/world-rendering.md` | kelp forests, sponges, shipwrecks, tides, foliage detail, room radiosity and full-world source navigation |
| `references/water-quality.md` | high-quality ocean/coastal water, wave derivatives, Fresnel/refraction/absorption, foam, presets and engine-side upgrades |
| `references/material-sampling.md` | breaking up tiled materials while preserving authored trim, layer masks, and relief |
| `references/shader-workflow.md` | planning a complex shader end to end; review checklist |
| `references/composition-and-debugging.md` | the image reads poorly, or something is visually wrong |
| `references/formula-cookbook.md` | multi-step recipes: modular cell lattices, terrain synthesis, organic composition |
| `references/formula-code-couples-sdf.md` | equation-to-code for organic and modular SDF features |
| `references/formula-code-couples-terrain.md` | heightfields, density fields, accumulation, atmosphere |
| `references/formula-code-couples-materials.md` | masks, palettes, lighting terms, polish, motion |

## Delivery

- For Shadertoy, deliver bundled `mainImage(out vec4 fragColor, in vec2 fragCoord)` source. For multipass
  work include each pass, channel bindings, iteration order, filtering, precision and reset behavior.
- Keep art controls near the top. Explain which settings change the look or cost and which features are
  approximations. Identify the source you adapted and any changed coordinates, material IDs or loop limits.
- Report what you inspected, compile status, visual differences and measured tradeoffs. For a repository
  template, annotate important quality and debug variants so the harness compiles and renders them.
