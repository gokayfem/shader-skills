---
description: "Row of backlit cypresses on a ridge using projected-error LOD and root-anchored wind sway."
tags: [positive]
expected_outcome: "final.glsl renders a row of backlit cypresses with visible sky gaps, shared wind sway, projectedErrorPx LOD transition, and diagnostic debug modes; passes glsl_tools.py check with 0 errors."
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

Write a Shadertoy shader of a row of slender Mediterranean cypress trees standing along a gentle upland ridge, backlit by a low golden sun. Keep clear sky gaps between the trunks and tapered crowns so warm rim light and sky shine through, bend the trees in a steady breeze anchored at each root, and transition cleanly between explicit near boughs/foliage clusters and a simpler far crown silhouette using projected screen-space error so the silhouette does not pop or swim during camera motion. Include `#define DEBUG_MODE 0` with diagnostic views for the silhouette/coverage mask and the LOD transition / refinement weight. Save the finished, paste-ready shader as `final.glsl`.
