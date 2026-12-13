# Pigment chamber • repaired porcelain

The original five planes, sphere center and radius, warm rectangular emitter, patch topology and Jacobi iteration order remain intact. The closer camera lets a reflected panel cross the glaze. Follow the shadow toward the terracotta wall and watch the blue fill on the opposite face. The first study in `pass1/` used matte, porous limestone throughout and a more oblique view. The final study separates crackled porcelain with gold repairs, troweled plaster and honed grey stone.

## Native study

Overlay the three files under `native/` at their corresponding paths in a shader-skills checkout. From its root run

```sh
python3 skills/shader-art-coding/scripts/build_viewer.py studies.html
```

Open `studies.html?paused=1#room-radiosity` in a WebGL2 browser supporting EXT_color_buffer_float. Move Lamp position, compare Indirect contribution at 0 and 1, then select mode 6 for four times the gathered indirect radiance before display mapping. Play moves the camera on a three-second path. The native lamp remains under slider control, so the patch solution stays valid between changes. The shared pigment-chamber template keeps its original standalone path.

* Buffer A uses the host's two 20 × 4 RGBA16F targets with linear filtering. Each integer iChannel0 fetch reads exactly one previous patch. Each face occupies four consecutive columns. The host draws indices 0 through 3 and swaps after each draw. Index 0 always overwrites with direct reflected light and ignores history. The next three draws add the previous solution's incident light before multiplying by mean diffuse albedo. Changing PANEL_X reruns all four draws. Reset restores playback time and frame while retaining the static solution. BOUNCE scales the image gather only.
* Each receiver averages nine positions. A 5 × 10 midpoint rule integrates the panel with diffusePatchWeight. Visibility uses closest segment distance to the sphere and a smooth transition scaled by the projected sample width. Nearby source patches split into quadrants with a continuous blend to center sampling. Summed coupling is capped by dividing by max(1, total). Mean wall and floor reflectances follow the new materials.
* The image pass reads the final solution through iChannel0. Three subpixel rays are tone mapped individually, averaged, encoded and dithered. The glaze traces seven rough reflection rays into the box. The floor traces twelve, with simplified sphere shading. Warped 3D nearest-site distances drive gold seams and smaller glaze fractures. These affect shading only. The panel footprint, contact falloff, indirect gain, metal response and reflected lighting are approximations. The sphere occludes transport and receives it but has no source patch. Specular reflections do not feed the diffuse solve.

## Portable review

`before.glsl`, `after.glsl` and the archived first study include their library functions and require only a mainImage host with iResolution and iTime. Both final views use the same camera, moving lamp and three-second period. The original native camera was wider and fixed. Neither review uses texture channels. Each evaluates a single reflected bounce from the 80 patch centers on demand. Before retains the four hard panel samples and binary visibility. After uses eight panel elements for each patch estimate, 50 for visible direct illumination and filtered visibility. It omits the native receiver averaging, near-patch subdivision and feedback iterations. The native solution consequently differs in brightness and color. The first study used four panel samples for its patch estimate.

From the shared can-x20 root run `python3 work/skills/render.py pass-room-radiosity`. The renderer caches unchanged bundles by hash.

## Checks performed

* Ran the shared renderer on the first and refined pairs. Inspected 960 × 540 stills and six 384 × 216 frames per view at half-second intervals. Each sequence reported six distinct frames. glslangValidator standalone checks passed for the default and mode 6 of both final shaders and the archived study. The shared standalone template also compiled in both modes.
* Used the repository's room source assembly and viewer JS/HTML in temporary room-only builds with headless Chrome WebGL2. Rendered the original and modified native passes at 960 × 540. Inspected the modified default, mode 6 at lamp positions 0.15 and −0.7, and beauty at +0.7 with bounce disabled. Restoring 0.15 and bounce 1 then resetting reproduced the initial PNG byte for byte. No viewer or GL errors in those checks.
* No full gallery build, repository-wide property suite, mobile testing or frame-time benchmark. The extra samples increase cost, especially in the portable first-bounce reconstruction. Fine gold highlights can shimmer at thumbnail sizes.
