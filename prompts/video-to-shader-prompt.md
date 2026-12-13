# Prompt: recreate a reference video as a GLSL shader

Use the **shader-art-coding** skill (read its `SKILL.md` first and follow its workflow) to recreate the reference clip
below as a single, paste-ready Shadertoy fragment shader: `mainImage`, GLSL ES 3.00, single pass, no textures, no
custom uniforms, driven only by `iTime`, `iResolution` and `iFrame`.

Fill these in before sending (leave a line blank to let the agent measure it from the video):

- **Reference video:** `<URL or path>`
- **Output name:** `<name>` (files become `<name>.glsl` and `<name>.out.glsl`)
- **Must keep:** `<the beats or objects you care about most, or blank>`
- **Allowed to skip:** `<anything you already know you do not want, or blank>`
- **Playback target** — device, drawing buffer size and optional frame budget
- **Review mode** — continue through implementation by default, or request a pause after the breakdown
- **Timing** — specify any required sync points, loop duration or delivery frame rate

Use the clip as the visual specification. Distinguish observed motion from inferred geometry. If the source cannot be read, identify the missing input before claiming a match.

During the reference breakdown, look for ready-to-use examples first in [GLSL Studies](https://github.com/gokayfem/glsl-studies). Search its README for each distinct visible effect and open the shader linked from the closest preview. Record the source link, which part fits the single-pass `mainImage` and which frame or motion will test the adaptation. Use the skill’s [example guide](../skills/shader-art-coding/references/example-selection.md) for bundled alternatives and visual checks. Include the environment, materials, illumination, camera and transitions where they matter to the shot.

For helpers bundled with the skill, use targeted search. From the skill directory, run `python3 scripts/glsl_tools.py search <terms>` to find a helper, then `python3 scripts/glsl_tools.py examples <exactName>` for direct uses and available debug views. Open the matching source at the reported line. For host-side wiring, run `rg -n -w <symbol>` inside the relevant world’s source directory and follow its definition and consumers.

## 0. Quality bar (read first; overrides anything below that conflicts)

Preserve the requested look and motion. Treat an explicit frame budget as a constraint. If a faithful version misses it, keep that version available, measure the shortfall and explain the least visible compromise. Follow section 9 for changes to the brief.

Apply the checks to what appears in the clip. Identify the relevant rows once during the breakdown. For a locked-off mineral study, for example, track the band contours, highlight motion and exposure. For a swimming animal, track the body silhouette, stroke phase, parallax and attenuation. A failed applicable check stays visible in the review until corrected.

- **Motion** (apply continuity within continuous action and preserve observed cuts, impacts and locked cameras)
  - Inspect adjacent source frames around changes in speed, direction, contact and occlusion. Match their timestamps in the render. For loops, play the end into the start twice and check position, velocity, lighting and procedural phase.
  - During planted contact, track the anchor relative to the surface. For gait changes integrate cadence over time to preserve phase. Keep intentional skids and pauses.
  - Match observed lag and settling in hair, cloth or foliage. In a single pass, evaluate a damped response from known event times where appropriate.
  - For free flight, fit a trajectory to takeoff, apex and landing. Check height loss on successive bounces and match spin to travel during rolling contact.
  - Use camera damping only when it appears in the footage. Check a stationary landmark to isolate camera drift.

- **Detail**
  - At 1280×720, anything covering more than 10 % of the frame shows three levels: silhouette, secondary forms
    (folds, seams, ledges, lobes, clumps), and surface detail.
  - Close-ups at 4× zoom of every hero object: characters at 8 gait phases plus mid-action, and props, terrain and
    vegetation at near and mid distance.
- **Reference**
  - Every object is localized: list its visible parts (a flower has a head, stem and leaves; a tree has roots, trunk,
    limbs and a crown) and build each part. An object reduced to its most obvious part fails.
  - Colors are measured, not guessed: crop the same region in the reference and the render and compare mean RGB and
    spread (section 3). Report the numbers.
  - Every timeline row (section 1) has a side-by-side at the same time, with the remaining differences written down.

**Review each milestone.** Match a frame used for tuning and a second frame between samples. Identify the most visible mismatch, change its cause and repeat both views. Keep a short record of what improved and what regressed. Watch motion at normal speed as well as frame by frame. Finish when the applicable checks hold or report a specific unresolved limit with evidence.

## 1. Reference breakdown

Use the original presentation timestamps, especially for variable frame rate footage. Save frames around cuts, contact and motion extremes. Use native pixels for measurements and enlarged crops for inspection. Write the following in `REFERENCE.md`. Pause here only if the user requested a review.

1. **Clip facts:** duration, resolution and aspect, cuts or one continuous shot, whether it loops.
2. **Shot timeline.** Sample every 0.5 s (finer around fast action). For each row: time, beat name, what the frame
   shows, and where the subject is (on what, doing what). Record exact frame times for impacts and cuts. Use the requested sync tolerance or aim within one source frame for these events.
3. **Object inventory.** For every object that is ever larger than about 2 % of the frame: its parts, shape language,
   size relative to a known reference (the main character's height is usually the best ruler), position relative to
   other objects, and the frames where it is best seen. Measure sizes and positions from several frames, and check
   that they agree.
4. **Character or subject sheet:** parts, proportions, colors, materials, and how each part moves (primary motion,
   secondary motion).
5. **Motion log:** speeds, gait (stride, cadence), pauses, jumps (takeoff, apex, landing times), and the props it
   interacts with, with times. Note where the timing is uneven (pauses, settling), since that is easy to miss.
6. **Camera log per beat:** position relative to the subject (behind, above, side; distance as subject heights),
   framing (subject size and position in frame), tilt, how it moves between beats (follows, holds, pulls back,
   rushes in), and an estimate of the field of view.
7. **Light and palette:** sun direction in frame terms, key, fill and shadow colors, sky gradient, fog or haze, and
   sampled sRGB values for the main surfaces (character parts, ground, vegetation, rock, sky top and horizon).
8. **Style notes:** the look (toon, stylized PBR, clay), edge softness, saturation, grade, bloom, depth of field.
9. **What you cannot reproduce exactly,** and the substitute you propose for each (section 9 decides).

For each difficult mechanism, add one row to the breakdown. Describe a measurement someone else could repeat in the same frame.

| Moment in the supplied clip | Observation to record | Implementation to inspect | Comparison to make |
|---|---|---|---|
| First clear view of a solid entering another layer | Screen position of the overlap and which edge disappears | Nearest-hit selection, silhouette or layer masks | Flat IDs beside the reference crop immediately before and after entry |
| Highlight, glow or apparent color change | Whether it follows the subject, light or screen as the camera moves | Local material mask, optical response or post pass | Freeze pose, vary the suspected driver, then compare the real time sequence |
| Repeating movement, hold, cut or loop seam | Frame of onset, peak, release and any intentional discontinuity | Time mapping and the affected object's transform or field | Short strip centered on that transition with each render paired to its reference timestamp |
| Background that changes with camera travel | Relative shift of one near and one far landmark | Camera projection, procedural coordinates and depth ordering | Overlay both paths through the shot and inspect where they diverge |

Use rows matching the footage. Record uncertain causes as hypotheses. A single projected image can support several different depths, scales or lighting setups. Choose a consistent reconstruction and test it against another frame when available.

## 2. Goal and priorities

The shot should read clearly in motion. Preserve requested features, the sequence of actions, framing, camera movement and light direction. Judge dense detail by its coverage, parallax and behavior at the delivery size. A distant forest can use clustered forms if they survive a moving comparison. A foreground branch crossing the subject needs accurate occlusion.

## 3. Comparison tools

Reuse available tools. Build only missing diagnostics needed by the shot in a scratch folder.

- **Frame viewer:** renders the bundle at chosen times, a crop or zoom of them, and a live mode with an fps readout.
- **Side-by-side:** the reference frame and the render at the same time, full frame or the same crop.
- **Pixel measurement:** mean RGB and 10/50/90 percentiles over a cropped region in both images, filtered by a simple
  class test (green-dominant for grass and foliage, red over green over blue for soil).
- **Probe:** raw animation signals (subject root, feet, camera, props) sampled densely over time, flagging jumps and
  kinks, so every motion change can be shown to be smooth, or to have only the kinks that are physical (takeoff,
  contact).
- **Position readout:** world positions of the subject, camera and key props at given times, read back as floats.
  Use it to reason about framing in numbers instead of by eye.
- **Diff and bench:** before/after image difference per beat, and a median frame time per beat, for any change that
  should not alter the look.

**Test the comparison before trusting it.** Mean colour per region can match while the picture is wrong: a flat grey
frame with the measured patch colours painted on passes a colour-only check.

- Test a layout check by shifting the subject while preserving its colors. Test a timing check by offsetting a moving sequence by several frames. A static shot needs no motion test.
- Track subject bounds and key landmarks in normalized screen coordinates. Compare occlusion order and contact timing. Separate errors in the camera from errors in the model by tracking a stationary background feature.
- Compare a full frame, a matched crop and a short synchronized loop. Keep the same display transform and exposure. Record the timestamp of the largest remaining mismatch.

## 4. Scene construction

- **Model.** Choose from the measured shot. For sculpted solids, start with `templates/raymarch-sdf.glsl` and its distance/material contract. For a graphic animation, separate the 2D masks and composite in layer order. For a landscape, follow a heightfield example and add solid or volume intersections as required. For a cloud shot, trace the density interval. State which intersections, fields or layers determine each major occlusion. Keep the final implementation single-pass.
- **Scale:** the main subject's height is 1 unit unless the breakdown says otherwise. Place everything from the
  measured relative positions, then tune against the side-by-sides.
- **Bounds and LOD.** Enclose every animated pose, displacement and blend margin. Skip a group only when a conservative bound proves it cannot affect the query. Compare with culling disabled at the pose extremes, including shadows. Filter distant detail using the projected footprint.

- **Vegetation and ground cover:** near the camera, real clumps (a traced shell over the ground, for example);
  farther out, shading with patches and streaks. Flowers, bushes and trees are built from their parts (section 0).
- **Static data.** Hoist ray-invariant work out of the march. Bake values only when their inputs are fixed. Recheck placement after changing terrain or animation controls.

- Assemble from the library by name (`python3 scripts/glsl_tools.py search <words>`). Never paste or re-derive
  library code, and respect the skill's hard rules (no sine hashes, float literals, NaN guards, no `dFdx` in loops).

## 5. Animation

- Use the reference timebase. For looping clips use `T = mod(iTime + START_TIME, LOOP)`. For one-shot clips clamp to the shot duration. Preserve intentional cuts, holds and fixed cameras. Where the subject calls for analytic motion, use keyed speeds integrated exactly,
  foot planting by phase, closed-form springs for secondary motion, ballistic arcs for jumps and props, and a camera
  follow solved in closed form. Evaluate the subject state once per pixel before marching, not inside `map`.
- Key the timeline to the breakdown: speed keys (time, speed, cadence), event times (jumps, contacts, interactions),
  and camera holds per beat. A pause on the reference (settling on a ledge, gathering for a jump) is part of the
  timing; reproduce it.
- Props that interact with the subject (balls, doors, ropes) are keyed relative to the subject, so retiming the
  subject keeps them in place.

## 6. Camera, light and atmosphere

- **Camera:** take framing, holds, cuts and motion from the camera log. Use a damped follow for tracked shots that show that behavior. Check framing numerically: subject height in frame and horizon line
  against the reference at every timeline row.
- **Light:** key direction and color from the breakdown, sky and bounce fill, shadow softness and ambient occlusion where visible.
- **Sky, clouds, haze, god rays, particles:** as the breakdown shows. Cheap 2D or analytic versions are fine where
  the reference treats them as background (section 9).
- **Pipeline:** linear lighting, exposure, a tonemapper chosen by comparing measured saturation with the reference,
  `linearToSrgb`, vignette if the reference has one, and `ditherTPDF`. Match the loop boundary directly. Use a fade only when the reference includes one.

## 7. Milestones

1. **Breakdown and tooling** (sections 1 and 3). Verify that the comparison detects a known error.
2. **Blockout and timeline:** stand-in shapes for everything, the subject moving through every beat, the camera
   following. Check every timeline row with `FREEZE_TIME` against the reference.
3. **Motion:** final gait, states, secondary motion, jumps and prop interactions. Prove smoothness with strips and the
   probe.
4. **Subject detail:** the sculpted character or subject, close-ups at 8 phases plus mid-action.
5. **Environment detail:** every object built from its parts, matched by side-by-side and measured color.
6. **Light, color and atmosphere:** matched by sampled pixels.
7. **Reference pass:** walk every timeline row and every object again, and fix the biggest remaining differences.
8. **Performance pass.** Replay a typical beat and the most expensive beat with the same timestamps, size and quality. Warm both versions. Isolate one cost, restore the complete render and check matched frames and moving edges after each change. Report median and p95 milliseconds, sample counts, renderer and timing source. See the [optimization prompt](optimize-shader.md) for the full procedure.

Use the applicable checks from section 0 throughout. Recheck earlier beats after changing shared geometry, light or timing.

## 8. Controls and deliverables

- **Controls at the top:** `DEBUG_MODE` (skill conventions, plus a timeline overlay, motion curves and raw motion
  signals), `AA`, toggles for expensive features, `START_TIME`, `FREEZE_TIME` (≥ 0 freezes on that time), and named
  constants for every art control (timing keys, speeds, camera offsets and holds, FOV, sun, palette, fog).
- **Deliverables:**
  - `<name>.glsl` (readable source calling library functions) and the bundled `<name>.out.glsl` from
    `python3 scripts/glsl_tools.py bundle <name>.glsl -o <name>.out.glsl`;
  - `python3 scripts/glsl_tools.py check <name>.out.glsl --standalone` passing, saying whether glslangValidator ran;
  - `REFERENCE.md` (section 1) and a README with a tuning guide, the simplifications and why, the section 0
    checklist marked passed, failed or untested with evidence, matched crops and per-beat timings when available.

## 9. Simplifications

Use the allowed omissions in the brief. Choose implementation details freely when they preserve the visible result and host limits. Keep features that define the shot, including focus, shadows or background action when they carry the story. Document approximations with the frame where they are most visible. If a required feature needs a different host or an additional pass, explain the conflict and ask before changing the requested deliverable.
