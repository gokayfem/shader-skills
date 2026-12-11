# Alpine height cache comparison

The comparison uses matching camera and lighting settings for both paths. The left evaluates terrain procedurally. The right samples a retained 1536 × 1536 RGBA16F height atlas. The fixed atlas occupies 18 MiB. A feedback host uses a second texture for the copy.

![Three camera positions rendered with both paths](comparison.jpg)

| Camera time | Procedural | Retained atlas | Speedup | Mean RGB error | 95th percentile error |
|---|---:|---:|---:|---:|---:|
| 0 s | 718.9 ms | 439.7 ms | 1.63× | 1.87 | 9 |
| 10 s | 714.7 ms | 430.5 ms | 1.66× | 2.23 | 10 |
| 20 s | 681.4 ms | 396.3 ms | 1.72× | 2.25 | 11 |

One local run on Chromium ANGLE SwiftShader at 640 × 360. Each time is the median of five paired draws after warm-up with full-frame readback. The bake took 306.6 ms. Shadertoy-style copying took 25.4 ms on this machine. Add that cost per displayed frame on feedback hosts. The standalone viewer retains the texture directly.

Errors are absolute differences in 8-bit RGB channels. Interpolation affects fine details, especially normals and snow on steep ridges. The table uses uncompressed readbacks. The JPEG shows the same three camera positions from the previous trace. The table uses the updated bounded trace. See the [M4 measurements](../../skills/shader-art-coding/references/frame-budgets.md#reproduce-the-gallery-resolution-experiment) for hardware timings. [Raw timing samples](timings.json)

Run `python tests/compare_alpine_cache.py` to regenerate the images and measurements on your renderer.
