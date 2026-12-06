#!/usr/bin/env python3
"""Acceptance test and benchmark suite for Project 8: Mesh-to-distance-field baking with an error budget.

Sweeps 32^3, 64^3, and 128^3 grids, subvoxel offsets, and grazing rays on procedurally generated closed
oriented triangle meshes (closed torus and hollow thin-walled seed capsule), verifies dual inside/outside
sign consistency (angle-weighted pseudonormals vs 3-axis ray parity vs generalized winding number), compares
naive vs conservative+refined sphere tracing, verifies expected failure on a wall thinner than one voxel,
characterizes 2D JFA slice error against exact 2D distance, and measures GPU WebGL2 bake/render timings.

Run:
  python3 tests/check_mesh_sdf.py [--save-json build/mesh-sdf-results.json] [--require-gpu]
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "skills" / "shader-art-coding" / "scripts"))

import bake_mesh_sdf as bms  # noqa: E402


# -------------------------------------------------------------------------------------- helpers


def _rms(arr: np.ndarray) -> float:
    return float(math.sqrt(float(np.mean(np.square(arr))))) if len(arr) else 0.0


def _grid_points(baked: bms.BakedSDF) -> np.ndarray:
    nx, ny, nz = baked.grid_dims
    xs = np.linspace(baked.bmin[0], baked.bmax[0], nx)
    ys = np.linspace(baked.bmin[1], baked.bmax[1], ny)
    zs = np.linspace(baked.bmin[2], baked.bmax[2], nz)
    gx, gy, gz = np.meshgrid(xs, ys, zs, indexing="ij")
    return np.stack([gx, gy, gz], axis=-1)


def _evaluate_baked(baked: bms.BakedSDF, analytic_fn, n_interp: int = 8192, seed: int = 123) -> dict:
    """Measure voxel-center and trilinear-interpolated world-space error + sign errors away from surface."""
    grid_pts = _grid_points(baked)
    ref_grid = analytic_fn(grid_pts)
    diff_grid = np.abs(baked.values - ref_grid)
    h = float(np.max(baked.voxel_spacing))

    away_grid = np.abs(ref_grid) > 0.5 * h
    voxel_sign_err = int(np.sum((baked.values[away_grid] < 0.0) != (ref_grid[away_grid] < 0.0)))

    rng = np.random.default_rng(seed)
    span = baked.bmax - baked.bmin
    # Keep random interpolated samples strictly inside the AABB (5%..95%) to test interior trilinear accuracy.
    pts = baked.bmin + span * rng.uniform(0.05, 0.95, size=(n_interp, 3))
    val_interp = bms.sample_trilinear(baked, pts)
    ref_interp = analytic_fn(pts)
    diff_interp = np.abs(val_interp - ref_interp)
    away_interp = np.abs(ref_interp) > 0.5 * h
    interp_sign_err = int(np.sum((val_interp[away_interp] < 0.0) != (ref_interp[away_interp] < 0.0)))

    return {
        "grid_dims": list(baked.grid_dims),
        "voxel_spacing": [round(float(v), 6) for v in baked.voxel_spacing],
        "bmin": [round(float(v), 6) for v in baked.bmin],
        "bmax": [round(float(v), 6) for v in baked.bmax],
        "bytes_f32": baked.bytes_f32,
        "bytes_f16": baked.bytes_f16,
        "bake_ms": round(baked.bake_ms, 2),
        "tri_count": baked.tri_count,
        "bvh_nodes": baked.bvh_nodes,
        "voxel_max_err": round(float(diff_grid.max()), 6),
        "voxel_rms_err": round(_rms(diff_grid), 6),
        "interp_max_err": round(float(diff_interp.max()), 6),
        "interp_rms_err": round(_rms(diff_interp), 6),
        "voxel_sign_errors_away_half_voxel": voxel_sign_err,
        "interp_sign_errors_away_half_voxel": interp_sign_err,
        "pseudo_parity_disagreements": baked.pseudo_parity_disagreements,
        "gwn_audit_disagreements": baked.gwn_audit_disagreements,
        "gwn_audit_count": baked.gwn_audit_count,
    }


def _make_torus_grazing_rays(major_r: float = 0.58, minor_r: float = 0.22) -> tuple[np.ndarray, np.ndarray]:
    """Build a dense bundle of oblique and grazing rays sweeping across the torus tube silhouettes."""
    ros = []
    rds = []
    # Grazing fan across upper tube silhouette (y around minor_r) and outer/inner rims
    for az in np.linspace(0.0, 1.5, 8):
        ca, sa = math.cos(az), math.sin(az)
        # Parallel rays crossing the torus at grazing y near +minor_r and grazing radial offsets
        for dy in np.linspace(-minor_r * 0.96, minor_r * 1.04, 24):
            for dr in np.linspace(-major_r - minor_r * 1.02, major_r + minor_r * 1.02, 24):
                ro = np.array([dr * ca - 2.4 * sa, dy, dr * sa + 2.4 * ca], dtype=np.float64)
                rd = np.array([sa, 0.0, -ca], dtype=np.float64)
                ros.append(ro)
                rds.append(rd)
    return np.asarray(ros, dtype=np.float64), np.asarray(rds, dtype=np.float64)


def _make_capsule_rays(half_h: float = 0.24, mid_r: float = 0.40, cut_y: float = 0.20) -> tuple[np.ndarray, np.ndarray]:
    """Build oblique camera + grazing rays hitting the thin-walled hollow seed capsule and its rolled rim."""
    ros = []
    rds = []
    for elev in (0.15, 0.45, 0.85):
        ro = np.array([0.0, 2.2 * math.sin(elev), 2.2 * math.cos(elev)], dtype=np.float64)
        target = np.array([0.0, -0.10, 0.0], dtype=np.float64)
        fwd = target - ro
        fwd /= np.linalg.norm(fwd)
        right = np.cross(fwd, np.array([0.0, 1.0, 0.0]))
        right /= np.linalg.norm(right)
        up = np.cross(right, fwd)
        for vy in np.linspace(-0.36, 0.36, 28):
            for vx in np.linspace(-0.36, 0.36, 28):
                rd = fwd + vx * right + vy * up
                rd /= np.linalg.norm(rd)
                ros.append(ro)
                rds.append(rd)
    return np.asarray(ros, dtype=np.float64), np.asarray(rds, dtype=np.float64)


def _compare_stepping(baked: bms.BakedSDF, analytic_fn, ro: np.ndarray, rd: np.ndarray) -> dict:
    """Compare naive forward unrefined stepping vs conservative+refined stepping against exact analytic ray hits."""
    h = float(np.max(baked.voxel_spacing))
    t_ref, _ = bms.raymarch_sdf_batch(analytic_fn, ro, rd, mode="refined", step_scale=0.95, voxel_size=0.0, refine_steps=8)
    eval_baked = lambda pts: bms.sample_trilinear(baked, pts)
    t_naive, steps_naive = bms.raymarch_sdf_batch(eval_baked, ro, rd, mode="naive", voxel_size=h)
    t_refin, steps_refin = bms.raymarch_sdf_batch(
        eval_baked, ro, rd, mode="refined", step_scale=0.75, voxel_size=h, refine_steps=6
    )

    hit_ref = t_ref > 0.0
    n_ref = int(np.sum(hit_ref))
    # Count a miss if the ray failed to hit OR punched through by more than 1.5 voxels past the true surface.
    naive_miss = hit_ref & ((t_naive < 0.0) | (np.abs(t_naive - t_ref) > 1.5 * h))
    refin_miss = hit_ref & ((t_refin < 0.0) | (np.abs(t_refin - t_ref) > 1.5 * h))

    both_naive = hit_ref & (t_naive > 0.0)
    both_refin = hit_ref & (t_refin > 0.0)
    return {
        "total_rays": int(len(ro)),
        "analytic_hits": n_ref,
        "naive_missed_or_punchthrough": int(np.sum(naive_miss)),
        "refined_missed_or_punchthrough": int(np.sum(refin_miss)),
        "naive_raw_misses": int(np.sum(hit_ref & (t_naive < 0.0))),
        "refined_raw_misses": int(np.sum(hit_ref & (t_refin < 0.0))),
        "naive_hit_rms_err": round(_rms(t_naive[both_naive] - t_ref[both_naive]), 6) if np.any(both_naive) else None,
        "refined_hit_rms_err": round(_rms(t_refin[both_refin] - t_ref[both_refin]), 6) if np.any(both_refin) else None,
        "naive_mean_steps": round(float(np.mean(steps_naive[hit_ref])), 2) if n_ref else 0.0,
        "refined_mean_steps": round(float(np.mean(steps_refin[hit_ref])), 2) if n_ref else 0.0,
    }


def _check_subvoxel_thin_wall_expected_failure() -> dict:
    """Explicit expected failure: bake a hollow capsule whose wall is thinner than one voxel (< 0.4 voxel)."""
    # At 32^3 over the capsule AABB (~1.36 span), voxel spacing h ~= 0.044. Use wall = 0.014 (~0.32 voxel).
    wall = 0.014
    v, f = bms.generate_hollow_capsule_mesh(wall_thickness=wall)
    baked = bms.bake_mesh_sdf(v, f, grid_dims=(32, 32, 32), padding=0.16)
    h = float(np.max(baked.voxel_spacing))
    ratio = wall / h
    assert ratio < 1.0, f"Expected sub-voxel wall ratio < 1.0, got {ratio}"

    analytic_fn = lambda pts: bms.analytic_hollow_capsule_sdf(pts, wall_thickness=wall)

    # Sample points right on the mid-surface of the thin wall (where analytic SDF == -0.5 * wall < 0).
    rng = np.random.default_rng(77)
    phi = rng.uniform(0.0, 2.0 * math.pi, size=2048)
    y = rng.uniform(-0.22, 0.18, size=2048)
    wall_pts = np.stack([0.40 * np.cos(phi), y, 0.40 * np.sin(phi)], axis=-1)
    ref_d = analytic_fn(wall_pts)
    assert np.all(ref_d < 0.0), "Wall mid-surface test points must be strictly inside the wall"
    samp_d = bms.sample_trilinear(baked, wall_pts)
    sign_collapsed = int(np.sum(samp_d >= 0.0))
    sign_collapse_frac = sign_collapsed / len(wall_pts)

    # Trace rays directly across the vertical thin wall from outside.
    ro, rd = _make_capsule_rays()
    t_ref, _ = bms.raymarch_sdf_batch(analytic_fn, ro, rd, mode="refined", step_scale=0.8, voxel_size=0.0, refine_steps=8)
    t_samp, _ = bms.raymarch_sdf_batch(
        lambda pts: bms.sample_trilinear(baked, pts), ro, rd, mode="refined", step_scale=0.6, voxel_size=h, refine_steps=6
    )
    hit_ref = t_ref > 0.0
    missed_wall = hit_ref & (t_samp < 0.0)
    missed_frac = float(np.sum(missed_wall)) / max(int(np.sum(hit_ref)), 1)

    detected = (sign_collapse_frac > 0.5) and (missed_frac > 0.25)
    assert detected, (
        f"Expected sub-voxel thin-wall failure to be detected, got "
        f"sign_collapse_frac={sign_collapse_frac:.3f}, missed_frac={missed_frac:.3f}"
    )
    return {
        "wall_thickness": wall,
        "voxel_spacing": round(h, 6),
        "wall_to_voxel_ratio": round(ratio, 3),
        "sign_collapsed_points": sign_collapsed,
        "tested_wall_points": len(wall_pts),
        "sign_collapse_fraction": round(sign_collapse_frac, 4),
        "analytic_wall_hits": int(np.sum(hit_ref)),
        "missed_wall_rays": int(np.sum(missed_wall)),
        "missed_wall_fraction": round(missed_frac, 4),
        "expected_failure_detected": detected,
    }


def _characterize_jfa_2d_slice() -> dict:
    """Characterize 2D JFA and JFA+1 slice error vs exact 2D cross-section SDF across 64^2, 128^2, 256^2."""
    span = 2.70
    origin = (-1.35, -0.75)
    results = []

    def _exact_slice(xy: np.ndarray) -> np.ndarray:
        # Matches multipass/jfa-2d-slice/common.glsl exact 2D Euclidean slice at SLICE_Z = 0.0, CUTAWAY = 0.0
        dx_t = xy[..., 0] - (-0.62)
        dy_t = xy[..., 1] - 0.56
        dt = np.abs(np.hypot(dx_t, dy_t) - 0.40) - 0.145

        qx = np.abs(xy[..., 0] - 0.58)
        qy = xy[..., 1] - 0.62
        d_rim = np.hypot(qx - 0.36, qy - 0.18)
        d_side = np.abs(qx - 0.36)
        d_bot = np.abs(np.hypot(qx, qy + 0.22) - 0.36)
        dc = np.where(qy >= 0.18, d_rim, np.where(qy >= -0.22, d_side, d_bot)) - 0.5 * 0.068
        return np.minimum(dt, dc)

    for res in (64, 128, 256):
        px_world = span / res
        xs = origin[0] + (np.arange(res, dtype=np.float64) + 0.5) * px_world
        ys = origin[1] + (np.arange(res, dtype=np.float64) + 0.5) * px_world
        gx, gy = np.meshgrid(xs, ys, indexing="xy")
        exact = _exact_slice(np.stack([gx, gy], axis=-1))

        entry = {"resolution": res, "pixel_world_size": round(px_world, 6)}
        for label, plus_one in (("jfa", False), ("jfa_plus_1", True)):
            d_jfa, _ = bms.run_jfa_2d(exact, px_world, plus_one=plus_one)
            err = np.abs(d_jfa - exact)
            px_err = err / px_world
            # Use signbit so -0.0 on interior boundary seed pixels retains its negative sign.
            sign_err = int(np.sum(np.signbit(d_jfa) != np.signbit(exact)))
            assert sign_err == 0, f"2D JFA sign error at {res}: {sign_err}"
            entry[label] = {
                "max_world_err": round(float(err.max()), 6),
                "mean_world_err": round(float(err.mean()), 6),
                "max_pixel_err": round(float(px_err.max()), 4),
                "mean_pixel_err": round(float(px_err.mean()), 4),
                "pixels_over_1px_err": int(np.sum(px_err > 1.0)),
                "sign_errors": sign_err,
            }
        results.append(entry)

    # Verify world-space error shrinks monotonically as resolution doubles and mean pixel error stays bounded.
    assert results[2]["jfa_plus_1"]["mean_world_err"] < results[1]["jfa_plus_1"]["mean_world_err"] < results[0]["jfa_plus_1"]["mean_world_err"]
    assert results[2]["jfa_plus_1"]["mean_pixel_err"] < 0.75, results[2]
    return {"slice_span": span, "sweeps": results}


def _benchmark_gpu_viewer(require_gpu: bool) -> dict | None:
    """Measure GPU WebGL2 bake & warm render timings and verify live diagnostic modes in gallery/studies.html."""
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        if require_gpu:
            raise
        return None

    studies_html = ROOT / "gallery" / "studies.html"
    if not studies_html.is_file():
        raise FileNotFoundError(f"Missing {studies_html}; run python3 tests/build_gallery.py first")

    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        page = browser.new_page()
        errors: list[str] = []
        page.on("pageerror", lambda err: errors.append(str(err)))
        page.goto(studies_html.as_uri())
        page.click("#play")
        page.select_option("#size", "480")

        gpu_report: dict = {}
        for scene_name in ("mesh-sdf-baker", "mesh-sdf-volume", "jfa-2d-slice"):
            page.select_option("#scene", scene_name)
            page.wait_for_function("element('error').textContent || image !== null")
            err_text = page.locator("#error").inner_text()
            assert not err_text, f"{scene_name}: {err_text}"

            metrics = page.evaluate("""name => {
                const samples = [];
                const buf = new Uint8Array(canvas.width * canvas.height * 4);
                let bakeMs = 0.0;
                if (name === 'mesh-sdf-volume') {
                    const t0 = performance.now();
                    bakeSdfVolume();
                    const p = new Float32Array(4);
                    gl.bindFramebuffer(gl.FRAMEBUFFER, targets[0].fb);
                    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, p);
                    bakeMs = performance.now() - t0;
                } else if (name === 'jfa-2d-slice') {
                    const t0 = performance.now();
                    solveJFA();
                    const p = new Float32Array(4);
                    gl.bindFramebuffer(gl.FRAMEBUFFER, targets[0].fb);
                    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, p);
                    bakeMs = performance.now() - t0;
                }
                // Warmup + 7 timed frames
                for (let i = 0; i < 8; i++) {
                    const t0 = performance.now();
                    show();
                    gl.readPixels(0, 0, canvas.width, canvas.height, gl.RGBA, gl.UNSIGNED_BYTE, buf);
                    const dt = performance.now() - t0;
                    if (i > 0) samples.push(dt);
                }
                samples.sort((a, b) => a - b);
                const medianMs = samples[Math.floor(samples.length / 2)];
                let sum = 0;
                for (let i = 0; i < buf.length; i += 4) sum += buf[i] + buf[i + 1] + buf[i + 2];
                const meanRGB = sum / (3 * canvas.width * canvas.height);
                return { width: canvas.width, height: canvas.height, bakeMs, warmMedianMs: medianMs, meanRGB };
            }""", scene_name)
            assert 2.0 < metrics["meanRGB"] < 250.0, (scene_name, metrics)
            gpu_report[scene_name] = {k: round(v, 2) if isinstance(v, float) else v for k, v in metrics.items()}

        # Verify baked 64^3 volume atlas exposes sub-voxel missed walls AND naive vs refined stepping delta in DEBUG_MODE=5.
        page.select_option("#scene", "mesh-sdf-volume")
        page.select_option("#mode", "5")
        vol_diag = page.evaluate("""() => {
            function countMissed(wall, stepMode) {
                parameters.WALL_THICKNESS = wall;
                parameters.STEP_MODE = stepMode;
                bakeSdfVolume();
                show();
                const px = new Uint8Array(canvas.width * canvas.height * 4);
                gl.readPixels(0, 0, canvas.width, canvas.height, gl.RGBA, gl.UNSIGNED_BYTE, px);
                let missed = 0;
                for (let i = 0; i < px.length; i += 4) {
                    if (px[i + 1] > 180 && px[i] < 120) missed++;
                }
                return missed;
            }
            const resolvedMissed = countMissed(0.080, 1);
            const thinMissed = countMissed(0.015, 1);
            const marginalNaiveMissed = countMissed(0.026, 0);
            const marginalRefinedMissed = countMissed(0.026, 1);
            return { resolvedMissed, thinMissed, marginalNaiveMissed, marginalRefinedMissed };
        }""")
        assert vol_diag["thinMissed"] > vol_diag["resolvedMissed"], vol_diag
        assert vol_diag["marginalNaiveMissed"] > vol_diag["marginalRefinedMissed"], vol_diag
        gpu_report["volume_thin_wall_diagnostic"] = vol_diag

        # Verify GPU 2D JFA buffer readback has valid seeds across the entire 256 x 256 slice.
        page.select_option("#scene", "jfa-2d-slice")
        jfa_gpu = page.evaluate("""() => {
            const t = targets[0];
            const data = new Float32Array(t.w * t.h * 4);
            gl.bindFramebuffer(gl.FRAMEBUFFER, t.fb);
            gl.readPixels(0, 0, t.w, t.h, gl.RGBA, gl.FLOAT, data);
            let valid = 0, inside = 0, finite = 0;
            for (let i = 0; i < data.length; i += 4) {
                if (Number.isFinite(data[i]) && Number.isFinite(data[i + 1])) finite++;
                if (data[i + 2] > 0.5) valid++;
                if (data[i + 3] < 0.0) inside++;
            }
            const total = t.w * t.h;
            return { total, finite, valid, inside };
        }""")
        assert jfa_gpu["finite"] == jfa_gpu["total"] and jfa_gpu["valid"] == jfa_gpu["total"] and jfa_gpu["inside"] > 100, jfa_gpu
        gpu_report["jfa_gpu_readback"] = jfa_gpu

        assert not errors, errors
        browser.close()
    return gpu_report


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--save-json", type=Path, default=ROOT / "build" / "mesh-sdf-results.json")
    ap.add_argument("--require-gpu", action="store_true", help="Fail if Playwright Chromium is unavailable")
    args = ap.parse_args()

    print("1/6 Verifying watertight closed oriented meshes...", flush=True)
    torus_v, torus_f = bms.generate_torus_mesh()
    caps_v, caps_f = bms.generate_hollow_capsule_mesh()
    torus_chk = bms.verify_closed_oriented_mesh(torus_v, torus_f)
    caps_chk = bms.verify_closed_oriented_mesh(caps_v, caps_f)
    assert torus_chk["watertight"] and torus_chk["outward_oriented"] and torus_chk["euler"] == 0, torus_chk
    assert caps_chk["watertight"] and caps_chk["outward_oriented"] and caps_chk["euler"] == 2, caps_chk

    print("2/6 Sweeping 32^3, 64^3, and 128^3 grids on closed torus and hollow seed capsule...", flush=True)
    torus_sweep = []
    torus_baked_by_n: dict[int, bms.BakedSDF] = {}
    for n in (32, 64, 128):
        baked = bms.bake_mesh_sdf(torus_v, torus_f, grid_dims=(n, n, n))
        torus_baked_by_n[n] = baked
        stats = _evaluate_baked(baked, bms.analytic_torus_sdf)
        assert stats["voxel_sign_errors_away_half_voxel"] == 0, stats
        assert stats["interp_sign_errors_away_half_voxel"] == 0, stats
        assert stats["gwn_audit_disagreements"] == 0, stats
        torus_sweep.append(stats)
        print(
            f"  torus {n}^3: bake={stats['bake_ms']}ms, f32={stats['bytes_f32']}B, "
            f"voxel_rms={stats['voxel_rms_err']}, interp_rms={stats['interp_rms_err']}, "
            f"sign_err_away={stats['interp_sign_errors_away_half_voxel']}, gwn_diff={stats['gwn_audit_disagreements']}",
            flush=True,
        )
    assert torus_sweep[2]["interp_rms_err"] < torus_sweep[1]["interp_rms_err"] < torus_sweep[0]["interp_rms_err"]

    capsule_sweep = []
    capsule_baked_64 = None
    for n in (32, 64, 128):
        baked = bms.bake_mesh_sdf(caps_v, caps_f, grid_dims=(n, n, n))
        if n == 64:
            capsule_baked_64 = baked
        stats = _evaluate_baked(baked, bms.analytic_hollow_capsule_sdf)
        assert stats["voxel_sign_errors_away_half_voxel"] == 0, stats
        assert stats["gwn_audit_disagreements"] == 0, stats
        # At 64^3 and 128^3 the 0.072 wall is >= 2.5 voxels thick -> zero interpolated sign errors away from surface.
        if n >= 64:
            assert stats["interp_sign_errors_away_half_voxel"] == 0, stats
        capsule_sweep.append(stats)
        print(
            f"  capsule {n}^3: bake={stats['bake_ms']}ms, f32={stats['bytes_f32']}B, "
            f"voxel_rms={stats['voxel_rms_err']}, interp_rms={stats['interp_rms_err']}, "
            f"sign_err_away={stats['interp_sign_errors_away_half_voxel']}, gwn_diff={stats['gwn_audit_disagreements']}",
            flush=True,
        )
    assert capsule_sweep[2]["interp_rms_err"] < capsule_sweep[1]["interp_rms_err"] < capsule_sweep[0]["interp_rms_err"]

    print("3/6 Sweeping subvoxel offsets on closed torus (32^3 and 64^3)...", flush=True)
    subvoxel_sweep = []
    for n in (32, 64):
        for off in (0.0, 0.25, 0.5):
            baked = bms.bake_mesh_sdf(torus_v, torus_f, grid_dims=(n, n, n), subvoxel_offset=(off, off, off))
            stats = _evaluate_baked(baked, bms.analytic_torus_sdf, n_interp=4096)
            assert stats["voxel_sign_errors_away_half_voxel"] == 0, (n, off, stats)
            assert stats["interp_sign_errors_away_half_voxel"] == 0, (n, off, stats)
            subvoxel_sweep.append({"grid": n, "offset_voxels": off, **stats})

    print("4/6 Comparing grazing-ray stepping (naive vs conservative+refined)...", flush=True)
    ro_t, rd_t = _make_torus_grazing_rays()
    torus_grazing_32 = _compare_stepping(torus_baked_by_n[32], bms.analytic_torus_sdf, ro_t, rd_t)
    torus_grazing_64 = _compare_stepping(torus_baked_by_n[64], bms.analytic_torus_sdf, ro_t, rd_t)
    assert torus_grazing_64["refined_missed_or_punchthrough"] <= torus_grazing_64["naive_missed_or_punchthrough"], torus_grazing_64
    assert torus_grazing_64["refined_hit_rms_err"] < torus_grazing_64["naive_hit_rms_err"], torus_grazing_64

    ro_c, rd_c = _make_capsule_rays()
    assert capsule_baked_64 is not None
    capsule_grazing_64 = _compare_stepping(capsule_baked_64, bms.analytic_hollow_capsule_sdf, ro_c, rd_c)
    assert capsule_grazing_64["refined_missed_or_punchthrough"] <= capsule_grazing_64["naive_missed_or_punchthrough"], capsule_grazing_64

    # Marginal resolved thin-shell sweep (~1.29 voxels thick at 64^3): conservative+bisection must strictly beat naive.
    thin_resolved_wall = 0.026
    thin_v, thin_f = bms.generate_hollow_capsule_mesh(wall_thickness=thin_resolved_wall)
    thin_baked_64 = bms.bake_mesh_sdf(thin_v, thin_f, grid_dims=(64, 64, 64))
    thin_analytic = lambda pts: bms.analytic_hollow_capsule_sdf(pts, wall_thickness=thin_resolved_wall)
    capsule_thin_64 = _compare_stepping(thin_baked_64, thin_analytic, ro_c, rd_c)
    assert capsule_thin_64["refined_missed_or_punchthrough"] < capsule_thin_64["naive_missed_or_punchthrough"], capsule_thin_64
    assert capsule_thin_64["refined_hit_rms_err"] < capsule_thin_64["naive_hit_rms_err"], capsule_thin_64
    print(
        f"  torus 64^3 grazing misses: naive={torus_grazing_64['naive_missed_or_punchthrough']}, "
        f"refined={torus_grazing_64['refined_missed_or_punchthrough']} / {torus_grazing_64['analytic_hits']} "
        f"(hit RMS {torus_grazing_64['naive_hit_rms_err']} -> {torus_grazing_64['refined_hit_rms_err']})",
        flush=True,
    )
    print(
        f"  capsule 64^3 (3.2x vox) oblique misses: naive={capsule_grazing_64['naive_missed_or_punchthrough']}, "
        f"refined={capsule_grazing_64['refined_missed_or_punchthrough']} / {capsule_grazing_64['analytic_hits']}",
        flush=True,
    )
    print(
        f"  capsule 64^3 marginal thin wall ({thin_resolved_wall/float(np.max(thin_baked_64.voxel_spacing)):.2f}x vox): "
        f"naive={capsule_thin_64['naive_missed_or_punchthrough']}, "
        f"refined={capsule_thin_64['refined_missed_or_punchthrough']} / {capsule_thin_64['analytic_hits']} "
        f"(hit RMS {capsule_thin_64['naive_hit_rms_err']} -> {capsule_thin_64['refined_hit_rms_err']})",
        flush=True,
    )

    print("5/6 Verifying explicit expected failure (wall thinner than 1 voxel) & 2D JFA slice error...", flush=True)
    thin_wall_failure = _check_subvoxel_thin_wall_expected_failure()
    print(
        f"  sub-voxel thin wall ({thin_wall_failure['wall_to_voxel_ratio']}x voxel): "
        f"sign_collapse={thin_wall_failure['sign_collapse_fraction']*100:.1f}%, "
        f"missed_wall={thin_wall_failure['missed_wall_fraction']*100:.1f}% (expected failure detected)",
        flush=True,
    )
    jfa_report = _characterize_jfa_2d_slice()
    j256 = jfa_report["sweeps"][-1]
    print(
        f"  2D JFA 256^2: mean_px_err={j256['jfa']['mean_pixel_err']} (JFA+1={j256['jfa_plus_1']['mean_pixel_err']}), "
        f"max_px_err={j256['jfa']['max_pixel_err']} (JFA+1={j256['jfa_plus_1']['max_pixel_err']}), "
        f"over_1px={j256['jfa']['pixels_over_1px_err']} (JFA+1={j256['jfa_plus_1']['pixels_over_1px_err']})",
        flush=True,
    )

    print("6/6 Benchmarking WebGL2 viewer scenes (mesh-sdf-baker, mesh-sdf-volume, jfa-2d-slice)...", flush=True)
    gpu_report = _benchmark_gpu_viewer(args.require_gpu)
    if gpu_report is None:
        print("  note: playwright not installed in this python; skipped GPU viewer timing (pass --require-gpu to enforce).")
    else:
        for k in ("mesh-sdf-baker", "mesh-sdf-volume", "jfa-2d-slice"):
            g = gpu_report[k]
            print(f"  GPU {k}: bake={g['bakeMs']}ms, warm_median={g['warmMedianMs']}ms at {g['width']}x{g['height']}", flush=True)

    report = {
        "meshes": {"torus": torus_chk, "hollow_capsule": caps_chk},
        "torus_grid_sweep": torus_sweep,
        "capsule_grid_sweep": capsule_sweep,
        "subvoxel_offset_sweep": subvoxel_sweep,
        "grazing_rays": {
            "torus_32": torus_grazing_32,
            "torus_64": torus_grazing_64,
            "capsule_64": capsule_grazing_64,
            "capsule_thin_64": capsule_thin_64,
        },
        "thin_wall_expected_failure": thin_wall_failure,
        "jfa_2d_slice": jfa_report,
        "gpu_viewer": gpu_report,
    }
    args.save_json.parent.mkdir(parents=True, exist_ok=True)
    args.save_json.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"PASS: wrote {args.save_json.relative_to(ROOT) if ROOT in args.save_json.parents else args.save_json}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
