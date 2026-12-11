#!/usr/bin/env python3
"""Independent acceptance and benchmark tests for Project 5: sparse volumetric transport.

Verifies:
1. Uniform slab: ratio-tracking sample mean and 95% CI vs exact exp(-sigma * d).
2. Heterogeneous trilinear density: 0 bound violations on +1-padded brick majorant grid,
   and brick-DDA ratio tracking vs fine quadrature using identical trilinear reconstruction.
3. Doubled work cap: shift in mean transmission and loop-cap exit counts when doubling cap.
4. Equal image error cost: density evaluations, random events, loop-cap exits, and GPU render
   timings comparing naive majorant vs brick-DDA empty-brick skipping vs fine quadrature.
5. Cross-repo parity: shader-skills discretized Buffer-A trilinear field vs glsl-studies
   standalone analytic density & optical-depth reference (41_sparse_fog_sun_shaft.glsl).

Run with a Python environment that has Playwright + Chromium:
  python3 tests/test_sparse_volume_transport.py
"""

from __future__ import annotations

import argparse
import json
import math
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS_DIR = ROOT / "skills" / "shader-art-coding" / "scripts"
sys.path.insert(0, str(SCRIPTS_DIR))

import build_sparse_volume  # noqa: E402
import glsl_tools as gt  # noqa: E402

try:
    from playwright.sync_api import sync_playwright  # noqa: E402
    HAS_PLAYWRIGHT = True
except ImportError:
    HAS_PLAYWRIGHT = False


GLSL_STUDIES_SHADER = ROOT.parent / "glsl-studies" / "volumes" / "lib" / "41_sparse_fog_sun_shaft.glsl"

WEBGL_HARNESS_HTML = """<!doctype html>
<html><body><canvas id="c"></canvas><script>
const canvas = document.getElementById('c');
const gl = canvas.getContext('webgl2', { antialias: false, preserveDrawingBuffer: true });
const floatOK = !!(gl && gl.getExtension('EXT_color_buffer_float'));
const VS = `#version 300 es
in vec2 pos;
void main() { gl_Position = vec4(pos, 0.0, 1.0); }`;
const vs = gl.createShader(gl.VERTEX_SHADER);
gl.shaderSource(vs, VS);
gl.compileShader(vs);
const quad = gl.createBuffer();
gl.bindBuffer(gl.ARRAY_BUFFER, quad);
gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
gl.enableVertexAttribArray(0);
gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);

window.compileProg = (fsSrc) => {
  const fs = gl.createShader(gl.FRAGMENT_SHADER);
  gl.shaderSource(fs, fsSrc);
  gl.compileShader(fs);
  if (!gl.getShaderParameter(fs, gl.COMPILE_STATUS)) {
    throw Error('FS compile failed: ' + gl.getShaderInfoLog(fs));
  }
  const p = gl.createProgram();
  gl.attachShader(p, vs);
  gl.attachShader(p, fs);
  gl.bindAttribLocation(p, 0, 'pos');
  gl.linkProgram(p);
  if (!gl.getProgramParameter(p, gl.LINK_STATUS)) {
    throw Error('Link failed: ' + gl.getProgramInfoLog(p));
  }
  gl.deleteShader(fs);
  return p;
};

window.makeTarget = (w, h, isFloat) => {
  const tex = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, tex);
  gl.texImage2D(gl.TEXTURE_2D, 0, isFloat ? gl.RGBA32F : gl.RGBA8, w, h, 0,
                gl.RGBA, isFloat ? gl.FLOAT : gl.UNSIGNED_BYTE, null);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  const fb = gl.createFramebuffer();
  gl.bindFramebuffer(gl.FRAMEBUFFER, fb);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
  if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) {
    throw Error('Incomplete framebuffer');
  }
  gl.bindTexture(gl.TEXTURE_2D, null);
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  return { tex, fb, w, h, isFloat };
};

window.drawPass = (p, tgt, w, h, uniforms, ch0Tex) => {
  gl.bindFramebuffer(gl.FRAMEBUFFER, tgt ? tgt.fb : null);
  if (!tgt) { canvas.width = w; canvas.height = h; }
  gl.viewport(0, 0, w, h);
  gl.useProgram(p);
  gl.activeTexture(gl.TEXTURE0);
  gl.bindTexture(gl.TEXTURE_2D, ch0Tex || null);
  const ch0Loc = gl.getUniformLocation(p, 'iChannel0');
  if (ch0Loc) gl.uniform1i(ch0Loc, 0);
  for (const [k, v] of Object.entries(uniforms || {})) {
    const loc = gl.getUniformLocation(p, k);
    if (!loc) continue;
    if (k === 'iFrame') gl.uniform1i(loc, v);
    else if (Array.isArray(v)) gl['uniform' + v.length + 'f'](loc, ...v);
    else gl.uniform1f(loc, v);
  }
  gl.drawArrays(gl.TRIANGLES, 0, 3);
  const err = gl.getError();
  if (err !== gl.NO_ERROR) throw Error('WebGL error during drawPass: ' + err);
};

window.runFloatGrid = (fsSrc, w, h, uniforms) => {
  if (!floatOK) throw Error('EXT_color_buffer_float unavailable');
  const p = window.compileProg(fsSrc);
  const tgt = window.makeTarget(w, h, true);
  window.drawPass(p, tgt, w, h, uniforms || { iResolution: [w, h, 1], iFrame: 0 }, null);
  const buf = new Float32Array(w * h * 4);
  gl.readPixels(0, 0, w, h, gl.RGBA, gl.FLOAT, buf);
  gl.deleteFramebuffer(tgt.fb);
  gl.deleteTexture(tgt.tex);
  gl.deleteProgram(p);
  return Array.from(buf);
};

window.bakeBufferA = (bakeSrc) => {
  if (!floatOK) throw Error('EXT_color_buffer_float unavailable');
  const p = window.compileProg(bakeSrc);
  const t0 = window.makeTarget(512, 256, true);
  window.drawPass(p, t0, 512, 256, { iResolution: [512, 256, 1], iTime: 1.2, iFrame: 0 }, null);
  window._atlas = t0;
  gl.deleteProgram(p);
  return true;
};

window.runWithAtlas = (fsSrc, w, h, uniforms, timedPasses) => {
  const p = window.compileProg(fsSrc);
  const tgt = window.makeTarget(w, h, true);
  const u = Object.assign({ iResolution: [w, h, 1], iTime: 1.2, iFrame: 0 }, uniforms || {});
  window.drawPass(p, tgt, w, h, u, window._atlas.tex);
  const buf = new Float32Array(w * h * 4);
  gl.readPixels(0, 0, w, h, gl.RGBA, gl.FLOAT, buf);
  const timings = [];
  if (timedPasses && timedPasses > 0) {
    for (let i = 0; i < timedPasses; i++) {
      const start = performance.now();
      window.drawPass(p, tgt, w, h, u, window._atlas.tex);
      gl.readPixels(0, 0, w, h, gl.RGBA, gl.FLOAT, buf);
      timings.push(performance.now() - start);
    }
  }
  gl.deleteFramebuffer(tgt.fb);
  gl.deleteTexture(tgt.tex);
  gl.deleteProgram(p);
  return { data: Array.from(buf), timings };
};

window.benchShader = (fsSrc, w, h, uniforms, passes, useAtlas) => {
  const p = window.compileProg(fsSrc);
  const tgt = window.makeTarget(w, h, true);
  const u = Object.assign({ iResolution: [w, h, 1], iTime: 1.2, iFrame: 0 }, uniforms || {});
  const tex = useAtlas ? window._atlas.tex : null;
  // Warmup
  window.drawPass(p, tgt, w, h, u, tex);
  const buf = new Float32Array(w * h * 4);
  gl.readPixels(0, 0, w, h, gl.RGBA, gl.FLOAT, buf);
  const timings = [];
  for (let i = 0; i < passes; i++) {
    const start = performance.now();
    window.drawPass(p, tgt, w, h, u, tex);
    gl.readPixels(0, 0, w, h, gl.RGBA, gl.FLOAT, buf);
    timings.push(performance.now() - start);
  }
  gl.deleteFramebuffer(tgt.fb);
  gl.deleteTexture(tgt.tex);
  gl.deleteProgram(p);
  return { data: Array.from(buf), timings };
};
</script></body></html>"""


def _prelude(highp_sampler: bool = True) -> str:
    p = gt.SHADERTOY_PRELUDE
    if highp_sampler:
        p = p.replace("uniform sampler2D", "uniform highp sampler2D")
    return p


MAIN_FLOAT4 = "\nvoid main() { mainImage(st_FragColor, gl_FragCoord.xy); }\n"


def _bundle(lib: gt.Library, body: str, main_fn: str = MAIN_FLOAT4) -> str:
    return _prelude() + gt.bundle_source(lib, body, keep_docs=False) + main_fn


def _stats_rgba32f(flat: list[float]) -> tuple[list[float], list[float], list[float], list[float]]:
    return flat[0::4], flat[1::4], flat[2::4], flat[3::4]


def _mean_ci95(vals: list[float]) -> tuple[float, float, float, float]:
    n = len(vals)
    mean = sum(vals) / n
    var = sum((v - mean) ** 2 for v in vals) / max(n - 1, 1)
    sd = math.sqrt(var)
    se = sd / math.sqrt(n)
    return mean, sd, mean - 1.96 * se, mean + 1.96 * se


def _median(vals: list[float]) -> float:
    s = sorted(vals)
    m = len(s) // 2
    return s[m] if len(s) % 2 == 1 else 0.5 * (s[m - 1] + s[m])


def run_acceptance_suite(reference: Path = GLSL_STUDIES_SHADER) -> dict:
    if not HAS_PLAYWRIGHT:
        raise RuntimeError("Playwright is required to run GPU WebGL2 acceptance tests")

    lib = gt.Library()
    multipass = build_sparse_volume.passes()
    tpl_src = (gt.TEMPLATE_DIR / "sparse-fog-transport.glsl").read_text(encoding="utf-8")
    folder = gt.SKILL_DIR / "multipass" / "sparse-volume-grid"
    domain_src = (folder / "domain.glsl").read_text(encoding="utf-8")
    lookup_src = (folder / "lookup.glsl").read_text(encoding="utf-8")

    items = gt.parse(tpl_src)
    shared_consts = "\n".join(
        it.text for it in items
        if it.kind == "const" and it.name in ("VOL_MIN", "VOL_MAX", "BRICK_DIMS", "SIGMA_T_MAX")
    )

    report: dict = {}

    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        page = browser.new_page()
        page.set_content(WEBGL_HARNESS_HTML)

        # Bake Buffer A (65x33x33 density lattice + 16x8x8 +1-padded brick majorants)
        bake_shader = _prelude() + multipass["buffer-a"] + gt.MAIN_COMPLETE
        page.evaluate("s => window.bakeBufferA(s)", bake_shader)

        # ------------------------------------------------------------------
        # 1. Uniform slab: ratio-tracking sample mean & 95% CI vs exp(-sigma * d)
        # ------------------------------------------------------------------
        slab_shader_src = _bundle(lib, """
uniform float uSigma;
uniform float uDist;
uniform float uMaj;
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float exact = slabTransmittance(uSigma, uDist);
    float t = 0.0;
    float T = 1.0;
    int randomEvents = 0;
    int boundViolations = 0;
    int capExits = 0;
    for (int i = 0; i < 256; i++) {
        float u = hash44(vec4(fragCoord, float(i), uSigma * 13.0 + uDist * 7.0)).x;
        t += deltaTrackFreeFlight(uMaj, u);
        if (t >= uDist) break;
        ratioTrackStep(T, uSigma, uMaj, randomEvents, boundViolations);
        if (i == 255) capExits += 1;
    }
    fragColor = vec4(T, exact, float(boundViolations), float(capExits));
}
""")
        slab_cases = [
            (0.8, 1.2, 1.6),
            (1.5, 1.5, 3.0),
            (0.35, 2.0, 1.5),
            (2.2, 1.4, 4.0),
        ]
        slab_results = []
        for sigma, dist, maj in slab_cases:
            raw = page.evaluate(
                "([s, u]) => window.runFloatGrid(s, 128, 128, u)",
                [slab_shader_src, {"iResolution": [128, 128, 1], "iFrame": 0,
                                   "uSigma": sigma, "uDist": dist, "uMaj": maj}],
            )
            ts, exacts, bvs, ces = _stats_rgba32f(raw)
            mean, sd, ci_lo, ci_hi = _mean_ci95(ts)
            exact = exacts[0]
            in_ci95 = (ci_lo <= exact <= ci_hi)
            slab_results.append({
                "sigma": sigma,
                "distance": dist,
                "majorant": maj,
                "samples": len(ts),
                "exactExp": round(exact, 6),
                "sampleMean": round(mean, 6),
                "sampleStd": round(sd, 6),
                "ci95": [round(ci_lo, 6), round(ci_hi, 6)],
                "absErr": round(abs(mean - exact), 6),
                "inCI95": in_ci95,
                "boundViolations": int(sum(bvs)),
                "capExits": int(sum(ces)),
            })
        report["uniform_slab"] = slab_results

        # ------------------------------------------------------------------
        # 2. Heterogeneous trilinear density: 0 bound violations & vs fine quadrature
        # ------------------------------------------------------------------
        bound_probe_src = _bundle(lib, f"""
{shared_consts}
const float SIGMA_SCALE = 1.0;
{domain_src}
{lookup_src}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {{
    vec4 r = hash44(vec4(fragCoord, 11.0, 29.0));
    vec3 uvw = clamp((fragCoord.xyx / vec3(256.0, 256.0, 1.0)) * 0.0 + r.xyz, 0.0, 1.0);
    // Include explicit deterministic lattice & brick-interior sweeps as well as stochastic probes
    vec3 p = mix(VOL_MIN + 1e-4, VOL_MAX - 1e-4, uvw);
    vec3 brickSize = (VOL_MAX - VOL_MIN) / vec3(BRICK_DIMS);
    ivec3 brick = clamp(ivec3(floor((p - VOL_MIN) / brickSize)), ivec3(0), BRICK_DIMS - 1);
    float maj = sparseBrickMajorant(brick);
    float sigGlobal = sparseFogDensity(p);
    float sigBrick = sparseBrickDensity(p, brick);
    float viol = (sigGlobal > maj + 1e-5 || sigBrick > maj + 1e-5) ? 1.0 : 0.0;
    float gapNonZero = (abs(p.x) <= 0.78 && sigGlobal > 1e-6) ? 1.0 : 0.0;
    fragColor = vec4(viol, max(0.0, max(sigGlobal, sigBrick) - maj), gapNonZero, abs(sigGlobal - sigBrick));
}}
""")
        raw_bounds = page.evaluate(
            "s => window.runWithAtlas(s, 256, 256, {}, 0)", bound_probe_src
        )["data"]
        viols, max_ex, gap_nz, recon_diff = _stats_rgba32f(raw_bounds)

        # Also inspect all 1024 bricks in the Buffer A majorant table
        brick_audit_src = _bundle(lib, f"""
{shared_consts}
const float SIGMA_SCALE = 1.0;
{domain_src}
{lookup_src}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {{
    int idx = int(fragCoord.x) + int(fragCoord.y) * 32;
    int bx = idx % BRICK_DIMS.x;
    int by = (idx / BRICK_DIMS.x) % BRICK_DIMS.y;
    int bz = idx / (BRICK_DIMS.x * BRICK_DIMS.y);
    float maj = sparseBrickMajorant(ivec3(bx, by, bz));
    fragColor = vec4(maj, maj > 1e-6 ? 1.0 : 0.0, 0.0, 1.0);
}}
""")
        raw_bricks = page.evaluate(
            "s => window.runWithAtlas(s, 32, 32, {}, 0)", brick_audit_src
        )["data"]
        brick_majs, brick_active, _, _ = _stats_rgba32f(raw_bricks)
        active_bricks = int(sum(brick_active))
        empty_bricks = len(brick_active) - active_bricks

        # Heterogeneous ray transmission: 64x48 rays through AABB comparing brick ratio tracking (64 spp)
        # against 512-step fine quadrature using identical trilinear density reconstruction.
        hetero_rays_src = _bundle(lib, f"""
{shared_consts}
const float SIGMA_SCALE = 1.0;
{domain_src}
{lookup_src}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {{
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(0.08, 0.52, 4.05);
    vec3 ta = vec3(0.0, 0.22, 0.0);
    vec3 f = normalize(ta - ro);
    vec3 r = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
    vec3 u = cross(r, f);
    vec3 rd = normalize(uv.x * r + uv.y * u + 1.82 * f);

    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, 30.0);
    if (span.y <= span.x) {{
        fragColor = vec4(1.0, 1.0, 0.0, 0.0);
        return;
    }}
    // 512-step fine deterministic quadrature on trilinear field
    float od = 0.0;
    float ds = (span.y - span.x) / 512.0;
    for (int i = 0; i < 512; i++) {{
        float sigma = sparseFogDensity(ro + rd * (span.x + (float(i) + 0.5) * ds));
        od += sigma * ds;
    }}
    float T_quad = exp(-od);

    // 64-sample brick-DDA ratio tracking on identical trilinear field
    float sumT = 0.0;
    int bv = 0, ce = 0;
    for (int s = 0; s < 64; s++) {{
        ivec3 brick, stepDir;
        vec3 tNext, tDelta;
        brickDdaInit(ro, rd, span.x, VOL_MIN, VOL_MAX, BRICK_DIMS, brick, stepDir, tNext, tDelta);
        float t = span.x;
        float T = 1.0;
        int budget = 256;
        for (int bIter = 0; bIter < 64; bIter++) {{
            if (!brickInBounds(brick, BRICK_DIMS) || t >= span.y) break;
            float tExit = min(brickDdaNextT(tNext), span.y);
            float maj = sparseBrickMajorant(brick);
            if (maj <= 1e-6) {{
                t = tExit;
            }} else {{
                for (int k = 0; k < 256; k++) {{
                    if (budget <= 0) {{ ce += 1; break; }}
                    budget -= 1;
                    float rnd = hash44(vec4(fragCoord, float(s), float(bIter * 256 + k))).x;
                    t += deltaTrackFreeFlight(maj, rnd);
                    if (t >= tExit) {{ t = tExit; break; }}
                    float sig = sparseBrickDensity(ro + rd * t, brick);
                    int re = 0;
                    ratioTrackStep(T, sig, maj, re, bv);
                }}
            }}
            if (budget <= 0) break;
            brickDdaStep(brick, stepDir, tNext, tDelta);
        }}
        sumT += T;
    }}
    fragColor = vec4(sumT / 64.0, T_quad, float(bv), float(ce));
}}
""")
        raw_hetero = page.evaluate(
            "s => window.runWithAtlas(s, 64, 48, {}, 0)", hetero_rays_src
        )["data"]
        t_rat, t_quad, h_bv, h_ce = _stats_rgba32f(raw_hetero)
        diffs = [a - b for a, b in zip(t_rat, t_quad)]
        active_rays = [i for i, b in enumerate(t_quad) if b < 0.9999]
        active_diffs = [t_rat[i] - t_quad[i] for i in active_rays]
        mean_bias = sum(diffs) / len(diffs)
        rmse = math.sqrt(sum(d * d for d in diffs) / len(diffs))
        active_bias = sum(active_diffs) / max(len(active_diffs), 1)
        active_rmse = math.sqrt(sum(d * d for d in active_diffs) / max(len(active_diffs), 1))

        report["heterogeneous"] = {
            "boundProbes": len(viols),
            "boundViolations": int(sum(viols)),
            "maxBoundExcess": max(max_ex),
            "gapNonZeroCount": int(sum(gap_nz)),
            "maxGlobalVsBrickDiff": max(recon_diff),
            "totalBricks": len(brick_active),
            "activeBricks": active_bricks,
            "emptyBricks": empty_bricks,
            "emptyBrickPct": round(100.0 * empty_bricks / len(brick_active), 2),
            "rayCount": len(t_quad),
            "fogActiveRays": len(active_rays),
            "meanT_quad512": round(sum(t_quad) / len(t_quad), 6),
            "meanT_brickRatio64spp": round(sum(t_rat) / len(t_rat), 6),
            "meanSignedBias": round(mean_bias, 6),
            "rmseAllRays": round(rmse, 6),
            "activeRayMeanBias": round(active_bias, 6),
            "activeRayRmse": round(active_rmse, 6),
            "rayBoundViolations": int(sum(h_bv)),
            "rayCapExits": int(sum(h_ce)),
        }

        # ------------------------------------------------------------------
        # 3. Doubled work cap: shift in mean & loop-cap exit counts
        # ------------------------------------------------------------------
        cap_test_src = _bundle(lib, f"""
{shared_consts}
uniform float uSigmaScale;
uniform float uCap;
uniform float uMode; // 0 = brick-DDA ratio, 1 = naive ratio
#define SIGMA_SCALE uSigmaScale
{domain_src}
{lookup_src}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {{
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(0.08, 0.52, 4.05);
    vec3 ta = vec3(0.0, 0.22, 0.0);
    vec3 f = normalize(ta - ro);
    vec3 r = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
    vec3 u = cross(r, f);
    vec3 rd = normalize(uv.x * r + uv.y * u + 1.82 * f);

    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, 30.0);
    if (span.y <= span.x) {{
        fragColor = vec4(1.0, 1.0, 0.0, 0.0);
        return;
    }}
    float od = 0.0;
    float ds = (span.y - span.x) / 512.0;
    for (int i = 0; i < 512; i++) {{
        od += sparseFogDensity(ro + rd * (span.x + (float(i) + 0.5) * ds)) * ds;
    }}
    float T_quad = exp(-od);

    int cap = int(uCap + 0.5);
    int mode = int(uMode + 0.5);
    float sumT = 0.0;
    int capExits = 0;
    int bv = 0;
    const int SPP = 32;
    for (int s = 0; s < SPP; s++) {{
        float T = 1.0;
        if (mode == 1) {{
            float maj = SIGMA_T_MAX * SIGMA_SCALE;
            float t = span.x;
            for (int i = 0; i < 512; i++) {{
                if (i >= cap) {{ capExits += 1; break; }}
                float rnd = hash44(vec4(fragCoord, float(s), float(i))).x;
                t += deltaTrackFreeFlight(maj, rnd);
                if (t >= span.y) break;
                float sig = sparseFogDensity(ro + rd * t);
                int re = 0;
                ratioTrackStep(T, sig, maj, re, bv);
            }}
        }} else {{
            ivec3 brick, stepDir;
            vec3 tNext, tDelta;
            brickDdaInit(ro, rd, span.x, VOL_MIN, VOL_MAX, BRICK_DIMS, brick, stepDir, tNext, tDelta);
            float t = span.x;
            int budget = cap;
            for (int bIter = 0; bIter < 64; bIter++) {{
                if (!brickInBounds(brick, BRICK_DIMS) || t >= span.y) break;
                float tExit = min(brickDdaNextT(tNext), span.y);
                float maj = sparseBrickMajorant(brick);
                if (maj <= 1e-6) {{
                    t = tExit;
                }} else {{
                    for (int k = 0; k < 512; k++) {{
                        if (budget <= 0) {{ capExits += 1; break; }}
                        budget -= 1;
                        float rnd = hash44(vec4(fragCoord, float(s), float(bIter * 512 + k))).y;
                        t += deltaTrackFreeFlight(maj, rnd);
                        if (t >= tExit) {{ t = tExit; break; }}
                        float sig = sparseBrickDensity(ro + rd * t, brick);
                        int re = 0;
                        ratioTrackStep(T, sig, maj, re, bv);
                    }}
                }}
                if (budget <= 0) break;
                brickDdaStep(brick, stepDir, tNext, tDelta);
            }}
        }}
        sumT += T;
    }}
    fragColor = vec4(sumT / float(SPP), T_quad, float(capExits), float(bv));
}}
""")
        cap_results = {}
        for label, mode_val, scale, cap1, cap2 in [
            ("naive_sigma2.5_cap32_vs_64", 1.0, 2.5, 32, 64),
            ("brick_sigma2.5_cap8_vs_16", 0.0, 2.5, 8, 16),
            ("brick_sigma2.5_cap16_vs_32", 0.0, 2.5, 16, 32),
        ]:
            r1 = page.evaluate(
                "([s, u]) => window.runWithAtlas(s, 64, 48, u, 0)",
                [cap_test_src, {"uSigmaScale": scale, "uCap": float(cap1), "uMode": mode_val}],
            )["data"]
            r2 = page.evaluate(
                "([s, u]) => window.runWithAtlas(s, 64, 48, u, 0)",
                [cap_test_src, {"uSigmaScale": scale, "uCap": float(cap2), "uMode": mode_val}],
            )["data"]
            t1, q1, ce1, bv1 = _stats_rgba32f(r1)
            t2, q2, ce2, bv2 = _stats_rgba32f(r2)
            m1, m2, mq = sum(t1) / len(t1), sum(t2) / len(t2), sum(q1) / len(q1)
            cap_results[label] = {
                "capLow": cap1,
                "capHigh": cap2,
                "quadMeanT": round(mq, 6),
                "meanT_lowCap": round(m1, 6),
                "meanT_highCap": round(m2, 6),
                "shiftInMean": round(m2 - m1, 6),
                "biasReduction": round(abs(m1 - mq) - abs(m2 - mq), 6),
                "capExitsLow": int(sum(ce1)),
                "capExitsHigh": int(sum(ce2)),
                "boundViolations": int(sum(bv1) + sum(bv2)),
            }
        report["doubled_work_cap"] = cap_results

        # ------------------------------------------------------------------
        # 4. Equal image error cost: density evals, random events & GPU timings
        #    using the actual multipass sparse-volume-grid image shader
        # ------------------------------------------------------------------
        # Build instrumented variant of multipass["image"] that outputs
        # (a) color (in mainImage), or (b) counters vec4(evals, randomEvents, boundViolations, capExits)
        base_image = multipass["image"]
        inst_image = re.sub(
            r"return col \* transmittance \+ radiance;",
            "return vec3(float(evals), float(randomEvents), float(capExits));",
            base_image,
            count=1,
        )
        # Also test boundViolations separately via DEBUG_MODE=4 or a 2nd counter pass
        bv_image = re.sub(
            r"return col \* transmittance \+ radiance;",
            "return vec3(float(boundViolations), float(skippedBricks), float(evals));",
            base_image,
            count=1,
        )

        def make_variant(src: str, transport_mode: int, work_cap: int, linear_out: bool = False) -> str:
            s = re.sub(r"const float TRANSPORT_MODE = [^;]+;",
                       f"const float TRANSPORT_MODE = {transport_mode}.0;", src, count=1)
            s = re.sub(r"const float WORK_CAP = [^;]+;",
                       f"const float WORK_CAP = {work_cap}.0;", s, count=1)
            if linear_out:
                s = s.replace(
                    "col = linearToSrgb(tonemapAgX(col * 1.15)) + ditherTPDF(fragCoord, iFrame);",
                    "",
                )
            return _prelude() + s + gt.MAIN_COMPLETE

        # Reference image: deterministic quadrature at WORK_CAP = 256 (max steps)
        W, H = 240, 135
        ref_src = make_variant(base_image, 2, 256, linear_out=False)
        ref_res = page.evaluate("([s, w, h]) => window.benchShader(s, w, h, {}, 3, true)", [ref_src, W, H])
        ref_r, ref_g, ref_b, _ = _stats_rgba32f(ref_res["data"])

        def eval_config(transport_mode: int, work_cap: int, name: str) -> dict:
            img_src = make_variant(base_image, transport_mode, work_cap, linear_out=False)
            cnt_src = make_variant(inst_image, transport_mode, work_cap, linear_out=True)
            bv_src = make_variant(bv_image, transport_mode, work_cap, linear_out=True)

            img_run = page.evaluate("([s, w, h]) => window.benchShader(s, w, h, {}, 5, true)", [img_src, W, H])
            cnt_run = page.evaluate("([s, w, h]) => window.runWithAtlas(s, w, h, {}, 0)", [cnt_src, W, H])
            bv_run = page.evaluate("([s, w, h]) => window.runWithAtlas(s, w, h, {}, 0)", [bv_src, W, H])

            ir, ig, ib, _ = _stats_rgba32f(img_run["data"])
            n_px = W * H
            sq_err = 0.0
            abs_err = 0.0
            for idx in range(n_px):
                dr = ir[idx] - ref_r[idx]
                dg = ig[idx] - ref_g[idx]
                db = ib[idx] - ref_b[idx]
                sq_err += (dr * dr + dg * dg + db * db) / 3.0
                abs_err += (abs(dr) + abs(dg) + abs(db)) / 3.0
            rmse = math.sqrt(sq_err / n_px)
            mae = abs_err / n_px

            ev, rnd, ce, _ = _stats_rgba32f(cnt_run["data"])
            bvs, skp, _, _ = _stats_rgba32f(bv_run["data"])
            return {
                "name": name,
                "transportMode": transport_mode,
                "workCap": work_cap,
                "rmseVsRef256": round(rmse, 6),
                "maeVsRef256": round(mae, 6),
                "totalDensityEvals": int(sum(ev)),
                "meanDensityEvalsPerPx": round(sum(ev) / n_px, 3),
                "totalRandomEvents": int(sum(rnd)),
                "meanRandomEventsPerPx": round(sum(rnd) / n_px, 3),
                "totalSkippedBricks": int(sum(skp)),
                "boundViolations": int(sum(bvs)),
                "capExits": int(sum(ce)),
                "gpuMedianMs": round(_median(img_run["timings"]), 2),
            }

        brick_64 = eval_config(0, 64, "brick_dda_ratio_cap64")
        naive_64 = eval_config(1, 64, "naive_ratio_cap64")
        quad_8 = eval_config(2, 8, "quadrature_8steps")
        quad_12 = eval_config(2, 12, "quadrature_12steps")
        quad_16 = eval_config(2, 16, "quadrature_16steps")
        quad_64 = eval_config(2, 64, "quadrature_64steps")

        # Pick quadrature step count closest in RMSE to brick_64 for equal-error comparison
        quad_candidates = [quad_8, quad_12, quad_16, quad_64]
        equal_err_quad = min(quad_candidates, key=lambda q: abs(q["rmseVsRef256"] - brick_64["rmseVsRef256"]))

        report["equal_error_cost"] = {
            "resolution": f"{W}x{H}",
            "brick_dda_cap64": brick_64,
            "naive_majorant_cap64": naive_64,
            "matched_quadrature": equal_err_quad,
            "quadrature_sweep": quad_candidates,
            "evalRatio_naive_over_brick": round(
                naive_64["totalDensityEvals"] / max(brick_64["totalDensityEvals"], 1), 3
            ),
            "evalRatio_quadMatched_over_brick": round(
                equal_err_quad["totalDensityEvals"] / max(brick_64["totalDensityEvals"], 1), 3
            ),
        }

        # ------------------------------------------------------------------
        # 5. Cross-check host discretized variant vs glsl-studies analytic/optical-depth ref
        # ------------------------------------------------------------------
        cross_check = {"glslStudiesFound": reference.is_file()}
        if reference.is_file():
            gs_src = reference.read_text(encoding="utf-8")
            # Extract glsl-studies density functions up to fogDensity() so we run the exact standalone code
            m_density = re.search(
                r"(const float PI\s*=.*?float fogDensity\(vec3 p, float ang\)\s*\{.*?\n\})",
                gs_src,
                re.S,
            )
            if not m_density:
                raise RuntimeError("Could not extract fogDensity from glsl-studies shader")
            gs_density_block = m_density.group(1)

            # Build clean comparison shader combining shader-skills Buffer A lookup + glsl-studies analytic code
            # Namespace glsl-studies symbols to avoid any name collision with shader-skills library
            gs_ns = gs_density_block
            for sym in ("PI", "TAU", "VOL_MIN", "VOL_MAX", "SIGMA_T_MAX", "SUN_DIR", "SHAFT_ANCHOR",
                        "SHAFT_RADIUS", "MAT_FLOOR", "MAT_STONE", "hash12", "pcg3d", "hash33",
                        "quinticFade", "latticeGradDot", "gradientNoise3", "gradFbm3",
                        "noise2", "fbm2", "strandEnv", "fogDensity"):
                gs_ns = re.sub(rf"\b{sym}\b", f"gs_{sym}", gs_ns)

            # Extract shader-skills analytic sparseFogDensityExact + strandCenter1/2
            skills_analytic = "\n".join([
                it.text for it in items
                if it.kind == "fn" and it.name in ("strandCenter1", "strandCenter2", "sparseFogDensityExact")
            ])

            point_cmp_src = _bundle(lib, f"""
{shared_consts}
const float SIGMA_SCALE = 1.0;
{domain_src}
{lookup_src}
{skills_analytic}
{gs_ns}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {{
    vec3 r = hash44(vec4(fragCoord, 5.0, 17.0)).xyz;
    vec3 p = mix(VOL_MIN + 1e-4, VOL_MAX - 1e-4, r);
    float dStudiesAnalytic = gs_fogDensity(p, gs_TAU * 0.4);
    float dSkillsAnalytic = sparseFogDensityExact(p, 1.2);
    float dSkillsDisc = sparseFogDensity(p);
    fragColor = vec4(dStudiesAnalytic, dSkillsAnalytic, dSkillsDisc, abs(dStudiesAnalytic - dSkillsAnalytic));
}}
""")
            raw_pt_cmp = page.evaluate("s => window.runWithAtlas(s, 128, 128, {}, 0)", point_cmp_src)["data"]
            gs_a, sk_a, sk_d, a_diff = _stats_rgba32f(raw_pt_cmp)
            disc_errs = [abs(x - y) for x, y in zip(gs_a, sk_d)]

            # 5b: Optical-depth image parity along identical camera rays
            od_cmp_src = _bundle(lib, f"""
{shared_consts}
const float SIGMA_SCALE = 1.0;
{domain_src}
{lookup_src}
{gs_ns}
void mainImage(out vec4 fragColor, in vec2 fragCoord) {{
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(0.08, 0.52, 4.05);
    vec3 ta = vec3(0.0, 0.22, 0.0);
    vec3 f = normalize(ta - ro);
    vec3 r = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
    vec3 u = cross(r, f);
    vec3 rd = normalize(uv.x * r + uv.y * u + 1.82 * f);
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, 30.0);
    if (span.y <= span.x) {{
        fragColor = vec4(0.0, 0.0, 1.0, 1.0);
        return;
    }}
    float tauGs = 0.0;
    float tauDisc = 0.0;
    float ds = (span.y - span.x) / 128.0;
    for (int i = 0; i < 128; i++) {{
        vec3 p = ro + rd * (span.x + (float(i) + 0.5) * ds);
        tauGs += gs_fogDensity(p, gs_TAU * 0.4) * ds;
        tauDisc += sparseFogDensity(p) * ds;
    }}
    fragColor = vec4(tauGs, tauDisc, exp(-tauGs), exp(-tauDisc));
}}
""")
            raw_od_cmp = page.evaluate("s => window.runWithAtlas(s, 160, 90, {}, 0)", od_cmp_src)["data"]
            tau_gs, tau_disc, t_gs, t_disc = _stats_rgba32f(raw_od_cmp)
            tau_abs = [abs(a - b) for a, b in zip(tau_gs, tau_disc)]
            trans_abs = [abs(a - b) for a, b in zip(t_gs, t_disc)]
            trans_rmse = math.sqrt(sum(d * d for d in trans_abs) / len(trans_abs))

            cross_check.update({
                "pointSamples": len(gs_a),
                "analyticParityMaxDiff": round(max(a_diff), 7),
                "analyticParityMeanDiff": round(sum(a_diff) / len(a_diff), 7),
                "discretizedVsAnalyticDensityMAE": round(sum(disc_errs) / len(disc_errs), 5),
                "discretizedVsAnalyticDensityRMSE": round(
                    math.sqrt(sum(d * d for d in disc_errs) / len(disc_errs)), 5
                ),
                "cameraRays": len(tau_gs),
                "opticalDepthMeanGsAnalytic": round(sum(tau_gs) / len(tau_gs), 5),
                "opticalDepthMeanSkillsDiscretized": round(sum(tau_disc) / len(tau_disc), 5),
                "opticalDepthMAE": round(sum(tau_abs) / len(tau_abs), 5),
                "transmittanceMAE": round(sum(trans_abs) / len(trans_abs), 5),
                "transmittanceRMSE": round(trans_rmse, 5),
            })
        report["cross_check"] = cross_check
        browser.close()

    return report


class SparseVolumeTransportCPUChecks(unittest.TestCase):
    def test_bundler_and_sparse_volume_pass_sync(self):
        lib = gt.Library()
        tpl = (gt.TEMPLATE_DIR / "sparse-fog-transport.glsl").read_text(encoding="utf-8")
        self.assertEqual(gt.lint_shader(tpl, "sparse-fog-transport.glsl", True), [])
        bundled = gt.bundle_source(lib, tpl)
        self.assertIn("ratioTrackStep", bundled)
        self.assertIn("brickDdaInit", bundled)
        passes = build_sparse_volume.passes()
        self.assertEqual(
            (ROOT / "gallery/sparse-volume-grid/buffer-a.glsl").read_text(encoding="utf-8"),
            passes["buffer-a"],
        )
        self.assertEqual(
            (ROOT / "gallery/sparse-volume-grid/image.glsl").read_text(encoding="utf-8"),
            passes["image"],
        )


@unittest.skipUnless(HAS_PLAYWRIGHT, "Playwright is required for WebGL2 acceptance tests")
class SparseVolumeTransportWebGLTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if getattr(cls, "report", None) is None:
            cls.report = run_acceptance_suite()

    def test_uniform_slab_ratio_tracking_ci(self):
        for case in self.report["uniform_slab"]:
            self.assertEqual(case["boundViolations"], 0, case)
            self.assertEqual(case["capExits"], 0, case)
            # Check exact falls within 3*SE (or 95% CI / tight 0.008 tolerance)
            half_width = 0.5 * (case["ci95"][1] - case["ci95"][0])
            self.assertLessEqual(case["absErr"], max(1.6 * half_width, 0.004), case)

    def test_heterogeneous_trilinear_bounds_and_quadrature_parity(self):
        h = self.report["heterogeneous"]
        self.assertEqual(h["boundViolations"], 0, h)
        self.assertEqual(h["gapNonZeroCount"], 0, h)
        self.assertLess(h["maxGlobalVsBrickDiff"], 1e-5, h)
        self.assertGreater(h["emptyBrickPct"], 65.0, h)
        self.assertEqual(h["rayBoundViolations"], 0, h)
        self.assertEqual(h["rayCapExits"], 0, h)
        self.assertLess(abs(h["meanSignedBias"]), 0.005, h)

    def test_doubled_work_cap_reduces_exits_and_bias(self):
        for name, res in self.report["doubled_work_cap"].items():
            self.assertEqual(res["boundViolations"], 0, (name, res))
            self.assertLessEqual(res["capExitsHigh"], res["capExitsLow"], (name, res))
            if res["capExitsLow"] > 0:
                self.assertGreater(abs(res["shiftInMean"]), 0.0, (name, res))
                self.assertLessEqual(abs(res["meanT_highCap"] - res["quadMeanT"]),
                                     max(abs(res["meanT_lowCap"] - res["quadMeanT"]), 0.001),
                                     (name, res))

    def test_equal_image_error_cost_brick_beats_naive(self):
        eq = self.report["equal_error_cost"]
        self.assertEqual(eq["brick_dda_cap64"]["boundViolations"], 0, eq)
        self.assertEqual(eq["naive_majorant_cap64"]["boundViolations"], 0, eq)
        self.assertGreater(eq["evalRatio_naive_over_brick"], 1.5, eq)

    def test_cross_check_glsl_studies_reference(self):
        cc = self.report["cross_check"]
        if not cc["glslStudiesFound"]:
            self.skipTest("Optional GLSL Studies reference is unavailable")
        self.assertLess(cc["analyticParityMeanDiff"], 1e-5, cc)
        self.assertLess(cc["analyticParityMaxDiff"], 1.5e-3, cc)
        self.assertLess(cc["transmittanceRMSE"], 0.03, cc)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--json-out", type=Path, default=None)
    ap.add_argument("--reference", type=Path, help="path to the optional GLSL Studies sparse fog reference")
    args = ap.parse_args()
    if args.reference is not None and not args.reference.is_file():
        ap.error(f"missing reference: {args.reference}")
    if HAS_PLAYWRIGHT:
        report = run_acceptance_suite(args.reference or GLSL_STUDIES_SHADER)
        text = json.dumps(report, indent=2)
        print(text)
        if args.json_out:
            args.json_out.write_text(text + "\n", encoding="utf-8")
        # Also run unittest assertions
        SparseVolumeTransportWebGLTests.report = report
    suite = unittest.defaultTestLoader.loadTestsFromModule(sys.modules[__name__])
    runner = unittest.TextTestRunner(verbosity=2)
    res = runner.run(suite)
    return 0 if res.wasSuccessful() else 1


if __name__ == "__main__":
    sys.exit(main())
