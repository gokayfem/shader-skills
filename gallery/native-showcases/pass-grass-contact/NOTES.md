# Grass contact · Morning track

## Native two-pass study

Only the Image pass changed. Overlay the contents of `native/` at the root of a working shader-skills checkout, preserving paths. From that checkout run

```sh
python3 skills/shader-art-coding/scripts/build_viewer.py build/studies.html
```

Open the generated HTML, select grass-contact and play. Pause and reset for the near view. At 1.75 s the scripted probe crosses z = 9.5 m. Compare modes 2 (normals), 3 (near / far / pressure), 5 (displacement / weight) and 6 (key / fill / AO). The original camera, manual control, wind, sun and LOD controls still apply.

The unmodified common and Buffer A passes retain the seven-second path and original spring solver. Each 1/60 s step reads previous A on channel 0, writes the other 128 × 129 nearest RGBA32F target and swaps. Image reads current A on channel 0. The last row stores origin, step, probe and simulation time. Step zero clears contact and initializes metadata. No new attachments or uniforms.

The Image pass samples contact per root around the probe and wake, retaining the wind frame, flattening, collision collar and shared far-cover field. It visits overlapping 3 × 3 root neighborhoods and rejects distant candidates across the ray. Up to 28 leaves per cell use one to three joined tapered ribbons. The intersection projects onto the component of the bend perpendicular to the width before computing lateral position. This avoids the old skew error on flattened blades. The width coordinate drives the rib and edge lighting independently from leaf color. Height, canopy coverage, sunlight and sphere shadow control the leaf shading. The probe has engraved rings, lathe marks, GGX highlights and an approximate sky and turf reflection.

Four fixed subpixel and aperture rays are averaged after tone mapping. Diagnostics use a single central ray. For a cheaper preview set `samples` to 1 in mainImage. The larger search, density and multiple rays cost more. No timings measured. Extreme bends may reach beyond the bounded search and distant fine leaves can shimmer. The wooded ridges are directional silhouettes. Canopy shadow, metal reflection and scripted spin are approximations. Spin follows the path tangent with an estimated angular speed and freezes in manual mode.

## Texture-free gallery pair

Both GLSL files include their library dependencies and expose mainImage. Use the gallery wrapper or the generated .frag files. From the shared root with playwright-core available run

```sh
python3 work/skills/render.py pass-grass-contact
```

The baseline retains the original sparse ribbons and material model. Both reviews use the same close camera, lower sun, periodic wind and 0.99 m circular path over three seconds. Each point finds its angular age since closest passage. The displacement envelope uses (1 + ωt) exp(−ωt) with ω = 2.5 and pressure decays as exp(−0.85t). Current overlap takes precedence and old history fades out before the next lap. This approximates recovery without texture feedback, velocity packing or window movement. Use the native viewer to evaluate those behaviors. The saved first design in pass1 uses a higher camera, a wider track and smooth copper. The final view moves down to the folded leaves with warm backlighting and engraved bronze.

## Checks performed

- Ran the shared renderer on both designs. The final pair passed standalone glslangValidator checks and Chrome WebGL2 compilation. Inspected both 960 × 540 stills at 1.13 s and six distinct 384 × 216 frames per shader at half-second intervals.
- Built a temporary one-study HTML with build_viewer.py using its real viewer assets, the unchanged common and buffer sources and the modified Image pass. Exercised Chrome WebGL2 through Playwright at 800 × 450. Read target 0 after initialization, 105 additional steps and reset. Peak weight went from 0 to 1 to 0. Metadata at step 105 gave probe (3.2, 9.5) and time 1.75 s. Inspected modes 0, 2, 3, 5 and 6. GL error was zero at each readback. The reset PNG matched the initialization PNG byte for byte.
- No full repository suite, manual teleport sweep or cross-device performance tests. Temporary viewer and test files removed.
