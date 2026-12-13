# Duct smoke

## Native study

Only `native/skills/shader-art-coding/multipass/duct-smoke/image.glsl` changes. Overlay that file at its corresponding path in a working copy of shader-skills. From that repo root run

```sh
python3 skills/shader-art-coding/scripts/build_viewer.py build/studies.html
```

Open the HTML in WebGL2 with floating point color buffers, select duct-smoke and let the simulation advance. Reset starts with a small inlet puff. Modes 2, 3 and 5 retain the density slice, velocity arrows and four pressure/divergence panels.

The original host bakes the mask hierarchy, advects MAC velocity then dye, forms the divergence RHS, performs four multigrid V-cycles or 28 damped Jacobi iterations, projects velocity and packs diagnostics. The display reads dye, projected velocity, diagnostics and mask on channels 0 through 3 respectively. Targets stay RGBA32F with nearest filtering. The display renormalizes bilinear dye weights over non-solid cells. Reset clears both histories, pressure and working targets, then executes the seed step. Geometry, solver, controls and debug code are unchanged.

The camera traces up to nine glass crossings using signed distances to the original rounded shell and hardware. Snell refraction, internal reflection, absorption by path length and Fresnel-weighted studio cards replace the original two surface overlays. Air segments integrate extinction and dual-lobe HG scattering with up to 92 samples and six coarse shadow samples. The real transported dye bounds the smoke. A curved coordinate measured along the elbow compresses around the vane. The tracer and multiscale noise fold thin density sheets through depth. The native detail phase advances with solver steps and nominal inlet speed. Only the underlying 2D transport is simulated. Studio reflections, the rough bench reflection, the warm/cool lighting distribution and machined recesses are shading approximations. The finite ray budget can leave fine bright edges at grazing angles. Four rotated subpixel rays per pixel increase cost. No frame-rate claim.

## Portable gallery

Both self-contained mainImage files use the same camera and an analytic three-second loop. Supply iResolution and iTime. No texture inputs. The proxy maps arc length and lateral position to a pulsing inlet profile, narrows the stream at the vane, then adds a shearing wake and a rotating pocket. It approximates developed flow and cannot reproduce a solver reset or the exact evolving velocity field. The original review uses the original display march with fixed jitter. The final review uses the new renderer with periodic detail. Library functions including sdSegment, cameraRay, valueNoise, phaseDualHG, volumeStep and tonemapAgX are bundled from shader-skills.

The first study in pass1 pairs brass hardware with a pale sweep. It retains a faint bench boundary from measuring floor distance relative to the ray box. The final uses the camera origin for unobstructed rays, a dark optical bench, brushed steel collars, a copper vane and split blue and amber light. It also refines the wake, sheet thickness and edge sampling.

## Checks performed

- Ran `python3 work/skills/render.py pass-duct-smoke` from the shared root for the initial and refined versions. glslangValidator and Chrome WebGL2 passed. Inspected the 960×540 stills and six 384×216 frames at half-second intervals for both versions. Each final shader produced six distinct frames.
- Compared 384×216 JPEG captures at 0 and 3 seconds. Before matched exactly. After had mean absolute RGB differences below 0.007 per channel on an 8-bit scale.
- Built a temporary duct-only HTML with the repository viewer builder, original viewer JS and all original simulation passes. Tested the original through frame 21 and the replacement through frame 241 at 480×270, default 128 grid and multigrid. Advanced the actual stepDuct loop in batches with 1/60 second host clock increments. Viewed modes 0, 2, 3 and 5. The reset PNG matched the initial seed byte for byte. Also exercised the grid switch to 256, Jacobi, zero baffle and camera orbit 5.68 through frame 2. All captures reported zero WebGL errors.
- No full-gallery regression suite, long Jacobi run, other browser or performance benchmark. Temporary harness files removed.
