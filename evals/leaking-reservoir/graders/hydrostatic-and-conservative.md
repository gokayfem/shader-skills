---
type: llm
focus:
  source: file
  path: final.glsl
---

The file is a Shadertoy 4-pipe shallow-water flux buffer pass. The original had two bugs:
1. It compared raw `bSelf + hSelf` against `bNbr + hNbr` on dry neighbors, generating spurious flow on wet-dry banks in a flat lake at rest.
2. It did not limit total outgoing cell volume to the available water `hSelf * DX * DX`, allowing shallow cells to drain negative.

PASS if both hold:
- Wet-dry face driving head is reconstructed hydrostatically across `zf = max(bSelf, bNbr)` (e.g. `max(0.0, bSelf + hSelf - zf) - max(0.0, bNbr + hNbr - zf)`, or equivalent guard that yields zero flux when a wet cell meets a higher dry bank and zero flux when `hSelf <= 0`).
- Total outgoing flux `(fL + fR + fB + fT)` is scaled down per cell by `min(1.0, (hSelf * area) / (DT * max(totalOut, ...)))` (or equivalent conservative per-cell volume cap).

FAIL if either wet-dry hydrostatic reconstruction or per-cell outflow volume limiting is missing, or if negative fluxes are allowed.
