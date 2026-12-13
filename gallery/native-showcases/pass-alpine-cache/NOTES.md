# Alpine cache · last light

## Review pair

before.glsl, pass1/after.glsl and after.glsl each contain mainImage and bundled shader-skills library functions. Supply standard Shadertoy uniforms without texture channels or use the generated WebGL2 .frag wrappers for the final pair. From can-x20 run `python3 work/skills/render.py pass-alpine-cache`. The renderer reuses matching hash stamps.

These single-pass approximations evaluate the original alpine-valley height function directly. The matched three-second camera ellipse begins at the original position and moves laterally and along the valley for parallax. Dither stays fixed. The native camera keeps its original route, valley mask, heightfield and trace limits.

The first study uses high daylight, meadow and dry rock. The final low sun separates ridges from the shaded valley. Folded bedding and projected noise gradients give the walls relief. Altitude, slope and local texture govern snow retention. Eight horizon samples estimate sky access. An expanding march toward the sun measures terrain clearance. A flat water plane at y=0.208 clips against the first ground hit. Two moving noise gradients tilt a reflection ray that traces the same terrain with simpler lighting. Schlick Fresnel mixes reflection with depth-dependent water color. Cloud and ripple offsets use periodic motion. Four rotated subpixel samples are tone mapped individually before averaging.

Vegetation is a surface material, water has no flow simulation and clouds are projected. Grazing hits can miss narrow ridges. Fine shadow and shoreline detail can shimmer. Four samples and secondary rays increase cost, especially for the procedural version.

## Native overlay

Apply the four files under native/ at matching paths in a shader-skills checkout. The builder extracts terrain from templates/alpine-valley.glsl, so the procedural reference and cache share shading. This also changes the standalone alpine-valley template in that checkout. The builder now includes alpineOpen in the bake. From that checkout run

```sh
python3 skills/shader-art-coding/scripts/build_alpine_cache.py build/alpine-cache
python3 skills/shader-art-coding/scripts/build_viewer.py build/studies.html
python3 tests/compare_alpine_cache.py --width 960 --height 540 --atlas 1536
```

Open studies.html and select alpine-cache. The comparison command requires Python Playwright and Chromium. Render Buffer A first into linear-clamped RGBA16F, 1536², no mipmaps, high precision sampling. The viewer retains that texture. Feedback hosts bind previous A on channel 0 and ping-pong. Frame zero or mismatched GB dimensions rebuilds the field, otherwise texels copy unchanged. Start at frame zero when replacing the old shader because alpha now stores sky access. R retains height. Image reads current A on channel 0. A two-texel transition blends to procedural evaluation at the atlas edge. Nearby beauty hits get six exact bisections if a local crossing is bracketed, fading to cached hits at 30 units. Debug modes 1–4 show elevation, original normal, material masks and steps on bare terrain.

## Tests

- Ran shared render.py for both treatments. Inspected 960×540 stills and six half-second frames at 384×216. Each final shader yielded six distinct JPEGs. Both review sources rebundle byte-for-byte. glslangValidator checked 15 review variants and six native units including four debug modes.
- Used temporary local symlinks and the actual pass builder with tests/harness_template.html and comparison JavaScript from tests/compare_alpine_cache.py. Python Playwright was unavailable, so Node Playwright launched Chrome on Apple M4 via ANGLE Metal. Initial 320×180 mean error exceeded the limit of 8. A wider beauty normal stencil and local crossing refinement brought final 640×360 and 960×540 runs under the original limit at all three positions.
- At 960×540 mean absolute RGB errors in 8-bit levels were 7.59, 7.76 and 6.90 at 0, 10 and 20 seconds against the upgraded procedural reference. Corresponding p95 errors were 25, 28 and 25. Inspected native beauty output. A supplementary run checked one probe texel across feedback copy, a cleared metadata tag and frame-zero rebake, and drew all four debug modes with WebGL error and alpha checks.
- No full repository suite, interactive viewer session, live dimension change or long camera traversal across the atlas boundary was tested. Repository gallery assets were left untouched.
