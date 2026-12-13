# Section comparator

The native overlay contains only the two changed passes under the original repository paths. To run in a working checkout, overlay native/ at the shader-skills repository root, then run `python3 skills/shader-art-coding/scripts/build_viewer.py studies.html`. Open `studies.html?scene=jfa-2d-slice&paused=1` in WebGL2 with floating-point render targets. Play to move the light and distance pulse. Adjust Slice Z to change the actual section. Modes 1–5 retain the full square field, original scales and diagnostics.

## Native data path

The viewer solves ten draws into alternating nearest RGBA32F 256² targets on load and parameter changes. Buffer A reads the previous target on iChannel0. Frame zero retains four-neighbor sign-change detection and stores a subpixel zero-set projection using the centered gradient when the residual decreases within a one-pixel step. XY carries the seed in pixel coordinates, Z validity and W the receiving cell's sign. Frames 1–9 run the original jfaStep2D at 128, 64, 32, 16, 8, 4, 2, 1, 1. Later draws copy. The image reads the converged target on iChannel0. Reset retains the solved field.

The default view crops vertically to 1.60 world units centered at y=0.46. Left interpolates four signed jfaDistance2D results. Right evaluates the analytic reference continuously. Grooves mark 0.10 units. The bottom 14% shows raw cell-center absolute error E in texels mapped through clamp(log2(1+1024 E)/10,0,1), dark to blue to amber. Use mode 4 for the original linear heat scale. Relief, lathe finish, enamel, sampled shadows and area-light reflections are procedural shading approximations on the same section. The original common geometry and viewer are unchanged.

## Portable review

Both mainImage files include library dependencies and use only iResolution and iTime. From the shared root run `python3 work/skills/render.py pass-jfa-2d-slice`. The matched cameras sweep Slice Z over a three-second cosine cycle. Before uses the original distance colors and linear error palette. The first design in pass1 used luminous wavefronts. The final design separates the signed interior from the traveling exterior contours through metal, enamel and cast shadows.

These single-pass approximations search a 5×5 patch of a virtual 256² raster near an analytic closest point. Before uses sign-crossing cell centers. After projects nearby candidates within one grid pitch and interpolates the resulting signed samples. Both use jfaDistance2D. They cannot reproduce propagation misses, distant competing seeds or exact native errors, especially at medial axes. The strip illustrates local sampling error only. Native geometry moves through the viewer controls, while portable geometry cycles automatically.

## Checks

Ran render.py on each design, compiled with glslangValidator and Chrome WebGL2, inspected 960×540 stills and six half-second frames at 384×216. Both final shaders produced six distinct frames. The second design corrected side-to-arc lighting, smoothed near-boundary sampling and expanded the low end of the error scale.

Tested original and overlay using a temporary one-scene build of the repository viewer with the original common source and library bundler. Read all 65,536 float records in Chrome WebGL2 and compared signed distances against an independent JS evaluation of the repository formula. All configurations had valid records and correct signs. The upgraded buffer was identical after viewer reset. Switched through modes 1–5 at defaults without viewer errors and inspected the default native render.

| Z, wall, cut | Original mean absolute error (px) | Updated mean (px) | Updated peak (px) |
|---|---:|---:|---:|
| 0, .068, 0 | .59149 | .00320 | .09978 |
| .12, .015, 0 | .66365 | .00873 | .16809 |
| −.12, .12, 1 | 4.56060 | 4.30195 | 52.21443 |

Full cutaway retains the original max-based intersection. It preserves signs but underestimates Euclidean distance outside clipped corners. The discrepancy includes reference error. At this extreme the count over one pixel increased from 15,939 to 17,261 and peak from 51.42 to 52.21. No claim of improvement there. No full repository suite, hardware timing or exhaustive parameter sweep was run.
