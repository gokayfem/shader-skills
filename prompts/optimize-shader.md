# Make a shader faster without losing the shot

Paste the block with a shader or project path. Replace the first line. A useful target names a device, a workload and a limit. If you only know where it stutters, describe that moment.

```text
Optimize [file or scene] on [device and host] at [drawing buffer size]. Target [frame or pass budget]. Protect [visible details, motion and interface]. The slowest moment is [view or action].

Use shader-art-coding. Implement and validate the fastest change you can defend under those constraints. Keep the original available for comparison. Honor the existing host, inputs, pass order and output format. Treat unspecified quality reductions as out of scope.

1. Reproduce the problem. Save a typical view, the slow case and a view likely to expose mistakes. Record the camera path, timestamps, seed, inputs, quality, actual render sizes and device. Replay the same state history for feedback effects. Lock adaptive settings for the comparison, then retest with the normal controller enabled.

2. Establish a baseline. Separate first use from steady state. Warm both versions, interleave repeated runs in A/B/B/A order and report sample counts, median and p95 in milliseconds. Keep capture and debug drawing outside timed runs. Label GPU pass time, CPU submission, draw plus readback and presented frame intervals separately. Use valid asynchronous GPU queries where supported. Discard disjoint results. If timing is unavailable, give a runnable measurement procedure and label any expected gain unmeasured.

3. Locate the cost. State one hypothesis and a test that could disprove it. Temporarily bypass one expensive term or change only the pixel count. Inspect a work counter or a pass breakdown. Restore the original workload before comparing outputs. If the hitch comes from compilation, uploads or scheduling, address that stage.

4. Change one cause at a time. Prefer removing redundant evaluations, bounding work conservatively or reusing stable data with explicit invalidation. Explain why skipped work cannot affect the answer. Preserve hit order, coordinate spaces, derivatives, precision and history resets. Keep any lower-quality preset separate and opt-in.

5. Try to break the result. Compare aligned final frames and crops at fixed exposure, then play the same motion. Inspect thin silhouettes, contacts, highlights and the worst difference region. Test the first frame after a reset or cut when applicable. Reject a gain that depends on dropped geometry, stale state or missing effects. Repeat noisy comparisons before claiming a win.

Return the best verified version, the exact rerun command or steps, and a short before/after table. Include the timing method, sample count, typical and worst-view median/p95, visual evidence and any remaining gap to the budget. If no candidate wins reliably, retain the baseline and explain what the experiments ruled out.
```

## Choose the experiment that can change your decision

| Symptom | First probe | What could invalidate the fix? |
|---|---|---|
| A gear fills the frame and cost spikes | Count field evaluations in primary, shadow and normal queries separately. Try deferring material-only work until a hit. | A bevel mask also displaces teeth. Check grazing silhouettes, gaps and self-shadow through a full tooth engagement. |
| Cloud edges crawl when the camera turns | Compare view steps and light samples independently. Inspect accumulated opacity against a high-sample reference. | A cheap empty-space test misses wisps. Replay the turn against a bright sky and check transmittance. |
| A valley stalls on first approach | Repeat the route with warm caches. Record generation, upload and draw costs. | Preloading can move the stall to startup. Include first usable frame and peak memory. |
| Water ghosts after a cut | Visualize reprojection validity and rejected history. Compare with a forced reset. | A faster pass reuses old lighting. Test newly uncovered shorelines and a moving reflection. |

## Copy-ready briefs

> Optimize the existing WebGL2 gear pair at 1920 × 1080. Preserve the tooth profile, angular ratio, brushed highlights and contact shadows. Compare a wide shot and a close pass through the mesh point. Keep the single-pass interface.

> Find why this scene misses 60 Hz on my phone during a slow pan. Identify the GPU and actual buffer size. The whole frame has 16.67 ms. Measure how much this pass can use after the other work. If you cannot run on the phone, give me a repeatable on-device test.

For a concrete benchmark and its limits, see the [resolution experiment](../skills/shader-art-coding/references/frame-budgets.md#reproduce-the-gallery-resolution-experiment). For an artistic revision, use the [visual review prompt](visual-review.md).
