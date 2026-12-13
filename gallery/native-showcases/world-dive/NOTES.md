# Abyssal Garden · Under the disc

An upward tracking shot in the shaft-lit kelp basin of shader-skills/worlds/dive. The native patch and portable review pair are separate implementations.

## Native WebGPU patch

Overlay native/ at the shader-skills repository root. With the project's dependencies available, run `npm run build:readable` in worlds/dive/source, open ../index.html in WebGPU-capable Chrome and enter the first viewpoint. Follow a manta through the kelp.

* worlds/dive/source/src/world.js — meshManta uses 112 span intervals, 32 chord samples, closed tips, a thinner trailing section, paired orbital bulges, tapered feeding lobes and a 40-segment tail. Appendages intersect the body.
* worlds/dive/source/src/shaders.js — W_ANIM retains the orbital paths. Eight midpoint samples integrate a unit tangent down each outer wing. Phase travels outward and aft, shortening the projected span on strong strokes. One-sided differences and the Jacobian cofactor transform rest normals. The central disc stays rigid while the tail undulates. The formerly constant manta lt varying carries rest normal Y to keep countershading attached during banks. Five curved gills per side use a footprint-filtered periodic mask. Detail samples supply spots and shoulder patches. Thin fins transmit shadowed light through the existing caustics, attenuation and fog pipeline.
* W_LEAF adds near-field edge displacement, filtered folds, rib thickness and edge transmission. Static shadows still approximate moving fronds. No changes to bindings, pass order, quality controls or camera.

Tested with installed Playwright Core and Chrome WebGPU with --enable-unsafe-webgpu. A temporary readable host inserted the six scripts in build.mjs order into template.html inside an async wrapper, substituting the two patched sources. Low rendered the start view. High rendered a close underside view at time zero with a temporary camera override from (-11.8, -34, 3) toward (-13, -28, 4.8). No GPU errors were reported. The override is absent from the patch. No package installation, minified build, Medium/mobile testing, full flight, performance measurements or repository-wide tests. The added vertex and leaf shading costs are unmeasured.

## Portable WebGL2 review

before.glsl and after.glsl are self-contained single-view approximations with bundled MIT shader-skills helpers. Use the highp Shadertoy mainImage wrapper with iResolution and iTime, no channels. The .frag files include the wrapper. Use 16:9 and repeat 0 to 3 seconds. Only the review shots impose this timing.

* Before adapts the original meshManta chord profiles, span-power beat, lobes, striped gills and iridescent blue underside. Smooth overlapping rows approximate the original instanced leaves.
* After approximates the integrated arc with a cubic compression inverse and reconstructs relief from the chord and span slopes. DEBUG_MODE 2 shows disc normals. The material adds recessed gills, eyes, mottling, caustic filaments and thin margins. Blades gain folds, ribs and distance filtering. School headings oscillate with the current.
* Both replace W_WATER, W_SURF and the depth-integrated W_RAYS with projected moving noise and angular shafts. Ordered stems substitute for W_LEAF instances. W_ANIM fish and W_SPR bubbles and snow use projected shapes. No free camera, terrain, volumetric integration or sampled shadows. Library calls include rot2, valueNoise, hash32, sdQuadraticBezier, tonemapNeutral and linearToSrgb, plus voronoi and causticLace in the upgrade.
* pass1 retains the cooler symmetrical canopy and softly lit ray. The final pair shares a more oblique camera, opening toward the upper right, with the animal banking across the sun.

Ran `python3 work/skills/render.py world-dive` from the shared root for the first design and subsequent refinements. Inspected 960×540 previews at 1.2 seconds and six 384×216 frames at half-second intervals. Both final sources passed glsl_tools.py check --standalone --require-compiler and Chrome WebGL2 rendering with six distinct samples each. A temporary frame harness produced byte-identical JPEGs at 0 and 3 seconds for each final shader. Also inspected the normal diagnostic. Clamped edge shading after small-frame checks exposed bright pixels on thin blades. Fine motion can still shimmer at low resolution.
