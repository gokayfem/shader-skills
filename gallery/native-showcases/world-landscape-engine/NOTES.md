# Solstice • sunrise at the fortified cove

The native patch is relative to the shader-skills repository. Its only changed source is `worlds/landscape-engine/crates/solstice-render/shaders/ocean/shade.wgsl`. I selected the coastal ocean in `scenes/cove.txt`, with its 44 m seaward curtain, round corner towers, gate, rocks and sandy bay. The engine's `docs/cove-clouds.jpg` informed the composition. The supplied gear pair informed the emphasis on surface relief and directional highlights.

## Native rendering

The viewer selects the baked ocean or an override. The renderer updates the sea and its wind. The spectrum, evolution, row and column FFT and mip passes provide three cascades. The surface draw outputs reversed depth and calm coordinates. The changed 8×8 compute pass combines these with the opaque scene, shadow maps and seabed. Its existing reflection and refraction helpers, motion/depth outputs, rain, aerial perspective and ocean debug view remain in place. No new bindings, CPU uniforms or persistent allocations.

* For height L tanh(h/L), add the missing depth term [tanh(u) − u sech²(u)] ∇L, with u = h/L. Two forward seabed differences where compression matters, bounded across steep discontinuities. The original sway derivative approximation remains.
* The upward cross product component before fold clamping gives signed horizontal area. Low area flags converging crests. Height relative to the local depth limit identifies spilling waves even where sway fades out. Shallow contact requires wave activity. Filtered noise in calm coordinates erodes coverage at three scales. Illuminated foam replaces the corresponding fraction of water radiance before haze and shortens only the foamy shoreline fade. This is instantaneous coverage without a transported foam history.
* Short wind-aligned waves borrow slope variance from the unresolved roughness term near the camera. A bounded forward lobe uses crest lift, sun visibility and water scattering albedo. Both are approximations. Additional texture reads and ALU have not been timed.

To run, overlay the file under native/ in a separate shader-skills checkout, rebuild the Solstice viewer with its normal build process (WGSL is embedded), then from worlds/landscape-engine launch `viewer assets/cove.solstice --flyover scenes/cove_flyover.txt` with the baked cove available. Use ocean debug mode 10 for normals. The original checkout here was left unchanged.

## WebGL2 pair

Both files are standalone mainImage adaptations with identical cameras and time, no channels. Library functions include hash12, valueNoiseD, valueNoise, beerTransmittance, fresnelDielectric, tonemapACES and linearToSrgb. The before version omits the IMPROVED define. The after version enables the extra water treatment. Both keep the baseline's displaced water, refraction direction, path attenuation and reflection. The GLSL approximates compression with summed wave steepness, uses a scene-distance proxy for contact, and modulates crest light with geometric shadow rays. It uses a simpler foam pattern and ripple spectrum than WGSL.

Procedural distance fields stand in for scans. The fort represents its seaward side, the backdrop is angular terrain, and clouds use a projected noise field. The wave solver uses 18 directions/frequencies with dispersion rounded to whole cycles per three seconds, six bounded height refinements and analytic slopes. Grazing rays blend toward the mean plane. Reflections retrace the analytic scene instead of screen/voxel GI. There is no feedback, ship, weather simulation or native asset streaming. Thin silhouettes, grazing reflections and distant glints may alias. Two spatial samples per pixel help at gallery resolution. DEBUG_MODE 2 displays surface normals with sky still visible.

The retained pass1 pair explores cool midday light and a lower view between two boulders. The final design moves the sun behind the left ridge, staggers the rocks, exposes a curved breaking front, and adds cylindrical stone courses, arch trim, slits, wet sand, occlusion, crest transmission and contact foam.

## Checks performed

* Expanded the actual WGSL with recursive include-once semantics from src/shaders.rs. Chrome WebGPU via local Playwright with --enable-unsafe-webgpu reported zero compilation messages and created compute pipelines for both the full and depth-pyramid fallback sources. A temporary GPU entry point dispatched the actual spume_cover function on a 256×256 grid at footprints 0.01 and 0.5 m. All 131,072 readbacks stayed within zero and input energy to 1e-6. The coarse result agreed with 0.69 times energy to 1e-5.
* No Cargo, downloads or native scene run. The complete compute pipeline was compiled but not dispatched with engine resources. The stills illustrate the portable shaders only.
* Ran `python3 work/skills/render.py world-landscape-engine` from the shared root on the first and final designs. The renderer checks standalone GLSL with glslangValidator and renders through Chrome WebGL2. Zero compile warnings/errors, six distinct 384×216 frames per side at half-second intervals. Reviewed first-pass after and final matched 960×540 stills at 1.2 s plus motion samples. A separate browser check produced identical 384×216 JPEG encodings at 0 and 3 seconds for each final shader. No frame-rate claim.
