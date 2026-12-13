# Terrain LOD · Winter divide

## Native implementation

Overlay native/ on a working shader-skills checkout preserving its paths. From skills/shader-art-coding run `python3 scripts/build_viewer.py studies.html`, open studies.html in WebGL2 and select terrain-lod. Try flat ground-ridge, sphere cube-edge with grazing light, and cube-corner with seam debug.

Only the two highp GLSL ES 3.00 fragments changed. The host draws fullscreen sky with depth writes off, then back-face-culled stitched mesh patches with LEQUAL and depth writes on. Both draw to the default framebuffer. Existing uniforms, sliders, varyings, CPU height and normals, LOD, stitching, camera, caches, diagnostics and reset behavior remain in place. No texture channels, filtering state or history.

* Flat sky uses two sheared noise scales, a sunward cloud density difference and elevation-dependent color. Sphere sky computes the ground tangent per atmospheric sample and integrates extinction once per step. Scattering is approximate.
* Terrain uses tilted beds and five filtered bands of folded noise with analytic gradients. Wind exposure, slope and elevation affect snow retention. Rock and powder use different normal perturbations. Projected pixel spans fade fine world-space detail independently of face ID. Relief affects shading only.
* Up to eleven sunward probes estimate shadow visibility using the viewer's integer gradient hash, flat crest and ribs, or a reduced sphere divide. The shader subtracts the receiver's proxy height and uses radial rise on the sphere. Valley and continental residuals are omitted, so shadows can be incomplete. Six midpoint samples integrate low flat valley mist. These probes add fragment work.

## Review adaptations

Both standalone mainImage files include library dependencies such as gradientNoiseD, fbm, tonemapACES and linearToSrgb. Supply iResolution and iTime. Each traces the same approximation of the flat spine with an exaggerated local peak and buttresses, identical camera ellipse and grazing sun sweep over three seconds. Distance-filtered ridged octaves substitute for CPU mesh LOD. Variable steps and seven bisections find the surface but can miss thin features near grazing angles. Neither adaptation tests stitching, the sphere or native draw order.

Before approximates the pale cirrus, smooth slope and altitude mask, rock strata, direct light and blue fill. After traces shadows against the review heightfield, adds broken tilted beds and wind-packed snow, integrates low fog at eight points and lights the cirrus at dusk. Pass1 used a broader lower divide in warmer daylight. The final composition isolates an asymmetric summit and brings the far fade inside the trace range to avoid isolated horizon fragments.

## Verification

* Ran `python3 work/skills/render.py pass-terrain-lod` from the shared root on first and revised pairs. glslangValidator compiled both and Chrome WebGL2 rendered them. Inspected 960×540 stills at 1.2 seconds and six distinct 384×216 frames per side spaced 0.5 seconds apart. Final standalone sources match the rendered bundles byte for byte.
* A temporary Playwright harness loaded viewer/terrain-lod.js and original vertex shaders directly, first with original fragments at 640×360 and then with replacements. Final Chrome WebGL2 draws at 960×540 included flat ground-ridge and mid-altitude, sphere cube-edge and orbit, grayscale, normals, cube-corner seam wireframe and LOD heatmap. No GL errors. Cube-corner measureSeamDeltas checked 21,938 shared vertices, 12 cube edges and 8 corners. Maximum position delta was zero. Maximum edge normal difference was about 0.0000021 degrees. This measures mesh continuity only.
* No full repository suite, UI reset test, mobile validation, benchmark or exhaustive temporal aliasing test. Fine snow may shimmer at low resolution. Temporary harness and native previews removed.
