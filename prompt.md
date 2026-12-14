# Direct and optimize a procedural shader shot

Use this brief for a moving shot whose materials, camera or physical behavior need to hold up in close view. Replace the brackets and attach the editable source if there is one.

```text
Use shader-art-coding. Create or revise [subject and environment] for [Shadertoy image pass, WebGL2 player or other specified host]. The important moment is [action and time]. The viewer should notice [detail or relationship]. Preserve [identity, style, controls, bindings and duration]. Target [drawing-buffer size, device and frame budget].

Start with a visible frame. Set the scene scale, support surface, light direction, lens and focus. Give the camera a reason to move. Decide what needs a silhouette, what needs surface relief and what should disappear into average roughness at distance.

If a version exists, reproduce the weakest moment. Save the time, camera, seed, exposure, quality and, for feedback, the steps from reset. Name the largest visible defect and a test that could disprove your diagnosis. Inspect depth, normals, IDs or motion before adjusting the grade.

Check what drives the action. Where should contact hold? Which surface carries a mark, which receives it and what remains after release? Inspect the frames immediately before, during and after the event. Freeze the camera to isolate sliding or flicker. Then move it to reveal flat reflections, false parallax or unstable fine detail.

Fix the cause in editable source. Render the same frames again and challenge the fix from a second angle. Watch the action at normal speed. Repeat on the largest remaining visible issue. Keep any intentional stylization.

For performance work, freeze the accepted picture and measure equivalent frames. Separate startup, CPU submission, GPU execution and readback. Test a typical view and the slowest one. Remove work only when you can explain why the result survives. Keep lower-resolution or reduced-sample modes explicit. If the device is unavailable, give a reproducible test and label expected gains unmeasured.

Return runnable source for the requested host, the most revealing comparison and remaining limitations. For multiple passes include order, formats, sampling, state ownership and reset behavior. Report which views and backends you actually tested.
```

## Example briefs

- **Animal motion.** A moth releases a wet fern. Follow one foot until the last loaded frame. Let the leaf recoil and the trailing wing tip lag. Check the closest downstroke against both the leaf and the frame edge.
- **Water and heat.** Lava drops into a moving sea. Use one impact event for the splash, steam, wave response and broken reflection. Test a waterline view and a high angle with surface noise disabled.
- **Performance.** The view through an ice canyon stalls when sunlight returns. Preserve the moving shadow and thin glints. Measure the cost of ice, atmospheric scattering and the final resolve independently, then compare the complete frame.

The [shot review guide](skills/shader-art-coding/references/cinematic-shots.md) covers production examples and GPU choices. For a narrower task, use [visual review](prompts/visual-review.md) or [optimization](prompts/optimize-shader.md).
