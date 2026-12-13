# Slate channel at first light

The first design in `pass1/` uses cool cloud light, silver slate and green leaf ribbons. The final design uses a low amber sun to silhouette the reed heads against distant ridges and put a moving highlight across the channel. Both use the original eight stem roots and the bank heightfield.

## Native installation

Overlay `native/` at the root of a shader-skills checkout. Only `skills/shader-art-coding/multipass/temporal-slate-reed/{common,buffer-c}.glsl` change. From that checkout run

    python3 skills/shader-art-coding/scripts/build_viewer.py studies.html

Open `studies.html?scene=temporal-slate-reed&paused=1` in WebGL2. Try wind-only, disocclusion and cut. Modes 0–6 show accumulation, raw beauty, correspondence, IDs, depth, history age and rejection. Wind and ripple sliders retain their original constants.

The viewer prepends common to each stage and bundles library calls. It uses nearest RGBA32F ping-pong pairs. A emits jittered HDR and forward depth (negative sky). B reads current/previous A and writes feature, expected depth and previous UV. C reads current A, previous C, current B and previous A, in order. It retains depth-tested four-tap reconstruction and compressed YCoCg neighborhood clipping. On valid water, a compressed RGB residual raises current-sample weight to avoid dragging glints. Age still measures correspondence. Frame zero and cuts discard history. Image reads C, A, B and previous A with the original mapping and display transform.

The four capsule segments use the existing wind law. Previous-position reconstruction now interpolates those same endpoints. Four ray-plane leaf ribbons per stem use a parabolic centerline and slope-corrected width. Two sprays use up to 86 capsule tests each after a bounds check. Both details participate in depth, reflections and feature correspondence. The plume core narrows under the new spikelets. The leaf planes translate with their collars. Spikelet orientation changes are approximated by carrying their local offsets through reprojection. Very thin geometry can still shimmer.

The slate shader samples inclined strata, grain, lichen, a wet band and seven terrain visibility probes. Seven traveling slope components modulate the original three waves on the same water plane. Reflected rays trace the bank and plants. The distant ridges are angular sky layers, the submerged bed uses vertical depth for attenuation and the solar highlight uses an approximate slope distribution. These effects do not simulate volumetric scattering or refraction through displaced water. The added intersections and shadow probes increase cost. No frame-time benchmark was run.

## Review and checks

The self-contained mainImage files are single-frame approximations of A and Image with library code bundled, no channels and three spatial samples. They do not execute history passes. Before and final share a 44° camera, three-second lateral orbit and periodic wind and wave phases. The first study used an oscillating time sweep. Native timing stays unchanged.

From the shared can-x20 root run

    python3 work/skills/render.py pass-temporal-slate-reed

Ran the renderer on the first and final designs, including refinements. glslangValidator compiled the standalone bundles and Chrome WebGL2 produced six distinct frames per shader. Inspected the 960×540 images and six 384×216 samples each. Comparing 0 and 3 seconds at 384×216 gave mean absolute differences below 0.004 on an 8-bit RGB scale for both final files.

Tested original and upgraded stages in a temporary single-scene build using the repository viewer JS, camera rig, bundler and original unmodified stages in headless Chrome. Checked finite A/B/C readbacks at 320×180 on still, wind-only, strafe and disocclusion for five frames each and cut for 34 frames. All four IDs appeared. On the cut, all 57,600 ages returned to one and red-channel raw versus accumulated absolute error summed to zero. Maximum age then advanced to two, three and four. All seven display modes gave nonconstant canvas readbacks. Inspected the native wind-only view after eight frames at 640×360. The full gallery and repository-wide property suite were not run.
