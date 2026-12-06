#!/usr/bin/env python3
"""Project 10 acceptance harness for procedural anisotropic 3D Gaussian splats.

Runs headless WebGL2 (Chromium/SwiftShader by default, or --chrome for hardware GPU) on
skills/shader-art-coding/templates/seed-head-splats.glsl and verifies:
  1. End-on rotation sweep (side hero -> end-on through the tuft): compares real-time Gaussian
     splats against the supersampled curve reference on identical strand positions for silhouette
     coverage, integrated alpha, and worst-frame luminance error.
  2. Near-plane crossing sweep: flies across NEAR_Z through the front filaments and measures
     per-splat giant quads, discarded splats, NaN/Inf counts, and rendered holes.
  3. Frame timing (p50 / p95 ms, resolution, WebGL2 adapter).
"""

from __future__ import annotations

import argparse
import base64
import json
import math
import re
import statistics
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "skills" / "shader-art-coding" / "scripts"))
import glsl_tools as gt  # noqa: E402

KNOBS = ("CAMERA_TILT", "CAMERA_DIST", "LIGHT_ANGLE", "MIN_FOOTPRINT", "EXPOSURE")


def prepare_shader(bundled: str, *, render_mode: int, debug_mode: int) -> str:
    src = re.sub(r"(#define\s+RENDER_MODE\s+)\d+", rf"\g<1>{render_mode}", bundled)
    src = re.sub(r"(#define\s+DEBUG_MODE\s+)\d+", rf"\g<1>{debug_mode}", src)
    for knob in KNOBS:
        src = re.sub(rf"const\s+float\s+{knob}\s*=\s*[0-9.]+\s*;", f"uniform float {knob};", src)
    return gt.SHADERTOY_PRELUDE + src + gt.MAIN_COMPLETE


def prepare_splat_diag_shader(bundled: str) -> str:
    head = bundled.split("void mainImage(", 1)[0]
    for knob in KNOBS:
        head = re.sub(rf"const\s+float\s+{knob}\s*=\s*[0-9.]+\s*;", f"uniform float {knob};", head)
    diag_main = """
void main() {
    int idx = int(gl_FragCoord.x);
    int filId = idx / SPLATS_PER_FILAMENT;
    int splatId = idx % SPLATS_PER_FILAMENT;
    if (filId >= NUM_FILAMENTS) {
        st_FragColor = vec4(-1.0, 0.0, 0.0, 0.0);
        return;
    }
    float tilt = CAMERA_TILT;
    float az = 0.20 * sin(iTime * 0.35);
    vec3 ta = vec3(0.0, 0.14, 0.0);
    vec3 dirCam = vec3(cos(tilt) * sin(az), sin(tilt), cos(tilt) * cos(az));
    vec3 ro = ta + dirCam * CAMERA_DIST;
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    float focal = fovToFocal(FOV_DEG);

    vec3 p0, p1, p2; float rRoot;
    evalFilamentControlPoints(filId, iTime, p0, p1, p2, rRoot);
    float s0 = float(splatId) / float(SPLATS_PER_FILAMENT);
    float s1 = float(splatId + 1) / float(SPLATS_PER_FILAMENT);
    vec3 tA, tB; float rA, rB;
    vec3 pA = evalFilamentPoint(p0, p1, p2, rRoot, s0, tA, rA);
    vec3 pB = evalFilamentPoint(p0, p1, p2, rRoot, s1, tB, rB);
    vec3 mu; vec3 tMid; float rMid; float segLen;
    mat3 cov3D = evalFilamentSplat(splatId, pA, pB, tA, tB, rA, rB, mu, tMid, rMid, segLen);

    float minVarPx = MIN_FOOTPRINT * MIN_FOOTPRINT;
    float maxRadiusPx = 2.0 * iResolution.y;
    vec2 centerPx; vec3 conic; float radiusPx; float viewDepth; float opacityComp;
    bool ok = splatProject2D(mu, cov3D, ro, cam, focal, iResolution.xy,
                             NEAR_Z, NEAR_FADE, minVarPx, maxRadiusPx,
                             centerPx, conic, radiusPx, viewDepth, opacityComp);

    bool nonFinite = isnan(centerPx.x) || isnan(centerPx.y) || isinf(centerPx.x) || isinf(centerPx.y)
                  || isnan(conic.x) || isnan(conic.y) || isnan(conic.z)
                  || isinf(conic.x) || isinf(conic.y) || isinf(conic.z)
                  || isnan(radiusPx) || isinf(radiusPx) || isnan(opacityComp) || isinf(opacityComp);
    float status = 0.0;
    if (nonFinite) status = 3.0;
    else if (!ok) status = 1.0;
    else if (radiusPx > 2.01 * iResolution.y) status = 2.0;

    st_FragColor = vec4(status, radiusPx, viewDepth, opacityComp);
}
"""
    return gt.SHADERTOY_PRELUDE + head + diag_main


PAGE_HTML = """<!doctype html><meta charset="utf-8"><canvas id="c"></canvas>
<script>
const canvas = document.getElementById('c');
const gl = canvas.getContext('webgl2', {antialias: false, preserveDrawingBuffer: true});
const VS = `#version 300 es
void main() { vec2 p = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2); gl_Position = vec4(2.0 * p - 1.0, 0.0, 1.0); }`;
let vs, progCache = {};

function compile(type, src) {
    const s = gl.createShader(type);
    gl.shaderSource(s, src);
    gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(s));
    return s;
}
function initGL() {
    if (!gl) throw Error('WebGL2 unavailable');
    gl.getExtension('EXT_color_buffer_float');
    vs = compile(gl.VERTEX_SHADER, VS);
    const dbg = gl.getExtension('WEBGL_debug_renderer_info');
    return dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
}
function buildProgram(name, fsSrc) {
    const fs = compile(gl.FRAGMENT_SHADER, fsSrc);
    const p = gl.createProgram();
    gl.attachShader(p, vs);
    gl.attachShader(p, fs);
    gl.linkProgram(p);
    gl.deleteShader(fs);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(p));
    progCache[name] = p;
}
function makeTarget(w, h, floatTex) {
    const tex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texStorage2D(gl.TEXTURE_2D, 1, floatTex ? gl.RGBA32F : gl.RGBA8, w, h);
    const fb = gl.createFramebuffer();
    gl.bindFramebuffer(gl.FRAMEBUFFER, fb);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
    if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) throw Error('Incomplete FBO');
    return {tex, fb, w, h, floatTex};
}
function drawProgram(name, w, h, uniforms, target) {
    const p = progCache[name];
    gl.bindFramebuffer(gl.FRAMEBUFFER, target ? target.fb : null);
    if (!target) { canvas.width = w; canvas.height = h; }
    gl.viewport(0, 0, w, h);
    gl.useProgram(p);
    for (const [k, v] of Object.entries(uniforms)) {
        const loc = gl.getUniformLocation(p, k);
        if (!loc) continue;
        if (k === 'iFrame') gl.uniform1i(loc, v);
        else if (Array.isArray(v)) gl['uniform' + v.length + 'f'](loc, ...v);
        else gl.uniform1f(loc, v);
    }
    gl.drawArrays(gl.TRIANGLES, 0, 3);
}
function readFloat(target) {
    gl.bindFramebuffer(gl.FRAMEBUFFER, target.fb);
    const buf = new Float32Array(target.w * target.h * 4);
    gl.readPixels(0, 0, target.w, target.h, gl.RGBA, gl.FLOAT, buf);
    if (gl.getError() !== gl.NO_ERROR) throw Error('WebGL readPixels failed');
    return Array.from(buf);
}
window.runPairEval = function(w, h, uniforms, totalSplats) {
    const fbo = makeTarget(w, h, true);
    const diagFbo = makeTarget(totalSplats, 1, true);
    const u = Object.assign({iResolution: [w, h, 1], iTime: 0.0, iFrame: 0}, uniforms);

    drawProgram('splat_beauty', w, h, u, fbo);
    const splatRGB = readFloat(fbo);
    drawProgram('splat_alpha', w, h, u, fbo);
    const splatMask = readFloat(fbo);

    drawProgram('ref_beauty', w, h, u, fbo);
    const refRGB = readFloat(fbo);
    drawProgram('ref_alpha', w, h, u, fbo);
    const refMask = readFloat(fbo);

    drawProgram('splat_diag', totalSplats, 1, u, diagFbo);
    const diag = readFloat(diagFbo);

    gl.deleteTexture(fbo.tex); gl.deleteFramebuffer(fbo.fb);
    gl.deleteTexture(diagFbo.tex); gl.deleteFramebuffer(diagFbo.fb);

    const n = w * h;
    let nanPixels = 0, splatSil = 0, refSil = 0, splatIntA = 0, refIntA = 0;
    let lumDiffSum = 0, lumDiffSqSum = 0, holeStrict = 0, holeCore = 0;
    for (let i = 0; i < n; i++) {
        const j = i * 4;
        const sr = splatRGB[j], sg = splatRGB[j + 1], sb = splatRGB[j + 2];
        const rr = refRGB[j], rg = refRGB[j + 1], rb = refRGB[j + 2];
        const sa = splatMask[j], ss = splatMask[j + 1], st = splatMask[j + 2];
        const ra = refMask[j], rs = refMask[j + 1], rt = refMask[j + 2];
        if (!isFinite(sr) || !isFinite(sg) || !isFinite(sb) || !isFinite(st) ||
            !isFinite(rr) || !isFinite(rg) || !isFinite(rb) || !isFinite(rt)) {
            nanPixels++;
            continue;
        }
        if (st > 0.02) splatSil++;
        if (rt > 0.02) refSil++;
        splatIntA += sa;
        refIntA += ra;
        const sl = 0.2126 * sr + 0.7152 * sg + 0.0722 * sb;
        const rl = 0.2126 * rr + 0.7152 * rg + 0.0722 * rb;
        const dl = sl - rl;
        lumDiffSum += Math.abs(dl);
        lumDiffSqSum += dl * dl;
        if (ra > 0.30 && rs < 0.5 && st < 0.015) holeStrict++;
        if (ra > 0.55 && rs < 0.5 && st < 0.02) holeCore++;
    }

    let validSplats = 0, discardedSplats = 0, giantQuads = 0, nonFiniteSplats = 0;
    for (let i = 0; i < totalSplats; i++) {
        const st = diag[i * 4];
        if (st === 0) validSplats++;
        else if (st === 1) discardedSplats++;
        else if (st === 2) giantQuads++;
        else if (st === 3) nonFiniteSplats++;
    }

    return {
        nanPixels,
        splatCoverage: splatSil / n,
        refCoverage: refSil / n,
        splatIntegratedAlpha: splatIntA,
        refIntegratedAlpha: refIntA,
        alphaRelError: Math.abs(splatIntA - refIntA) / Math.max(refIntA, 1e-6),
        meanLumError: lumDiffSum / n,
        rmsLumError: Math.sqrt(lumDiffSqSum / n),
        holeStrict,
        holeCore,
        totalSplats,
        validSplats,
        discardedSplats,
        giantQuads,
        nonFiniteSplats
    };
};
window.renderPng = function(progName, w, h, uniforms) {
    const u = Object.assign({iResolution: [w, h, 1], iTime: 0.0, iFrame: 0}, uniforms);
    drawProgram(progName, w, h, u, null);
    return canvas.toDataURL('image/png');
};
window.benchProgram = function(progName, w, h, uniforms, samples) {
    const u = Object.assign({iResolution: [w, h, 1], iTime: 0.0, iFrame: 0}, uniforms);
    const px = new Uint8Array(4);
    const times = [];
    for (let i = -5; i < samples; i++) {
        const t0 = performance.now();
        drawProgram(progName, w, h, u, null);
        gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px);
        if (i >= 0) times.push(performance.now() - t0);
    }
    return times;
};
</script>"""


def summarize_ms(values: list[float]) -> dict[str, float]:
    s = sorted(values)
    return {
        "p50_ms": round(statistics.median(s), 2),
        "p95_ms": round(s[math.ceil(0.95 * len(s)) - 1], 2),
    }


def save_png(data_url: str, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(base64.b64decode(data_url.split(",", 1)[1]))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--width", type=int, default=480)
    parser.add_argument("--height", type=int, default=270)
    parser.add_argument("--bench-width", type=int, default=640)
    parser.add_argument("--bench-height", type=int, default=360)
    parser.add_argument("--samples", type=int, default=25)
    parser.add_argument("--chrome", action="store_true", help="use desktop Chrome hardware GPU")
    parser.add_argument("--save-dir", type=Path, default=None, help="optional directory for verification PNGs")
    args = parser.parse_args()

    lib = gt.Library()
    tpl = (ROOT / "skills/shader-art-coding/templates/seed-head-splats.glsl").read_text(encoding="utf-8")
    m_fil = re.search(r"const\s+int\s+NUM_FILAMENTS\s*=\s*(\d+)\s*;", tpl)
    m_spl = re.search(r"const\s+int\s+SPLATS_PER_FILAMENT\s*=\s*(\d+)\s*;", tpl)
    total_splats = int(m_fil.group(1)) * int(m_spl.group(1))
    bundled = gt.bundle_source(lib, tpl, keep_docs=False)

    programs = {
        "splat_beauty": prepare_shader(bundled, render_mode=0, debug_mode=0),
        "splat_alpha": prepare_shader(bundled, render_mode=0, debug_mode=5),
        "splat_ellipses": prepare_shader(bundled, render_mode=0, debug_mode=1),
        "splat_cost": prepare_shader(bundled, render_mode=0, debug_mode=4),
        "splat_split": prepare_shader(bundled, render_mode=0, debug_mode=6),
        "ref_beauty": prepare_shader(bundled, render_mode=1, debug_mode=0),
        "ref_alpha": prepare_shader(bundled, render_mode=1, debug_mode=5),
        "splat_diag": prepare_splat_diag_shader(bundled),
    }

    base_u = {
        "CAMERA_TILT": 0.22,
        "CAMERA_DIST": 2.55,
        "LIGHT_ANGLE": 0.72,
        "MIN_FOOTPRINT": 0.42,
        "EXPOSURE": 1.18,
    }

    with sync_playwright() as pw:
        browser = (
            pw.chromium.launch(channel="chrome", headless=False)
            if args.chrome
            else pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        )
        page = browser.new_page()
        page.set_content(PAGE_HTML)
        adapter = page.evaluate("initGL()")
        for name, src in programs.items():
            page.evaluate("([n, s]) => buildProgram(n, s)", [name, src])

        # 1. End-on rotation sweep
        tilt_angles = [0.22, 0.55, 0.90, 1.25, 1.55]
        end_on_results = []
        for tilt in tilt_angles:
            u = dict(base_u, CAMERA_TILT=tilt)
            res = page.evaluate("([w, h, u, n]) => runPairEval(w, h, u, n)", [args.width, args.height, u, total_splats])
            res["camera_tilt_rad"] = tilt
            end_on_results.append(res)

        # 2. Near-plane crossing sweep
        near_dists = [2.55, 1.35, 1.05, 0.80, 0.55, 0.35]
        near_results = []
        for dist in near_dists:
            u = dict(base_u, CAMERA_DIST=dist)
            res = page.evaluate("([w, h, u, n]) => runPairEval(w, h, u, n)", [args.width, args.height, u, total_splats])
            res["camera_dist"] = dist
            near_results.append(res)

        # 3. Frame timings
        splat_times = page.evaluate(
            "([n, w, h, u, s]) => benchProgram(n, w, h, u, s)",
            ["splat_beauty", args.bench_width, args.bench_height, base_u, args.samples],
        )
        ref_times = page.evaluate(
            "([n, w, h, u, s]) => benchProgram(n, w, h, u, s)",
            ["ref_beauty", args.bench_width, args.bench_height, base_u, min(args.samples, 12)],
        )

        # Optional screenshots for visual inspection
        if args.save_dir is not None:
            shots = [
                ("hero_splats.png", "splat_beauty", base_u),
                ("hero_ref.png", "ref_beauty", base_u),
                ("hero_split.png", "splat_split", base_u),
                ("hero_ellipses.png", "splat_ellipses", base_u),
                ("end_on_splats.png", "splat_beauty", dict(base_u, CAMERA_TILT=1.55)),
                ("end_on_ref.png", "ref_beauty", dict(base_u, CAMERA_TILT=1.55)),
                ("near_plane_splats.png", "splat_beauty", dict(base_u, CAMERA_DIST=0.70)),
                ("near_plane_cost.png", "splat_cost", dict(base_u, CAMERA_DIST=0.70)),
                ("macro_splats.png", "splat_beauty", dict(base_u, CAMERA_DIST=1.18, CAMERA_TILT=0.35)),
                ("backlit_splats.png", "splat_beauty", dict(base_u, LIGHT_ANGLE=2.95)),
            ]
            for fname, pname, u in shots:
                url = page.evaluate("([n, w, h, u]) => renderPng(n, w, h, u)", [pname, 640, 360, u])
                save_png(url, args.save_dir / fname)

        browser.close()

    worst_end_on_lum_err = max(r["rmsLumError"] for r in end_on_results)
    worst_end_on_mean_lum = max(r["meanLumError"] for r in end_on_results)
    worst_alpha_rel = max(r["alphaRelError"] for r in end_on_results)
    total_giant_quads = sum(r["giantQuads"] for r in end_on_results + near_results)
    total_non_finite = sum(r["nonFiniteSplats"] + r["nanPixels"] for r in end_on_results + near_results)
    total_holes_core = sum(r["holeCore"] for r in end_on_results + near_results)
    max_discarded_near = max(r["discardedSplats"] for r in near_results)

    summary = {
        "adapter": adapter,
        "eval_resolution": f"{args.width}x{args.height}",
        "bench_resolution": f"{args.bench_width}x{args.bench_height}",
        "timing": {
            "gaussian_splats": summarize_ms(splat_times),
            "supersampled_curves": summarize_ms(ref_times),
        },
        "end_on_summary": {
            "worst_rms_lum_error": round(worst_end_on_lum_err, 4),
            "worst_mean_lum_error": round(worst_end_on_mean_lum, 4),
            "worst_alpha_rel_error": round(worst_alpha_rel, 4),
        },
        "near_plane_summary": {
            "total_giant_quads": total_giant_quads,
            "max_discarded_splats": max_discarded_near,
            "total_core_holes": total_holes_core,
            "total_non_finite": total_non_finite,
        },
        "end_on_sweep": end_on_results,
        "near_plane_sweep": near_results,
    }
    print(json.dumps(summary, indent=2))

    failures = []
    if total_non_finite > 0:
        failures.append(f"non-finite pixels/splats: {total_non_finite}")
    if total_giant_quads > 0:
        failures.append(f"giant quads detected: {total_giant_quads}")
    if max_discarded_near == 0:
        failures.append("near-plane crossing did not discard any splats")
    if total_holes_core > 0:
        failures.append(f"core strand holes detected: {total_holes_core}")
    if worst_end_on_lum_err > 0.12:
        failures.append(f"worst end-on RMS luminance error too high: {worst_end_on_lum_err:.4f}")
    if worst_alpha_rel > 0.35:
        failures.append(f"integrated alpha relative error too high: {worst_alpha_rel:.4f}")

    if failures:
        print("FAIL:", "; ".join(failures), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
