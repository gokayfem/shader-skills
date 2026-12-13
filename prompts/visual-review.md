# Improve an existing shader

Use this when a shader runs but the result feels wrong. Paste the block with your source and, if available, a reference or a frame you dislike.

```text
Improve [scene or source]. I want [visual style and intended action]. Keep [identity, framing, controls and budget]. The weakest part is [optional observation].

Use shader-art-coding. Render the current result before changing it. Save the camera, resolution, exposure, seed and time so each revision can be compared fairly. If you cannot render, identify what the code proves and supply the views needed to check your diagnosis.

Identify the feature that should catch the eye first and what should remain quiet. Inspect the full composition at thumbnail size, the subject at delivery size and the weakest area close up. For motion, watch a complete action and scrub the frames around contact, reversal, occlusion or the loop boundary.

Rank the visible problems by their effect on the shot. For the most important one, name the evidence, likely cause and a diagnostic that separates it from another plausible cause. For example, if a flower floats above a pond, compare its depth and stem placement before changing the reflection.

Fix the cause in the editable source. Rebuild a weak form when needed. Check proportion, clearance, contact and movement before polishing the material. Give each detail a physical or graphic reason and a scale. Follow machining direction, growth, erosion or wear. Anchor detail to the moving surface and filter it as it recedes. Preserve deliberate stylization.

Render the identical view again. Test a second angle, light direction or time that the edit was not tuned against. Compare the final images and watch the motion at normal speed. Correct regressions and repeat on the largest remaining visible issue. Stop when the requested behavior holds or identify the concrete limit.

Deliver the revised source in the requested host format, matched before/after views when available, and a brief account of what changed and what still needs checking. For animation, include a playable comparison when the host supports it. Keep review labels outside the final shader.
```

## Give the agent a failure it can test

| Subject | Brief | Acceptance test |
|---|---|---|
| Machined gear | The holes almost cut through the rim. Keep the bore and gear ratio. | Inspect the thinnest wall in a face-on mask through one tooth period. Check the bevels under raking light. |
| Spring | The upper coil vanishes during compression. Preserve the stroke. | Inspect bounds, end caps and near clipping at both extremes and one frame either side. Track the same end through the cycle. |
| Glacial valley | The ridges repeat and the stream seems painted on. | Trace drainage from high ground to the outlet. Move sideways to check bank relief, occlusion and repeating landmarks. |
| Satin | The highlight looks like plastic. | Rotate the light while holding the folds still. The highlight should follow the weave direction across each fold. |
| Syrup | Show a pour with a fixed camera. | Follow the narrowing strand, contact point and growing pool. Check continuity as the supply slows. |

For a time budget, follow up with [the optimization prompt](optimize-shader.md) using the accepted render as the baseline.
