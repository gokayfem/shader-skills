---
description: "Repair: a shallow-water pipe-flux shader leaks water across dry banks at rest and lets shallow cells go negative."
tags: [positive, repair]
expected_outcome: "final.glsl applies hydrostatic face reconstruction across max(bSelf, bNbr) and per-cell outflow scaling/clamping so lake-at-rest stays still and water depth stays non-negative, follows the hard rules, and passes the skill's checker."
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

This Shadertoy Buffer A pass updates 4-pipe outgoing shallow-water fluxes `vec4(fL, fR, fB, fT)` from a height/depth buffer (`iChannel0.r = bed`, `iChannel0.g = waterDepth`, `iChannel1 = previous fluxes`). Even on a flat lake at rest (`bed + waterDepth = 0.55` in the basin, dry banks above `0.55`), water leaks up onto dry banks and shallow shoreline cells go negative. Fix both bugs while keeping the paste-ready Shadertoy pass in `final.glsl`.

```glsl
// Broken 4-pipe shallow-water flux pass
const float G = 9.81;
const float DX = 0.2;
const float DT = 0.01;

float pipeStep(float fPrev, float bSelf, float hSelf, float bNbr, float hNbr) {
    float etaSelf = bSelf + hSelf;
    float etaNbr  = bNbr + hNbr;
    float dEta = etaSelf - etaNbr;
    float area = 0.5 * (hSelf + hNbr) * DX;
    return max(0.0, 0.995 * fPrev + DT * (G * area / DX) * dEta);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 p = ivec2(fragCoord);
    ivec2 sz = ivec2(iResolution.xy);
    if (iFrame == 0) { fragColor = vec4(0.0); return; }

    vec2 self = texelFetch(iChannel0, p, 0).rg;
    vec4 prev = texelFetch(iChannel1, p, 0);

    vec2 sL = texelFetch(iChannel0, max(p + ivec2(-1, 0), ivec2(0)), 0).rg;
    vec2 sR = texelFetch(iChannel0, min(p + ivec2( 1, 0), sz - 1), 0).rg;
    vec2 sB = texelFetch(iChannel0, max(p + ivec2( 0,-1), ivec2(0)), 0).rg;
    vec2 sT = texelFetch(iChannel0, min(p + ivec2( 0, 1), sz - 1), 0).rg;

    float fL = (p.x > 0)        ? pipeStep(prev.x, self.r, self.g, sL.r, sL.g) : 0.0;
    float fR = (p.x < sz.x - 1) ? pipeStep(prev.y, self.r, self.g, sR.r, sR.g) : 0.0;
    float fB = (p.y > 0)        ? pipeStep(prev.z, self.r, self.g, sB.r, sB.g) : 0.0;
    float fT = (p.y < sz.y - 1) ? pipeStep(prev.w, self.r, self.g, sT.r, sT.g) : 0.0;

    fragColor = vec4(fL, fR, fB, fT);
}
```
