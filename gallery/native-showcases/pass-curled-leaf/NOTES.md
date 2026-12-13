# Curled leaf · after rain

The rotating lamp crosses the rolled blade in three seconds. A slight camera orbit reveals the changing overlap between the two margins. The surface stays in the original rest pose so the lighting cache remains registered. The first study in `pass1/` used a lower camera and copper autumn pigment. Its nearly polygonal cell pattern overwhelmed the crease. The final study keeps chlorophyll green and lets the leaf thin and yellow locally at the margin. Both final review views share the same camera, lamp path and hero time of 1.2 seconds.

## Native run

Use the three files under `native/` as a repo-relative overlay on shader-skills in a development checkout. From that checkout run

```sh
python3 skills/shader-art-coding/scripts/build_viewer.py build/studies.html
```

Open the HTML in a WebGL2 browser supporting EXT_color_buffer_float. Select **curled-leaf-transfer**. The shorter curled-leaf entry is the shared single-pass template and also inherits the material and camera changes. Drag to inspect the reverse side. The lamp angle, intensity, camera arc and SH window remain viewer controls.

1. The viewer splits the template before mainImage. Geometry plus buffer-a runs once on scene load. The linear, clamp-to-edge 512 × 64 RGBA16F target contains sixteen 32 × 32 tiles horizontally and front/back rows vertically. RGB stores colored bounce and alpha stores direct irradiance. The 16 cosine-weighted front hemisphere samples and 64 Fibonacci light directions remain. The baker starts from shProjectLambertL2 and integrates cosine times (visibility − 1). The unoccluded third band is zero. This removes quadrature error for the unoccluded part.
2. Image samples that atlas through iChannel0. The tile lookup maps normalized coordinates to the original bake centers and clamps before filtering. Beauty retains the RGB bounce and 22% of the windowed direct response. A 12-ray disk estimate supplies the other 78% to localize self-shadow and incorporate bump normals. This costs additional visibility queries. No history, feedback or additional bindings. Reset uses the existing static atlas.
3. Modes 1–6 retain direct, indirect plus transmission, 24-ray reference, coarse 8 × 8, third-order SH, and directional L2 error with negative-lobe indication. The error view compares directional transfer before beauty corrections. Dew is beauty-only.

The canonical sheet, petiole and intersection method are retained, with ten bisections for finer surface localization. Irregular secondary veins drive both relief and optical thickness. Warped cellular borders, mottling and small pigment lesions vary reflection and Beer transmission. Dew uses ray/sphere intersections clipped by the sheet, Fresnel reflection, a refracted direction and approximate focusing. It is static surface decoration with no fluid simulation or recursive refraction. Slate contact and broad cast shadow are analytic approximations. Fine edges or penumbrae may show sampling grain.

## Portable review and checks

The two root GLSL files contain the bundled library and mainImage. They take no channels. Both approximate the cached transfer with the template's 24-ray reference integral. After replaces directional direct reflection and transmission with the disk estimate. Before retains the original material and studio with the matched camera, a safe absolute base for squared rim relief and the original directional lighting. Pass 1 used 12 bounce rays.

From the shared can-x20 directory run

```sh
python3 work/skills/render.py pass-curled-leaf
```

Ran this on the first and final studies. glslangValidator passed and headless Chrome WebGL2 rendered six distinct 384 × 216 frames per final shader at half-second intervals. Inspected those frames and both 960 × 540 stills. The root sources match their standalone bundles byte for byte.

For native testing a temporary single-scene build used the original build_viewer.py builder and viewer assets, with only the scene list restricted and the three local sources assembled in the original order. Chrome rendered mode 0 at 960 × 540 and modes 1–6 at 384 × 216 with no viewer or GL errors. Returning to mode 0 and resetting to 1.2 s reproduced the PNG byte for byte. At 384 × 216 the mean absolute native RGB difference between 0 and 3 seconds was 0.000185 on the 0–255 scale, versus 22.05 between 0 and 1.5 seconds. No full-gallery regression run, mobile GPU test or timing benchmark. Temporary harness and captures removed.
