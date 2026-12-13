# Amber colonies

## Native viewer

Only the Image source changed. Overlay the contents of native/ at the shader-skills repository root in a working checkout. From there run `python3 skills/shader-art-coding/scripts/build_viewer.py studies.html`, open studies.html in WebGL2, select reaction-diffusion and let it evolve. Drag to seed, reset to replay and choose Concentrations U and V to inspect the original diagnostic.

Buffer A reads the previous 320×180 RGBA16F target on channel 0 with integer texelFetch and clamped neighbors. Frame zero initializes jittered disks. Each subsequent step uses the original four-neighbor Laplacian and A·B² reaction with spatial feed, removal and brush unchanged. The viewer swaps targets at each step, advances five steps per playing frame and runs one initialization step on reset. Image reads current RG on linear clamp channel 0.

Positive cubic B-spline reconstruction of B uses four bilinear reads per evaluation. Center and four half-texel offsets give height and central slopes. This smooths the grid but softens very small peaks. A modulates the bed. A single uphill sample estimates occlusion. The reflected softbox, cyan rim, mineral texture and small spherical inclusions are shading approximations on the height field. They do not modify concentrations. Diagnostic 3 bypasses the reconstruction and material entirely.

## Gallery

Both mainImage files include library dependencies and use no channels. They show the same magnified 61-unit-high field. A sum of 32 narrow-band waves with periodically varying phases approximates spots, necks and branching. Local wave energy scales the response and a threshold gradient favors spots on the left. The analytic derivative includes the Hessian term from that normalization. This is a looping visual model, without chemical history, brush input or solver boundaries. Before uses the original palette and lighting with analytic slopes. After uses the native material with an estimate for A. The earlier pass1 design used polished copper on thinner closed contours. Its screen derivatives showed serrated edges, prompting the analytic revision.

## Checks

Ran `python3 work/skills/render.py pass-reaction-diffusion` from the shared root for initial and final designs with Python bytecode writes disabled. Reviewed both 960×540 stills and six 384×216 frames per version. Both final shaders compiled with glslangValidator and Chrome WebGL2, produced six distinct frames each and matched byte-for-byte at 0 and 3 seconds in separate 960×540 PNG comparisons.

Used a temporary scene-only build of the repository viewer with the original Buffer A and modified Image in headless Chrome. Inspected the rendered result after reset plus 400 steps. B ranged from 0 to 0.41430664, with 47.92% of pixels changing by more than 0.08. Reset replay matched every initial float. Injected a centered mouse press through viewer mouse state and stepped once. Center RG read 0.41992 and 0.47998, and the mode 3 display read RGBA (173,184,0,255). WebGL reported no error. No full repository suite, hardware timing or cross-browser testing was performed.
