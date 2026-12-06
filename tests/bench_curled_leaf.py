#!/usr/bin/env python3
"""Project 3 acceptance benchmark for relightable curled-leaf transfer.

Runs:
  1. Procedural curled-leaf transport bake & basis comparison on strictly held-out
     light directions (>= 8 deg separation) and held-out camera angles:
       - Fixed-budget reference (128 hemisphere rays) vs separate higher-sample
         reference (512 rays) to quantify the reference noise floor.
       - Coarse 8x8 proxy bounce baseline vs real SH order 2 (raw & windowed)
         vs SH order 3 & order 4 vs factorized lamp-direction x surface residual.
       - Bright grazing-light negative-lobe / ringing diagnostics and crease peak error.
       - Packed byte counts and accuracy-per-byte efficiency comparison.
  2. Live WebGL2 benchmark on gallery/studies.html#curled-leaf-transfer (headless Chromium):
       - One-time GPU bake time of the 512x64 RGBA16F front/back SH atlas.
       - Warm frame timings (ms) across transfer reconstruction (SH-L2, SH-L3, coarse)
         vs directly integrated reference (24-ray) at 800x450.
       - Visual sanity and non-zero/finite atlas verification across camera & lamp angles.

Writes build/curled-leaf-benchmark.json and exits non-zero if any acceptance check fails.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "skills" / "shader-art-coding" / "scripts"))

import numpy as np  # noqa: E402
import bake_curled_leaf as baker  # noqa: E402


def benchmark_webgl_viewer(use_metal: bool = False, width: int = 800) -> dict:
    """Measure live WebGL2 bake cost, warm frame ms, and mode behavior in Chromium."""
    from playwright.sync_api import sync_playwright

    launch_args = (
        ["--use-gl=angle", "--use-angle=metal", "--ignore-gpu-blocklist"]
        if use_metal
        else ["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"]
    )
    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=launch_args)
        page = browser.new_page()
        errors: list[str] = []
        page.on("pageerror", lambda err: errors.append(str(err)))
        page.goto((ROOT / "gallery/studies.html").as_uri() + "#curled-leaf-transfer")
        page.wait_for_function("element('error').textContent || image !== null")
        err_text = page.locator("#error").inner_text()
        assert not err_text, f"viewer error: {err_text}"
        page.click("#play")
        page.select_option("#size", str(width))

        atlas = page.evaluate("""() => {
            const t0 = performance.now();
            draw(buffer, targets[0], null, 0);
            const t = targets[0];
            const px = new Float32Array(t.w * t.h * 4);
            gl.bindFramebuffer(gl.FRAMEBUFFER, t.fb);
            gl.readPixels(0, 0, t.w, t.h, gl.RGBA, gl.FLOAT, px);
            const bakeMs = performance.now() - t0;
            if (gl.getError() !== gl.NO_ERROR) throw Error('Atlas readback error');
            let finite = true, frontSum = 0, backSum = 0;
            const half = (t.h / 2) * t.w * 4;
            for (let i = 0; i < px.length; i += 4) {
                if (!Number.isFinite(px[i]) || !Number.isFinite(px[i+1]) || !Number.isFinite(px[i+2]) || !Number.isFinite(px[i+3])) finite = false;
                const mag = Math.abs(px[i]) + Math.abs(px[i+1]) + Math.abs(px[i+2]) + Math.abs(px[i+3]);
                if (i < half) frontSum += mag; else backSum += mag;
            }
            return {
                width: t.w, height: t.h, packedBytesFP16: t.w * t.h * 8,
                bakeMs: +bakeMs.toFixed(2), finite,
                frontEnergy: +(frontSum / (half / 4)).toFixed(4),
                backEnergy: +(backSum / (half / 4)).toFixed(4),
                renderer: gl.getParameter(gl.RENDERER)
            };
        }""")
        assert atlas["finite"] and atlas["frontEnergy"] > 0.05 and atlas["backEnergy"] > 0.05, atlas

        # Measure warm median frame ms for each transport mode at Hero & Grazing lights
        mode_names = {
            0: "transfer_sh2",
            1: "direct_only",
            2: "indirect_only",
            3: "reference_24ray",
            4: "coarse_proxy_8x8",
            5: "transfer_sh3",
        }
        timings = {}
        means = {}
        for mode_id, label in mode_names.items():
            page.select_option("#mode", str(mode_id))
            res = page.evaluate("""() => {
                time = 1.2;
                parameters.LAMP_ANGLE = 0.0;
                parameters.LAMP_POWER = 2.2;
                parameters.CAMERA_ARC = 0.72;
                parameters.SH_WINDOW = 1.0;
                // Warm up 6 frames and sync GPU clocks/pipeline before timing
                const probe = new Uint8Array(4);
                for (let w = 0; w < 6; w++) {
                    show();
                    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, probe);
                }
                const samples = [];
                for (let i = 0; i < 7; i++) {
                    const t0 = performance.now();
                    show();
                    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, probe);
                    samples.push(performance.now() - t0);
                }
                samples.sort((a, b) => a - b);
                const px = new Uint8Array(canvas.width * canvas.height * 4);
                gl.readPixels(0, 0, canvas.width, canvas.height, gl.RGBA, gl.UNSIGNED_BYTE, px);
                let s = 0;
                for (let i = 0; i < px.length; i += 4) s += px[i] + px[i+1] + px[i+2];
                return {medianMs: +samples[3].toFixed(2), meanRGB: +(s / (3 * canvas.width * canvas.height)).toFixed(2)};
            }""")
            timings[label] = res["medianMs"]
            means[label] = res["meanRGB"]

        # Verify grazing lamp + held-out camera responsiveness
        page.select_option("#mode", "0")
        diff_check = page.evaluate("""() => {
            function snap(la, ca, sw) {
                time = 1.2; parameters.LAMP_ANGLE = la; parameters.LAMP_POWER = 3.6;
                parameters.CAMERA_ARC = ca; parameters.SH_WINDOW = sw;
                show();
                const px = new Uint8Array(canvas.width * canvas.height * 4);
                gl.readPixels(0, 0, canvas.width, canvas.height, gl.RGBA, gl.UNSIGNED_BYTE, px);
                return px;
            }
            const a = snap(0.0, 0.72, 1.0);
            const b = snap(1.03, 0.72, 1.0);
            const c = snap(1.03, -0.95, 1.0);
            const d = snap(1.03, 0.72, 0.75);
            const mad = (x, y) => {
                let s = 0; for (let i = 0; i < x.length; i += 4) s += Math.abs(x[i]-y[i])+Math.abs(x[i+1]-y[i+1])+Math.abs(x[i+2]-y[i+2]);
                return +(s / (3 * canvas.width * canvas.height)).toFixed(3);
            };
            return {lampMoveMAD: mad(a, b), cameraMoveMAD: mad(b, c), shWindowMAD: mad(b, d)};
        }""")
        assert diff_check["lampMoveMAD"] > 0.5, diff_check
        assert diff_check["cameraMoveMAD"] > 1.0, diff_check
        assert diff_check["shWindowMAD"] > 0.05, diff_check
        assert not errors, errors
        browser.close()

    return {
        "backend": "angle-metal" if use_metal else "swiftshader",
        "renderSize": f"{width}x{width * 9 // 16}",
        "atlas": atlas,
        "warmMedianMs": timings,
        "meanRGB": means,
        "responsiveness": diff_check,
        "speedupTransferVsRef": round(timings["reference_24ray"] / max(timings["transfer_sh2"], 0.05), 2),
    }


def verify_acceptance(baker_report: dict, webgl_report: dict | None) -> list[str]:
    """Assert Project 3 acceptance criteria; return list of any failures."""
    failures: list[str] = []
    if baker_report["split"]["min_angular_separation_deg"] < 8.0:
        failures.append("train/test angular separation < 8 deg")
    nf = baker_report["reference_noise_floor"]
    models = baker_report["total_transfer_models"]
    if nf["total_rmse"] >= 0.05 * models["sh_order2_raw"]["heldout_surface_rmse"]:
        failures.append(f"reference noise floor too high: {nf['total_rmse']}")
    if not (models["sh_order2_raw"]["heldout_surface_rmse"] < models["coarse_proxy_8x8"]["heldout_surface_rmse"]):
        failures.append("SH-L2 did not beat coarse 8x8 proxy on held-out surface RMSE")
    if not (models["sh_order3"]["heldout_surface_rmse"] < models["sh_order2_raw"]["heldout_surface_rmse"]):
        failures.append("SH-L3 did not beat SH-L2 on held-out surface RMSE")
    if not (models["sh_order4"]["heldout_surface_rmse"] < models["sh_order3"]["heldout_surface_rmse"]):
        failures.append("SH-L4 did not beat SH-L3 on held-out surface RMSE")
    if models["sh_order2_raw"]["grazing_min_raw_lobe"] >= 0.0:
        failures.append("grazing test failed to expose SH-L2 negative lobes")
    if models["sh_order2_windowed"]["grazing_min_raw_lobe"] <= models["sh_order2_raw"]["grazing_min_raw_lobe"]:
        failures.append("SH-L2 windowing failed to reduce negative grazing lobes")
    dec = baker_report["learned_residual_decision"]
    if dec["ship_residual"]:
        if not (dec["achrom6_rmse_reduction_per_extra_kb"] > dec["sh3_rmse_reduction_per_extra_kb"]):
            failures.append("learned residual flagged to ship without beating SH-L3 per byte")
    if webgl_report is not None:
        if webgl_report["speedupTransferVsRef"] < 2.0:
            failures.append(f"live WebGL transfer speedup too small: {webgl_report['speedupTransferVsRef']}x")
    return failures


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--skip-webgl", action="store_true")
    ap.add_argument("--metal", action="store_true", help="Use ANGLE Metal GPU instead of SwiftShader")
    ap.add_argument("--width", type=int, default=800)
    ap.add_argument("--nu", type=int, default=32)
    ap.add_argument("--nv", type=int, default=32)
    ap.add_argument("--ref-samples", type=int, default=128)
    ap.add_argument("--hi-samples", type=int, default=512)
    ap.add_argument("--out-dir", type=Path, default=None)
    args = ap.parse_args()

    with np.errstate(divide="ignore", over="ignore", invalid="ignore"):
        baker_report = baker.run_benchmark(
            nu=args.nu,
            nv=args.nv,
            n_train=72,
            n_test=24,
            n_ref_samples=args.ref_samples,
            n_hi_samples=args.hi_samples,
            out_dir=args.out_dir,
        )

    webgl_report = None if args.skip_webgl else benchmark_webgl_viewer(use_metal=args.metal, width=args.width)
    failures = verify_acceptance(baker_report, webgl_report)
    out = {"baker": baker_report, "webgl": webgl_report, "failures": failures}
    build_dir = ROOT / "build"
    build_dir.mkdir(exist_ok=True)
    (build_dir / "curled-leaf-benchmark.json").write_text(json.dumps(out, indent=2), encoding="utf-8")
    print(json.dumps(out, indent=2))
    if failures:
        print("ACCEPTANCE FAILURES:", failures, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
