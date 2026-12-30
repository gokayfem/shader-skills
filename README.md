# Shader Skills — GLSL & Shadertoy for AI coding agents

[Explore interactive shader studies](https://gokayfem.github.io/shader-skills/) · [Try Volumetric Clouds](https://gokayfem.github.io/shader-skills/volumetric-clouds.html)

[![Checks](https://github.com/gokayfem/shader-skills/actions/workflows/checks.yml/badge.svg)](https://github.com/gokayfem/shader-skills/actions/workflows/checks.yml)
[![Release](https://img.shields.io/github/v/release/gokayfem/shader-skills)](https://github.com/gokayfem/shader-skills/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Shader Skills helps coding agents write, debug and optimize procedural GLSL for Shadertoy and WebGL2. Start with an editable scene, change the lighting or geometry, and bundle it into a single shader. The skill includes **275 distinct GLSL function names across 25 modules**, a dependency bundler and a checker. It works with Claude Code, Codex, Cursor, GitHub Copilot and Gemini CLI.

The full repository includes **43 interactive shader studies** and **two WebGPU worlds**. Use the studies to isolate an effect, then explore how a swimmable kelp forest or a streamed landscape handles visibility, lighting and frame time. [Offline shader viewer](gallery/studies.html) · [WebGPU worlds](worlds/README.md) · [Performance guide](skills/shader-art-coding/references/frame-budgets.md)

```bash
npx skills add gokayfem/shader-skills
```

Choose `shader-art-coding` and your coding agent in the installer. Then ask:

> Create a Shadertoy shader of an alpine valley with snow, a winding river and atmospheric depth.
> Use the shader-art-coding skill, bundle the result into one file, and check it.

[Install options](#install) · [Shader gallery](#shader-gallery) · [Usage](#use) ·
[GLSL library](skills/shader-art-coding/references/library-index.md) ·
[Prompt library](#prompt-library) ·
[Releases](https://github.com/gokayfem/shader-skills/releases) · [Contributing](CONTRIBUTING.md)

## Shader gallery

These 24 animated studies sample the [347 comparisons](#compare-the-shaders). Click a preview for its editable GLSL source. Use **Save GLSL** in the comparison viewer to export a standalone image pass with the library functions included.

| | | |
|---|---|---|
| [![Patinated brass](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/example-patinated-brass.webp)](skills/shader-art-coding/showcases/examples/example-patinated-brass/after.glsl) | [![City at dusk](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/example-procedural-city.webp)](skills/shader-art-coding/showcases/examples/example-procedural-city/after.glsl) | [![Brocade betta](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/example-sdf-2d-poster.webp)](skills/shader-art-coding/showcases/examples/example-sdf-2d-poster/after.glsl) |
| Patinated brass | City at dusk | Brocade betta |
| [![Cloudline forest](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/example-cloudline-forest.webp)](skills/shader-art-coding/showcases/examples/example-cloudline-forest/after.glsl) | [![Comb jelly](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/example-comb-jelly.webp)](skills/shader-art-coding/showcases/examples/example-comb-jelly/after.glsl) | [![Morpho butterfly](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/example-morpho.webp)](skills/shader-art-coding/showcases/examples/example-morpho/after.glsl) |
| Cloudline forest | Comb jelly | Morpho butterfly |
| [![Amber honey](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-012-almostIdentity.webp)](skills/shader-art-coding/showcases/common/fn-012-almostIdentity/after.glsl) | [![Solar prominence](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-053-billowFbm.webp)](skills/shader-art-coding/showcases/noise/fn-053-billowFbm/after.glsl) | [![The Linden Express](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-071-truchetArcs.webp)](skills/shader-art-coding/showcases/pattern/fn-071-truchetArcs/after.glsl) |
| Amber honey · `almostIdentity` | Solar prominence · `billowFbm` | The Linden Express · `truchetArcs` |
| [![Sea arch](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-080-sdPlane.webp)](skills/shader-art-coding/showcases/sdf3d/fn-080-sdPlane/after.glsl) | [![Origami crane](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-108-sdTriangle.webp)](skills/shader-art-coding/showcases/sdf2d/fn-108-sdTriangle/after.glsl) | [![Zipper teeth](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-123-opUnion.webp)](skills/shader-art-coding/showcases/operators/fn-123-opUnion/after.glsl) |
| Sea arch · `sdPlane` | Origami crane · `sdTriangle` | Zipper teeth · `opUnion` |
| [![Poison dart frog](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-126-smin.webp)](skills/shader-art-coding/showcases/operators/fn-126-smin/after.glsl) | [![Nixie clock](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-139-domRepeatId.webp)](skills/shader-art-coding/showcases/domain/fn-139-domRepeatId/after.glsl) | [![Poppy](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-151-domPolarSector.webp)](skills/shader-art-coding/showcases/domain/fn-151-domPolarSector/after.glsl) |
| Poison dart frog · `smin` | Nixie clock · `domRepeatId` | Poppy · `domPolarSector` |
| [![Dew on silk](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-173-thinLensRay.webp)](skills/shader-art-coding/showcases/camera/fn-173-thinLensRay/after.glsl) | [![Fountain pen](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-187-specularGGX.webp)](skills/shader-art-coding/showcases/shading/fn-187-specularGGX/after.glsl) | [![First light on the brook](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-245-phaseIsotropic.webp)](skills/shader-art-coding/showcases/volume/fn-245-phaseIsotropic/after.glsl) |
| Dew on silk · `thinLensRay` | Fountain pen · `specularGGX` | First light on the brook · `phaseIsotropic` |
| [![Aurora](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-255-volumeBoxBounds.webp)](skills/shader-art-coding/showcases/volume/fn-255-volumeBoxBounds/after.glsl) | [![Junk under sail](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-273-atmosphereExtinction.webp)](skills/shader-art-coding/showcases/atmosphere/fn-273-atmosphereExtinction/after.glsl) | [![Lily of the valley](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/fn-289-temporalDepthValid.webp)](skills/shader-art-coding/showcases/temporal/fn-289-temporalDepthValid/after.glsl) |
| Aurora · `volumeBoxBounds` | Junk under sail · `atmosphereExtinction` | Lily of the valley · `temporalDepthValid` |
| [![Reaction diffusion](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/pass-reaction-diffusion.webp)](skills/shader-art-coding/showcases/multipass/pass-reaction-diffusion/after.glsl) | [![Kelp dive](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/world-dive.webp)](skills/shader-art-coding/showcases/world/world-dive/after.glsl) | [![Beckoning cat](https://github.com/gokayfem/shader-skills/releases/download/showcase-previews-v1/example-raymarch-sdf.webp)](skills/shader-art-coding/showcases/examples/example-raymarch-sdf/after.glsl) |
| Reaction diffusion | Kelp dive | Beckoning cat |

## Compare the shaders

Build the [showcase gallery](skills/shader-art-coding/showcases/catalog.json) from the repository root.

```bash
python3 skills/shader-art-coding/scripts/build_showcases.py
```

Open `build/showcases.html` in a WebGL2 browser. Search by subject, module, or function signature. Pause or scrub the animation, switch versions at the same time, and use **Save GLSL** to export a bundled Shadertoy image pass. For `jfaStep2D`, also save Buffer A and bind it to channel 0 on both passes at 256 × 256 with nearest filtering and RGBA32F storage. The viewer runs offline and compiles only the selected shader.

- **Functions** pair a minimal demonstration with a finished application of the same overload. The baseline was created for this comparison.
- **Examples** compare existing single-pass templates with their redesigned versions.
- **Multipass and world scenes** use portable adaptations for side-by-side study. Use the [native studies](gallery/native-showcases/README.md) to explore feedback buffers, simulation and camera controls.

Run `python3 skills/shader-art-coding/scripts/build_showcases.py --check` with `glslangValidator` installed to compile both sides and their annotated variants. Use `python3 skills/shader-art-coding/scripts/glsl_tools.py examples shBasisL1` to locate a function in the editable sources.

## Explore the shader studies

Open [the self-contained shader viewer](gallery/studies.html) from a local checkout, or download the HTML using GitHub’s **Download raw file** button. It runs offline in a WebGL2 browser. Explore the single-pass shaders, multipass simulations, and the opt-in [2:1 balanced mesh terrain (`terrain-lod`)](gallery/studies.html?scene=terrain-lod) study (flat and cube-sphere orbit-to-ground). Pause a frame to compare diagnostic views. Select a fixed resolution for benchmarking or let the viewer target 30 or 60 fps. The live fps readout includes browser scheduling.

Try [Volumetric Clouds](gallery/studies.html?scene=volumetric-clouds&paused=1&quality=2). Switch between **Interactive**, **Balanced** and **Still** at the same time and resolution. Reduce cloud cover to expose the ridges. Choose the opacity view to isolate the marching result. **Save GLSL** exports the selected view, quality and art controls for single-pass scenes. **Save PNG** captures the current frame.

The [research studies guide](skills/shader-art-coding/references/research-studies.md) links the original papers, explains the approximations and gives a second shot to try for each technique.

The full checkout also contains a [swimmable WebGPU dive](worlds/dive/index.html) and a Rust/WebGPU landscape renderer with a browser editor. Open the [worlds guide](worlds/README.md) for launch instructions and subsystem walkthroughs, or [browse all 541 source files and assets](worlds/catalog.md).

## Measure rendering performance

At 800 × 450 on an Apple M4, the procedural alpine valley went from **86.25 to 64.20 ms** per image pass. The new terrain bound skips work above the ridges. The revised clouds went from **16.80 to 11.55 ms** with the Balanced preset. The cloud lighting and background also changed. Each median covers 60 warm draws in Chrome and includes a one-pixel readback. [Method, p95 and reproduction commands](skills/shader-art-coding/references/frame-budgets.md#reproduce-the-gallery-resolution-experiment)

The worlds show how those decisions look in a complete renderer. Trace half-resolution light shafts and distance-based kelp geometry in the dive, or follow cluster rejection and coarse-first streaming in the landscape. [Rendering techniques](skills/shader-art-coding/references/frame-budgets.md) · [Frame pacing at six dive viewpoints](worlds/README.md#desktop-dive-timing)

## Why

Coding agents can misremember formulas or skip visual checks, and WebGL rejects code that desktop GLSL accepts.
Common results are struct ternaries, sine hashes that differ per GPU, SDFs with wrong signs,
double gamma, and fog that ignores the sky. This skill closes those gaps:

- **Tested building blocks instead of recalled ones.** Every SDF is checked on the GPU:
  - the Lipschitz bound (safe to raymarch);
  - exactness, by projecting points onto the surface;
  - inside/outside signs;
  - for curves, agreement with brute-force distance.

  Noise derivatives are checked against finite differences, curl noise for zero divergence, color transforms for
  round trips, and intersectors against their SDFs.
- **A bundler,** so the agent writes `sdRoundCone(...)`, `softShadow(...)`, `tonemapAgX(...)` by name and ships one
  self-contained file.
- **A checker** that catches WebGL1 leftovers, sine hashes, `#version` lines and missing `mainImage`, and compiles
  with glslangValidator.
- **A workflow** with a fixed debug-mode convention, so problems are inspected as fields rather than guessed at.
- **Routing** from subjects ("a jellyfish", "snowy mountains") to techniques, templates and formulas.

## Install

**Claude Code** (plugin marketplace):

```bash
claude plugin marketplace add gokayfem/shader-skills
```

```bash
claude plugin install shader-skills@shader-skills
```

For a manual Claude Code installation, copy `skills/shader-art-coding` into `~/.claude/skills/` after cloning the repository (see below).

**Codex, Cursor, Gemini CLI, GitHub Copilot and other supported agents** (via [skills](https://github.com/vercel-labs/skills)):

```bash
npx skills add gokayfem/shader-skills
```

The installer requires Node.js 22.20 or later and installs into the current project by default; add `-g` for a
global installation. See the [skills CLI documentation](https://github.com/vercel-labs/skills) for supported agents.

**Manual installation:** clone the repository first, then copy the skill into your agent's skill directory.

```bash
git clone https://github.com/gokayfem/shader-skills.git
cd shader-skills
```

- **Codex:** copy `skills/shader-art-coding` to `~/.agents/skills/`.
- **Cursor:** copy it to `~/.cursor/skills/`, plus the rule in `adapters/cursor/`.
- **Copilot:** `gh skill install gokayfem/shader-skills shader-art-coding`, plus `adapters/copilot/`.
- **Gemini CLI:** `gemini extensions install https://github.com/gokayfem/shader-skills`.
- **Hermes:** copy it to `~/.hermes/skills/`.

**claude.ai:** download `shader-art-coding-v3.0.0.zip` from the [v3.0.0 release](https://github.com/gokayfem/shader-skills/releases/tag/v3.0.0) and upload it under Settings > Capabilities > Skills. The ZIP also works as a portable skill folder for manual installation.

**ChatGPT, Gemini Gems and other chat tools:** see [`adapters/`](adapters/).

## Use

The skill looks for ready-to-use shaders in [GLSL Studies](https://github.com/gokayfem/glsl-studies) first. Browse the previews by subject and open one to read its shader. The [bundled example guide](skills/shader-art-coding/references/example-selection.md) covers local templates and visual checks.

### Prompt library

Choose the prompt that matches the problem. Paste its block with your source or reference and replace the first line. The video prompt has a short form at the top.

| Goal | Example request |
|---|---|
| [Create, repair or explain](prompts/shader-task.md) | Build a brass escapement. Show how the pallet releases one tooth at a time. |
| [Direct a cinematic shot](prompt.md) | Follow a moth lifting off a wet fern. Check wing clearance and leaf recoil, then measure the WebGL2 playback cost. |
| [Improve visual quality](prompts/visual-review.md) | The lily looks pasted onto the pond. Check stem contact, depth and reflections as the camera moves. |
| [Optimize performance](prompts/optimize-shader.md) | Reduce the cost of my cloud pass at 1080p. Preserve the silver lining and measure a turn toward the sun. |
| [Recreate a video](prompts/video-to-shader-prompt.md) | Match the pour, first contact and settling in this clip as a single Shadertoy pass. |

If the scene needs both polish and speed, save a reference render after the visual review. Use that same shot and motion when you measure the optimized version.

### Try a template

Ask naturally: *"Make a Shadertoy shader of a glass jellyfish drifting through god rays"*, or *"why does my
raymarcher have holes?"* The skill routes the request, then the agent finds blocks, writes the shader, bundles it
and checks it. From a cloned repository, try the included still-life template:

```bash
python3 skills/shader-art-coding/scripts/glsl_tools.py search petal leaf
python3 skills/shader-art-coding/scripts/glsl_tools.py bundle skills/shader-art-coding/templates/raymarch-sdf.glsl -o /tmp/shader-skills-example.glsl
python3 skills/shader-art-coding/scripts/glsl_tools.py check /tmp/shader-skills-example.glsl --standalone
python3 skills/shader-art-coding/scripts/build_viewer.py /tmp/shader-preview.html --shader /tmp/shader-skills-example.glsl
```

Open `/tmp/shader-preview.html` locally. Replace the template path with your own `mainImage` shader to preview it. The single-shader viewer bundles library dependencies and runs offline without external textures or feedback. For the packaged multipass examples use [the full viewer](gallery/studies.html).

- `examples fresnelDielectric` lists direct example calls by source line and shows the coastal-water shader’s debug modes, including mode 5 for Fresnel.
- `search` ranks functions by name, summary and `@use` tags.
- `bundle` resolves dependencies transitively and emits them in declaration order.
- `check` resolves library dependencies while developing. Use `--standalone` on the final file to catch missing helpers. Use `--variants` to check every combination of annotated quality and debug settings. Add `--require-compiler` to fail when `glslangValidator` is unavailable (`brew install glslang` or `apt install glslang-tools`).

The command-line tools need Python 3 and use only its standard library. Generated shaders target
**Shadertoy / WebGL2 / GLSL ES 3.00**; HLSL and Unity ShaderLab are outside this skill's scope.

The [frame budget guide](skills/shader-art-coding/references/frame-budgets.md) includes a runnable resolution experiment and examples of timing, culling and cache invalidation.

## What's in the library

| Module | Highlights |
|---|---|
| `common` | Rotation, remapping and curve helpers |
| `relativity` | Schwarzschild light-path integration for the lensed accretion disk |
| `hash` | PCG integer hashes (`pcg3d`, `pcg4d`): bit-exact across GPUs, no sine; safe integer-input float wrappers |
| `noise` | value, gradient and 2D simplex noise with analytic derivatives, fBm, eroded/ridged/billow fBm, two-level domain warp, hybrid terrain height, curl noise, Voronoi (F1/F2, borders, smooth), interleaved-gradient and R2 dithering |
| `pattern` | box-filtered checker, grid and stripes (alias-free with no supersampling), hex grid with edge distance, Truchet |
| `sdf3d` | 22 primitives including exact capped cone, round cone, cut and hollow spheres, death star, hex prism, link, gyroid, 3D Bézier tube |
| `sdf2d` | 20 primitives including vesica, moon, heart, star, regular polygon, rounded box with per-corner radii, quadratic Bézier |
| `operators` | smooth min/max/subtract (quadratic and C2 cubic), smooth union with material blend weight, chamfer, stairs, engrave, round, onion, extrude, revolve, exact elongate |
| `domain` | repetition (infinite, limited, mirrored), polar sectors, folds, twist and bend with their Lipschitz corrections |
| `architecture` | stable parcel-based building dimensions/roof IDs, box-filtered facade windows that converge to opening area |
| `raymarch` | sphere tracing with distance-relative hit threshold, tetrahedral normals, improved soft shadows, AO, thickness; WebGL-safe loops |
| `shading` | GGX + height-correlated Smith + Schlick, metallic-roughness `shadePBR`, environment BRDF approximation, wrap diffuse, translucency, rim |
| `water` | finite-depth dispersion, analytic wave height/slope/curvature, exact dielectric Fresnel including TIR, RGB Beer-Lambert attenuation |
| `color` / `tonemap` | exact sRGB curves, Oklab / OkLCh mixing, blackbody colors; AgX (default), AgX punchy, Khronos PBR Neutral, ACES fitted, Reinhard |
| `volume` / `atmosphere` | HG, dual-lobe, Rayleigh and Cornette-Shanks phase, energy-conserving `volumeStep`, Beer-Powder, analytic height fog; physically based single-scattering sky, sun disk with limb darkening |
| `camera` / `splat` / `intersect` / `post` / `debug` | look-at, thin-lens DOF, ortho; anisotropic 3D Gaussian EWA projection & footprint compensation; analytic sphere/box/plane hits; AA helpers, R2 supersampling offsets, cos⁴ vignette, grain, TPDF dither; distance, normal, id and heat debug views |

The full catalog with signatures, exactness and uses is
[`references/library-index.md`](skills/shader-art-coding/references/library-index.md).

## Noise: from a first field to a game use case

The [noise learning guide](skills/shader-art-coding/references/noise-use-cases.md) covers all ten entries in the
Noise Learning Progression reference: what each means, where its code lives, when to use it, tuning, and links to
author-maintained external implementations. It includes eleven compile-checked recipes and two complete shaders.

| Technique | Call the library | Use it for |
|---|---|---|
| Perlin-style gradient | `gradientNoise`, `gradientNoiseD` | Broad hills, weather masks, surface normals |
| Voronoi | `voronoiBorder`, `smoothVoronoi` | Rock plates, constant-width cracks, cell walls |
| Simplex | `simplexNoise`, `simplexNoiseD` | Ripples, rotating-gradient flow, churning lava |
| Fractal / fBm | `fbm`, `fbmLod`, `fbmVolumeLod`, `erodedFbm` | Multiscale terrain, clouds, slope-damped detail |
| Domain warp | `warpedFbm` | Marble, agate, distorted terrain and cloud bands |
| Value | `valueNoise`, `valueNoiseD` | Cheap smooth masks; quantize inputs for retro blocks |
| Cellular / Worley | `voronoi` F1/F2 and cell IDs | Biome regions, foam, per-stone variation |
| Ridged | `ridgedFbm` | Mountain crests, canyons, rocky veins |
| Billow | `billowFbm` | Puffy smoke, cumulus lobes, rounded terrain |
| Hybrid | `hybridTerrainHeight` | Bounded heightmaps combining warped hills, ridges and cells |

These functions are in [`noise.glsl`](skills/shader-art-coding/glsl/noise.glsl). Voronoi and Worley refer to the
same cellular family here; fBm and domain warping compose base fields. Simplex performance depends on implementation
and target hardware. The guide distinguishes smooth value noise from blocky hashes and designed river masks from
hydrological simulation.

Explore the editable noise studies in [`noise-progression.glsl`](skills/shader-art-coding/templates/noise-progression.glsl) and
[`noise-terrain-map.glsl`](skills/shader-art-coding/templates/noise-terrain-map.glsl).

## Procedural buildings, terrain and water

Three complete, texture-free starting points cover construction, landscape and shallow-water optics. Each has
art controls, inspectable debug modes, a standalone Shadertoy bundle and a rendered preview.

- **[Procedural buildings](skills/shader-art-coding/references/procedural-buildings.md):** massing hierarchy,
  deterministic parcels, neighbor-safe repetition, facade filtering, geometry versus material detail, and mesh/engine integration.
- **[Terrain production](skills/shader-art-coding/references/terrain-production.md):** heightfields versus density,
  silhouette/detail separation, primary-trace refinement, biome masks, chunk coordinates, seams and LOD.
- **[Water quality](skills/shader-art-coding/references/water-quality.md):** shallow coast versus open ocean,
  reflection/refraction paths, finite-depth waves, filtering, quality presets, and the extra renderer/simulation
  systems needed for film or production water. The existing [open-ocean shader](gallery/ocean.glsl) remains available.

The coastal example uses `QUALITY` 1/2/3 for sky reflection, reflected-land rays, and a four-sample still preset
with more waves/steps. It is a single-pass visual study: foam, in-scattering and caustics include artistic
approximations; it does not simulate breaking surf or FFT ocean spectra. The guides identify implemented features
and limits rather than promising a universal “highest quality” or frame rate.

Sources are in [`templates/`](skills/shader-art-coding/templates/). Bundle with `glsl_tools.py bundle` as above.
All three water presets and every annotated diagnostic view are compiled and rendered by the harness.

## Verification

| Check | Where | What it proves |
|---|---|---|
| Lint + drift | `glsl_tools.py check` | docs and tags on every function, module order, no WebGL1 or sine-hash patterns, reference snippets identical to the library |
| glslang compile | CI (`checks.yml`) | library modules, complete reference units, templates, annotated variants and assembled multipass stages compile as GLSL ES 3.00 |
| WebGL2 compile | `tests/` harness | 294 shader units compile under ANGLE, including assembled feedback and temporal passes |
| GPU property tests | `tests/properties.py` | 133 tests × 16,384 samples covering volume integration, terrain bounds, Lipschitz, exactness, signs, brute-force curve distance, derivatives, divergence, ranges, round trips, facade filtering, water dispersion/Fresnel/attenuation, Gaussian covariance/footprint/near-plane invariants |
| Renders | harness + gallery | 30 templates and 59 quality/debug variants checked for non-finite values with float readback and for black frames |
| Bundler regressions | `tests/test_bundler.py` | macro continuations, conditional presets, standalone dependencies and compiler error attribution |
| Skill effect | `evals/` (`claude plugin eval`, paid, manual) | output-rule adherence with the skill vs without it on 9 shader tasks, plus no false triggers on 3 near-miss tasks; see [evals/README.md](evals/README.md) |

Run it locally: `python3 tests/build_harness.py && python3 tests/serve.py`, then open
`http://127.0.0.1:8765/build/harness.html`. Headless: `python3 tests/run_webgl.py` (needs Playwright).

To measure a shader change, run `python3 tests/run_webgl.py --benchmark --size 320x180` on both revisions with
the same browser, renderer and resolution. Each beauty shader gets one warm-up draw and seven timed draws at
the same animation time. The JSON records all seven samples and their median in milliseconds, including pixel readback.

## Conventions

- `#define DEBUG_MODE 0`: 0 final, 1 distance field, 2 normals, 3 ids, 4 steps, 5 masks, 6 lighting terms.
- Scene contract `vec2 map(vec3 p)` returns `vec2(distance, materialId)`.
- Color pipeline:
  1. Light in linear color.
  2. Apply exposure.
  3. Tonemap each AA sample.
  4. Average the samples.
  5. Encode once with `linearToSrgb`.
  6. Dither.

## Repository

```text
skills/shader-art-coding/   the skill: SKILL.md, glsl/ library, templates/, references/, scripts/glsl_tools.py
tests/                      WebGL2 harness, GPU property tests, gallery builder, headless runner
evals/                      plugin eval suite: with vs without the skill
gallery/                    offline viewer, rendered previews and paste-ready shader bundles
worlds/                     WebGPU dive, landscape engine, launch instructions and source catalog
adapters/                   prompts for tools without skill support
.claude-plugin/             Claude Code plugin + marketplace manifests
```

See [CONTRIBUTING.md](CONTRIBUTING.md) to report a bug, suggest a shader technique or contribute a fix.
[AGENTS.md](AGENTS.md) defines the checks every library change must pass.
Release history and downloads are in the [changelog](CHANGELOG.md) and
[GitHub Releases](https://github.com/gokayfem/shader-skills/releases).

## Credits and license

The GLSL library is released under the [MIT license](LICENSE). Its technique sources include Inigo Quilez, hg_sdf, Jarzynski and Olano, Hillaire, AgX, Khronos PBR Neutral, and Oklab. [Full credits and sources](CREDITS.md)

Thanks to **SamG-Coder** for SmartImposter’s forest and ground rendering work and KingdomComeGlueMapper’s material and vegetation studies. **Morten S. Mikkelsen** published the hex-tiling technique behind the stochastic grain study. [Material and vegetation credits](CREDITS.md#material-and-vegetation-studies)

The bundled WebGPU worlds retain their original MIT notices for [Dive by Maksymilian Dendura](worlds/dive/LICENSE) and [Landscape engine by SamG-Coder](worlds/landscape-engine/LICENSE).

## Citation

If you use this repository in your work, please cite it using the BibTeX below or the [citation metadata](CITATION.cff). Please also cite any third-party work you use.

Repository maintained by [Gökay Aydoğan](https://www.researchgate.net/profile/Goekay-Aydogan-2) at [fal.ai](https://fal.ai) ([ORCID](https://orcid.org/0000-0002-2343-9433) · [gokay@fal.ai](mailto:gokay@fal.ai)).

<details>
<summary>📚 <i>BibTeX</i></summary>

```bibtex
@misc{aydogan2026shaderskills,
  author       = {Gökay Aydoğan},
  title        = {{Shader Skills — GLSL \& Shadertoy for AI coding agents}},
  year         = {2026},
  howpublished = {\url{https://github.com/gokayfem/shader-skills}},
  note         = {GitHub repository, fal.ai},
  url          = {https://github.com/gokayfem/shader-skills}
}
```

</details>
