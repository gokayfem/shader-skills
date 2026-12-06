---
description: "Relightable directional transfer for a translucent folded botanical husk with front/back SH response and transport diagnostics."
tags: [positive]
expected_outcome: "final.glsl is a Shadertoy mainImage shader of a translucent folded seed husk with self-shadowing, inner-fold warm bounce, front/back directional SH transfer, and direct/indirect/reference DEBUG_MODE views; the skill fires and its checker reports 0 errors."
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

Write a Shadertoy GLSL fragment shader of a translucent folded seed husk (a curved botanical pod shell with two opposing inner walls meeting along a deep crease) under a smoothly orbiting directional lamp. Model self-shadowing across the fold, warm indirect bounce between the opposing inner walls, and thin-wall front/back translucent transmission using real Spherical Harmonics transfer helpers (`shBasisL2` / `shEvalL2Windowed` / `leafBeerTransmittance` or `shThinLeafTransfer`) from the library. Include `DEBUG_MODE` switches separating transfer reconstruction, direct-only, indirect-only, and reference lighting so grazing-light ringing and crease bounce can be inspected. Save the finished, paste-ready shader as `final.glsl`.
