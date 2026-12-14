# AGENTS.md

Use this guide when developing the repository. For installation and usage, see the [README](README.md).
Keep guidance needed at runtime inside `skills/shader-art-coding/`. Route new references from its
[entry point](skills/shader-art-coding/SKILL.md) so an installed copy works without the repository.

## Layout

```text
skills/shader-art-coding/      the skill (this is what gets installed)
  SKILL.md                     entry point: workflow, conventions, hard rules, reference routing
  glsl/                        building-block library, one module per file (see MODULE_ORDER in glsl_tools.py)
  multipass/                   feedback, cached terrain, transport, fluids and custom renderers
  viewer/                      reusable standalone WebGL2 viewer host
  templates/                   complete shaders written against the library (rendered in gallery/)
  references/                  guides and formula-code couples; library-index.md is generated
  scripts/glsl_tools.py        search | examples | bundle | check | index  (stdlib Python only)
tests/                         GPU property tests and the WebGL2 harness
evals/                         `claude plugin eval` suite: skill vs no skill (paid to run; see evals/README.md)
gallery/                       rendered PNGs and paste-ready bundled shaders for each template (generated)
adapters/                      copy-in prompts for tools without skill support
.claude-plugin/                Claude Code plugin + marketplace manifests
```

## Commands

```bash
python3 skills/shader-art-coding/scripts/glsl_tools.py check          # lint + drift + glslang compile (if installed)
python3 skills/shader-art-coding/scripts/glsl_tools.py index          # regenerate references/library-index.md
python3 tests/build_gallery.py                                         # regenerate gallery/*.glsl bundles
python3 tests/build_harness.py && python3 tests/serve.py               # WebGL2 checks: open /build/harness.html
python3 tests/build_harness.py --save-gallery                          # same, and rewrite gallery/*.png
python3 tests/run_webgl.py                                             # headless WebGL2 checks (needs playwright)
python3 tests/run_webgl.py --template volumetric-clouds --save-gallery --size 960x540
python3 skills/shader-art-coding/scripts/build_viewer.py build/preview.html --shader gallery/terrain.glsl
python3 tests/check_viewer.py                                          # offline controls, 2-pass rendering and simulation
python3 tests/compare_alpine_cache.py                                  # multi-camera timings and image comparisons
python3 tests/check_evals.py                                           # validate evals/ without running it (free)
```

The harness's `--benchmark` mode measures seven warm draws with full-frame readback. Label these
numbers as synchronized wall time. Capture GPU timings separately when the host supports them.

The optional sparse fog check discovers a neighboring `glsl-studies` checkout. Its current `volumes/41`
uses a different density field. To reproduce the original comparison, save the
[matching reference at f5b4565](https://github.com/gokayfem/glsl-studies/blob/f5b4565f28d4464583fc924aaea17ae5054dfd87/volumes/lib/41_sparse_fog_sun_shaft.glsl)
outside this checkout and run `python3 tests/test_sparse_volume_transport.py --reference /path/to/41_sparse_fog_sun_shaft.glsl`.
Report the reference revision with the result.

## Rules for library code (`glsl/`)

- GLSL ES 3.00, Shadertoy-compatible, original implementations. Credit the technique's source in `@see` and in
  CREDITS.md; never paste third-party shader code (Shadertoy's default license is CC BY-NC-SA).
- Every function has a `///` doc comment: one-line summary, `@use` with concrete subjects, and for SDFs one of
  `@exact`, `@bound` or `@approx`. `check` enforces this.
- A module may only call modules listed before it in `MODULE_ORDER`.
- Every new SDF gets a property test in `tests/properties.py` with inside and outside points. The harness checks the
  Lipschitz bound, exactness by surface projection, and signs on the GPU. A new non-SDF helper gets a property test
  when it has a checkable invariant (range, round trip, derivative, divergence).
- References may show library functions only verbatim. `check` fails on drift, so rename deliberate variants.
- After changing `glsl/`, regenerate the index and the gallery bundles. After changing templates, re-render the
  gallery PNGs with the harness and look at them.

## Reviewing moving shots and GPU changes

- Start with the target host. Preserve its uniforms, channels, art controls and reset semantics. Keep a
  single image pass self-contained. For each additional pass, document what it reads, what it writes,
  the target size and format, the update order and the first valid frame. Keep optional compute work
  in a compatible host.
- For visual changes, capture the weakest frame and the frames around it. Check the silhouette, support
  and contact in depth or ID views. Follow one fixed mark on each moving surface. Check a second camera
  angle and play the action at normal speed. The [shot guide](skills/shader-art-coding/references/cinematic-shots.md)
  covers release, reflection, shutter sampling and reuse across passes.
- For speed changes, keep resolution, exposure, samples, camera and state history fixed. Warm both
  versions and alternate runs. Use [paired measurements](skills/shader-art-coding/references/frame-budgets.md#compare-two-versions-of-a-shader).
  Separate GPU time, CPU submission, synchronization and end-to-end time. Include the worst visible
  difference. Report quality reductions as optional presets.
- Record the actual renderer string. If a numerical test fails, retain its input, failing channel and
  tolerance. Reproduce on another backend when possible. Report each result separately and investigate
  the discrepancy before considering any change to the test.

## Definition of done

`glsl_tools.py check` passes. The WebGL2 harness reports all units compiled, all property tests passing and all
renders passing. `library-index.md` and `gallery/*.glsl` are regenerated, and any changed template renders look
right.
