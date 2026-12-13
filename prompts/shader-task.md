# Create, repair or explain a shader

Copy the block and replace the first line. Name the action the viewer should see, what must stay fixed and how you will use the result. Leave out details you want the agent to choose.

For existing work, you can also [improve the image](visual-review.md), [reduce frame time](optimize-shader.md) or [match a reference clip](video-to-shader-prompt.md).

```text
My brief: [make, fix or explain] [subject or file] for [host]. The viewer should see [action or effect]. Preserve [constraints]. Deliver [format].

Use shader-art-coding. Follow my brief and use only the steps relevant to the task. Keep existing interfaces, inputs and pass bindings. State consequential assumptions briefly. For an implementation, edit the source and test the result.

Start with the evidence.
- Create: decide where the eye should land, what establishes scale and what changes over time. Choose a test view where the intended effect is unmistakable.
- Repair: reproduce the failure with the smallest useful camera, time and input case. Trace the first incorrect value. Save a nearby working case to guard against regressions.
- Explain: follow one pixel, object or frame from inputs to output. Point to the responsible symbols and predict what one parameter change will do. Leave the files unchanged.

For a new effect, look first in GLSL Studies (https://github.com/gokayfem/glsl-studies). Open the linked GLSL behind a relevant preview. Check the license, entry point, dependencies and the exact function that creates the effect. If offline or no match fits, use references/example-selection.md in the skill. For existing work start with the supplied code.

From the skill directory, use python3 scripts/glsl_tools.py search <terms> and python3 scripts/glsl_tools.py examples <exactName>. Inspect the actual source and debug branches. When adapting code, name the source and what you reused. In a full checkout, consult worlds/README.md and worlds/catalog.md for features that depend on host geometry, streaming or compute.

Choose the simplest representation that preserves the effect. Use 2D fields for graphic masks, intersections or bounded tracing for solid forms, density integration for volumes and explicit buffers for persistent state. When combining them, reconcile camera rays, units, depth, normals, material IDs and time. For each buffer identify its writer, readers, format, resolution, filtering and reset rule.

Build the smallest version that tests the main risk. Verify silhouette, scale and occlusion before surface detail. Isolate masks before lighting. For a simulation compare reset, one update and a later state. Use a real diagnostic from the source and state what it should reveal.

Render at the requested size. Change one variable that could expose a failure, such as a grazing light, a sideways camera move or the instant of contact. Inspect adjacent frames and real-time playback for animation. Fix the largest discrepancy and repeat the same comparison. Preserve deliberate style and avoid adding detail that distracts from the subject.

Deliver the requested result. For a Shadertoy image pass, keep editable source separate, bundle with scripts/glsl_tools.py and check the output with --standalone. For multipass work provide ordered passes and bindings. For a world exercise the actual host. Report what compiled, what ran and what you visually inspected. Include useful controls and any remaining uncertainty. If a check was unavailable, give the exact way to run it.
```

## Example briefs

Replace the first line with a brief like one of these. The details tell the agent which behavior you want to see.

- **2D print.** Make a two-ink engraving of flow past a cylinder. The ink should follow the field around the obstacle. Show the field direction and the finished print at phone resolution.
- **Material.** Build a stamped copper panel. Keep the stamp legible as the surface pattern repeats. Show the wear mask, a grazing-light view and the finished material.
- **Landscape.** Recreate my valley reference with a cabin and a stream. Match the roof and shoreline positions in the reference frame. Move sideways to check foundation contact, occlusion and water depth.
- **Optics.** Make a butterfly wing that flashes blue as the light turns. Keep its outline and veins readable. Show the same wing under three light angles at fixed exposure.
- **Animation and state.** Grow coral-like chemical patterns in a two-pass viewer. Give the channel bindings and show the same seed at reset, after early growth and after the pattern fills the frame.
- **Debugging.** Diagnose the holes in my twisted SDF when the camera grazes its surface. Trace the distance estimate through the deformation and show the failing view before and after the fix.
- **Engine performance.** Investigate the slowdown on the first flight into a forest. Trace visibility, residency and foliage detail through the landscape source. Compare first visit and revisit on the same camera path and report the measurement conditions.

## When the brief targets a full WebGPU world

Append the paragraph that fits the work. The [world subsystem map](../worlds/README.md) links to the host code, shaders and measurements for both worlds.

**Dive, wildlife and underwater light**

> Follow the subject from its generator in `worlds/dive/source/src/world.js` through the material or shaft pass in `shaders.js` and the draw loop in `main.js`. Choose two reproducible dive viewpoints, including one where the subject crosses open water. Hold geometry and camera fixed while testing attenuation or shafts. For silhouette or swimming-space changes, inspect both the shape and its approach. If adjusting quality, identify the allocation or sample count selected in `quality.js` and record the actual render size.

**Landscape, atmosphere and streaming**

> Start with the scene and identify where the relevant data is authored, baked, streamed and consumed by a render pass. Use the source map to follow only the stages the change touches. For missing detail during travel, compare the first visit, a stationary hold and the return along the same path. For storm lighting or wetness, record the weather state and test the transition after rain stops. For foliage, hold wind phase fixed while checking projected coverage, then restore motion to inspect popping. Deliver a reproducible camera path and the evidence that distinguishes the suspected subsystem from its neighbors.

**Actors, scene editing or interchange**

> Trace one representative object through the source scene or import, its transform hierarchy, the editor/runtime operation and the resulting frame. Check axis convention, units, pivot, parent transform and animation time at the stage where the mismatch first appears. For a contact problem, inspect the rendered pose alongside collision geometry at contact and one frame on either side. For a save/load issue, repeat the operation after reopening the same scene. Report which boundary loses the expected value and how you verified the correction.
