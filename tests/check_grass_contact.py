#!/usr/bin/env python3
"""Acceptance, visual-QA, and benchmark suite for Project 4 (`grass-contact`).

Exercises the `grass-contact` multipass scene in `gallery/studies.html` via headless WebGL2:
  1. Toroidal scroll & teleport (> grid width) stale-track clearance test.
  2. 30 FPS vs 120 FPS fixed-step replay invariance (field float32 + rendered RGBA8).
  3. Geometry-to-cover LOD transition during recovery across hero, grazing, backlit,
     and close/far LOD boundary views (plus diagnostic modes 2, 3, 5, 6).
  4. Measured GPU/WebGL adapter, resolution, warmup, p50/p95 simulation & render ms,
     and peak target bytes.

Usage:
  python3 tests/check_grass_contact.py [--out-dir build/grass-contact-qa] [--samples 25]
"""

from __future__ import annotations

import argparse
import base64
import json
import math
import statistics
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
VIEWER = ROOT / "gallery" / "studies.html"

CONTACT_RES = 128
CONTACT_CELL_SIZE = 0.25
CONTACT_GRID_WIDTH = CONTACT_RES * CONTACT_CELL_SIZE  # 32.0 m
CONTACT_RADIUS = 0.96
FIXED_DT = 1.0 / 60.0


def percentile(values: list[float], q: float) -> float:
    ordered = sorted(values)
    idx = max(0, min(len(ordered) - 1, math.ceil(q * len(ordered)) - 1))
    return ordered[idx]


def summarize_ms(values: list[float]) -> dict[str, float]:
    return {
        "p50_ms": round(statistics.median(values), 3),
        "p95_ms": round(percentile(values, 0.95), 3),
        "min_ms": round(min(values), 3),
        "max_ms": round(max(values), 3),
    }


def save_png(path: Path, data_url: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(base64.b64decode(data_url.split(",", 1)[1]))


def make_contact_sheet(panels: list[tuple[str, str]], cols: int, w: int, h: int) -> str:
    """Assemble labeled base64 PNGs into a grid using an offscreen 2D canvas? No, done in JS."""
    raise NotImplementedError


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out-dir", type=Path, default=None, help="Directory to write QA PNG renders and report.json")
    parser.add_argument("--width", type=int, default=800, help="Primary render width (16:9)")
    parser.add_argument("--samples", type=int, default=25, help="Benchmark samples for p50/p95")
    parser.add_argument("--warmup", type=int, default=5, help="Warmup iterations before timing")
    args = parser.parse_args()

    if not VIEWER.is_file():
        raise SystemExit(f"Missing {VIEWER}; run tests/build_gallery.py first")

    size_opt = str(args.width) if args.width in (480, 800, 1280) else "800"
    render_w = int(size_opt)
    render_h = render_w * 9 // 16

    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        page = browser.new_page(viewport={"width": 1400, "height": 1000})
        page_errors: list[str] = []
        page.on("pageerror", lambda err: page_errors.append(str(err)))

        url = VIEWER.as_uri() + "?scene=grass-contact&paused=1"
        page.goto(url)
        page.wait_for_function("() => typeof image !== 'undefined' && image !== null && targets.length === 2")
        err_text = page.locator("#error").inner_text().strip()
        if err_text:
            raise RuntimeError(f"Viewer load error: {err_text}")

        page.select_option("#size", size_opt)

        adapter_info = page.evaluate("""() => {
            const dbg = gl.getExtension('WEBGL_debug_renderer_info');
            return {
                renderer: dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
                vendor: dbg ? gl.getParameter(dbg.UNMASKED_VENDOR_WEBGL) : gl.getParameter(gl.VENDOR),
                webglVersion: gl.getParameter(gl.VERSION),
                width: canvas.width,
                height: canvas.height,
                targetDim: [targets[0].w, targets[0].h],
            };
        }""")

        # ------------------------------------------------------------------
        # 1. Teleport stale-track test (partial scroll + > grid-width teleport)
        # ------------------------------------------------------------------
        teleport_res = page.evaluate("""({CONTACT_RES, CONTACT_CELL_SIZE, CONTACT_RADIUS, FIXED_DT}) => {
            function setMode(m) {
                const sel = element('mode');
                sel.value = String(m);
                const replacement = link(displaySource());
                gl.deleteProgram(image.p);
                image = replacement;
                show();
            }
            function inspectField(probeX, probeZ) {
                const raw = readContactField();
                const dim = CONTACT_RES;
                const rowStride = dim * 4;
                const meta0 = [raw[dim * rowStride], raw[dim * rowStride + 1], raw[dim * rowStride + 2], raw[dim * rowStride + 3]];
                const meta1 = [raw[dim * rowStride + 4], raw[dim * rowStride + 5], raw[dim * rowStride + 6], raw[dim * rowStride + 7]];
                const originX = Math.round(meta0[0]);
                const originZ = Math.round(meta0[1]);
                const maxAllowedR = CONTACT_RADIUS + CONTACT_CELL_SIZE * Math.SQRT2 + 0.05;

                let activeCells = 0;
                let staleOutsideFootprint = 0;
                let maxDisp = 0;
                let maxWeight = 0;
                let maxStaleWeight = 0;
                let nonFinite = 0;
                const activeWorldCells = [];

                for (let ty = 0; ty < dim; ty++) {
                    for (let tx = 0; tx < dim; tx++) {
                        const idx = (ty * dim + tx) * 4;
                        const dx = raw[idx], dz = raw[idx + 1], w = raw[idx + 2], pv = raw[idx + 3];
                        if (!Number.isFinite(dx) || !Number.isFinite(dz) || !Number.isFinite(w) || !Number.isFinite(pv)) {
                            nonFinite++;
                            continue;
                        }
                        const dMag = Math.hypot(dx, dz);
                        const active = dMag > 1e-6 || w > 1e-6 || Math.abs(pv) > 1e-6;
                        if (!active) continue;
                        activeCells++;
                        maxDisp = Math.max(maxDisp, dMag);
                        maxWeight = Math.max(maxWeight, w);

                        // Inverse toroidal wrap matching foliageCellToWorld
                        const rx = ((tx - originX) % dim + dim) % dim;
                        const rz = ((ty - originZ) % dim + dim) % dim;
                        const wx = originX + rx;
                        const wz = originZ + rz;
                        const cellX = (wx + 0.5) * CONTACT_CELL_SIZE;
                        const cellZ = (wz + 0.5) * CONTACT_CELL_SIZE;
                        const dist = Math.hypot(cellX - probeX, cellZ - probeZ);
                        activeWorldCells.push([wx, wz]);
                        if (dist > maxAllowedR) {
                            staleOutsideFootprint++;
                            maxStaleWeight = Math.max(maxStaleWeight, w, dMag);
                        }
                    }
                }
                return {
                    origin: [originX, originZ],
                    simStep: meta0[2],
                    probeMeta: [meta1[0], meta1[1]],
                    activeCells,
                    staleOutsideFootprint,
                    maxDisp,
                    maxWeight,
                    maxStaleWeight,
                    nonFinite,
                    activeWorldCells,
                };
            }

            // Lay down an initial trail in manual mode from (0, 6) to (2.4, 8.4)
            setParams({PROBE_MODE: 1, PROBE_X: 0.0, PROBE_Z: 6.0, CAM_YAW: 0.0, CAM_PITCH: 0.24, CAM_DIST: 6.0});
            reset();
            for (let i = 0; i < 36; i++) {
                const u = i / 35;
                setParams({PROBE_X: 2.4 * u, PROBE_Z: 6.0 + 2.4 * u});
                stepDisplay(FIXED_DT);
            }
            const beforeTrail = inspectField(2.4, 8.4);
            setMode(5);
            const pngFieldBefore = canvas.toDataURL('image/png');
            setMode(0);
            const pngBeautyBefore = canvas.toDataURL('image/png');

            // Partial scroll: shift by +10m in X, +8m in Z (+40, +32 cells < 128)
            // Newly exposed rows/cols must be cleared; overlapping old trail cells stay alive.
            setParams({PROBE_X: 10.0, PROBE_Z: 14.0});
            stepDisplay(FIXED_DT);
            const afterPartial = inspectField(10.0, 14.0);
            // Count how many old trail cells are inside new window vs still active
            const [ox1, oz1] = afterPartial.origin;
            const oldInNewWindow = beforeTrail.activeWorldCells.filter(([wx, wz]) =>
                wx >= ox1 && wx < ox1 + CONTACT_RES && wz >= oz1 && wz < oz1 + CONTACT_RES
            ).length;

            // Full teleport farther than grid width (> 32m): (10, 14) -> (65, 68), distance ~77.1m
            setParams({PROBE_X: 65.0, PROBE_Z: 68.0});
            stepDisplay(FIXED_DT);
            const afterTeleport = inspectField(65.0, 68.0);
            setMode(5);
            const pngFieldAfter = canvas.toDataURL('image/png');
            setMode(0);
            const pngBeautyAfter = canvas.toDataURL('image/png');

            return {
                beforeTrail: {
                    origin: beforeTrail.origin,
                    activeCells: beforeTrail.activeCells,
                    maxDisp: beforeTrail.maxDisp,
                    maxWeight: beforeTrail.maxWeight,
                    nonFinite: beforeTrail.nonFinite,
                },
                partialScroll: {
                    origin: afterPartial.origin,
                    activeCells: afterPartial.activeCells,
                    oldTrailCellsInsideNewWindow: oldInNewWindow,
                    nonFinite: afterPartial.nonFinite,
                },
                fullTeleport: {
                    jumpMeters: Math.hypot(65.0 - 10.0, 68.0 - 14.0),
                    origin: afterTeleport.origin,
                    probeMeta: afterTeleport.probeMeta,
                    activeCells: afterTeleport.activeCells,
                    staleOutsideFootprint: afterTeleport.staleOutsideFootprint,
                    maxStaleWeight: afterTeleport.maxStaleWeight,
                    nonFinite: afterTeleport.nonFinite,
                },
                pngFieldBefore,
                pngBeautyBefore,
                pngFieldAfter,
                pngBeautyAfter,
            };
        }""", {
            "CONTACT_RES": CONTACT_RES,
            "CONTACT_CELL_SIZE": CONTACT_CELL_SIZE,
            "CONTACT_RADIUS": CONTACT_RADIUS,
            "FIXED_DT": FIXED_DT,
        })

        # ------------------------------------------------------------------
        # 2. 30 FPS vs 120 FPS fixed-step replay invariance
        # ------------------------------------------------------------------
        invariance_res = page.evaluate("""() => {
            function setMode(m) {
                const sel = element('mode');
                sel.value = String(m);
                const replacement = link(displaySource());
                gl.deleteProgram(image.p);
                image = replacement;
                show();
            }
            function runReplay(fps, seconds) {
                setParams({
                    PROBE_MODE: 0, WIND_STRENGTH: 0.65,
                    SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42,
                    CAM_YAW: 0.0, CAM_PITCH: 0.24, CAM_DIST: 6.0,
                    LOD_BOUNDARY: 9.5,
                });
                reset();
                const dt = 1.0 / fps;
                const frames = Math.round(seconds * fps);
                for (let i = 0; i < frames; i++) stepDisplay(dt);
                const field = readContactField();

                const bytes = canvas.width * canvas.height * 4;
                setMode(0);
                const imgBeauty = new Uint8Array(bytes);
                gl.readPixels(0, 0, canvas.width, canvas.height, gl.RGBA, gl.UNSIGNED_BYTE, imgBeauty);

                setMode(5);
                const imgField = new Uint8Array(bytes);
                gl.readPixels(0, 0, canvas.width, canvas.height, gl.RGBA, gl.UNSIGNED_BYTE, imgField);
                setMode(0);

                return {
                    simStep,
                    simTime: time,
                    field: Array.from(field),
                    imgBeauty: Array.from(imgBeauty),
                    imgField: Array.from(imgField),
                };
            }

            const r30 = runReplay(30, 2.5);
            const r120 = runReplay(120, 2.5);

            let maxFieldDiff = 0, sqFieldDiff = 0;
            let maxDispDiff = 0, maxWeightDiff = 0, maxVelDiff = 0;
            for (let i = 0; i < r30.field.length; i++) {
                const d = Math.abs(r30.field[i] - r120.field[i]);
                maxFieldDiff = Math.max(maxFieldDiff, d);
                sqFieldDiff += d * d;
                const ch = i % 4;
                if (ch < 2) maxDispDiff = Math.max(maxDispDiff, d);
                else if (ch === 2) maxWeightDiff = Math.max(maxWeightDiff, d);
                else maxVelDiff = Math.max(maxVelDiff, d);
            }
            const rmsFieldDiff = Math.sqrt(sqFieldDiff / r30.field.length);

            function compareImages(a, b) {
                let maxDiff = 0, sq = 0, n = 0;
                for (let i = 0; i < a.length; i += 4) {
                    for (let c = 0; c < 3; c++) {
                        const d = Math.abs(a[i + c] - b[i + c]);
                        if (d > maxDiff) maxDiff = d;
                        sq += d * d;
                        n++;
                    }
                }
                return {maxRGBDiff: maxDiff, rmsRGBDiff: Math.sqrt(sq / n)};
            }

            return {
                simStep30: r30.simStep,
                simStep120: r120.simStep,
                simTime30: r30.simTime,
                simTime120: r120.simTime,
                maxFieldDiff,
                rmsFieldDiff,
                maxDispDiff,
                maxWeightDiff,
                maxVelDiff,
                beautyDiff: compareImages(r30.imgBeauty, r120.imgBeauty),
                fieldVisDiff: compareImages(r30.imgField, r120.imgField),
            };
        }""")

        # ------------------------------------------------------------------
        # 3. Geometry-to-cover LOD transition during recovery + visual matrix
        # ------------------------------------------------------------------
        lod_views = page.evaluate("""({FIXED_DT}) => {
            function setMode(m) {
                const sel = element('mode');
                sel.value = String(m);
                const replacement = link(displaySource());
                gl.deleteProgram(image.p);
                image = replacement;
            }
            function captureStats() {
                show();
                const w = canvas.width, h = canvas.height;
                const px = new Uint8Array(w * h * 4);
                gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, px);
                if (gl.getError() !== gl.NO_ERROR) throw Error('WebGL readPixels error');
                let sumLuma = 0, black = 0, clipped = 0;
                const n = w * h;
                for (let i = 0; i < px.length; i += 4) {
                    const r = px[i], g = px[i + 1], b = px[i + 2];
                    const luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
                    sumLuma += luma;
                    if (r === 0 && g === 0 && b === 0) black++;
                    if (r === 255 && g === 255 && b === 255) clipped++;
                }
                return {
                    meanLuma: +(sumLuma / n).toFixed(2),
                    blackPct: +(100 * black / n).toFixed(3),
                    clipPct: +(100 * clipped / n).toFixed(3),
                    png: canvas.toDataURL('image/png'),
                };
            }

            // Advance scripted path to t = 3.8s so the probe has crossed LOD_BOUNDARY=9.5 (out to z=15)
            // and the wake across z ~ 7..13 is actively recovering across the near-to-far boundary.
            setParams({
                PROBE_MODE: 0, WIND_STRENGTH: 0.65,
                SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42,
                CAM_YAW: 0.0, CAM_PITCH: 0.24, CAM_DIST: 6.0,
                LOD_BOUNDARY: 9.5,
            });
            reset();
            const recoverySnapshots = [];
            for (let s = 0; s < 300; s++) {
                stepDisplay(FIXED_DT);
                if (s === 149 || s === 194 || s === 239 || s === 299) {
                    setMode(0);
                    const cap = captureStats();
                    recoverySnapshots.push({
                        name: `recovery_step_${s + 1}`,
                        simTime: +(time.toFixed(3)),
                        meanLuma: cap.meanLuma,
                        blackPct: cap.blackPct,
                        clipPct: cap.clipPct,
                        png: cap.png,
                    });
                }
            }

            // Hold at simStep=240 (t ~ 4.0s) for multi-camera, multi-lighting, and LOD boundary sweep
            setParams({
                PROBE_MODE: 0, WIND_STRENGTH: 0.65,
                SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42,
                CAM_YAW: 0.0, CAM_PITCH: 0.24, CAM_DIST: 6.0,
                LOD_BOUNDARY: 9.5,
            });
            reset();
            for (let s = 0; s < 240; s++) stepDisplay(FIXED_DT);

            const viewSpecs = [
                {name: 'hero', mode: 0, params: {CAM_YAW: 0.0, CAM_PITCH: 0.24, CAM_DIST: 6.0, SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42, LOD_BOUNDARY: 9.5}},
                {name: 'grazing', mode: 0, params: {CAM_YAW: 0.25, CAM_PITCH: 0.10, CAM_DIST: 6.2, SUN_AZIMUTH: 1.55, SUN_ELEVATION: 0.14, LOD_BOUNDARY: 9.5}},
                {name: 'backlit', mode: 0, params: {CAM_YAW: 0.0, CAM_PITCH: 0.18, CAM_DIST: 5.8, SUN_AZIMUTH: 3.05, SUN_ELEVATION: 0.24, LOD_BOUNDARY: 9.5}},
                {name: 'lod_boundary_beauty', mode: 0, params: {CAM_YAW: 0.35, CAM_PITCH: 0.22, CAM_DIST: 5.5, SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42, LOD_BOUNDARY: 7.2}},
                {name: 'lod_boundary_mask_m3', mode: 3, params: {CAM_YAW: 0.35, CAM_PITCH: 0.22, CAM_DIST: 5.5, SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42, LOD_BOUNDARY: 7.2}},
                {name: 'lod_boundary_field_m5', mode: 5, params: {CAM_YAW: 0.35, CAM_PITCH: 0.22, CAM_DIST: 5.5, SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42, LOD_BOUNDARY: 7.2}},
                {name: 'lod_boundary_normals_m2', mode: 2, params: {CAM_YAW: 0.35, CAM_PITCH: 0.22, CAM_DIST: 5.5, SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42, LOD_BOUNDARY: 7.2}},
                {name: 'lod_boundary_ao_m6', mode: 6, params: {CAM_YAW: 0.35, CAM_PITCH: 0.22, CAM_DIST: 5.5, SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42, LOD_BOUNDARY: 7.2}},
                {name: 'lod_sweep_near6', mode: 0, params: {CAM_YAW: 0.0, CAM_PITCH: 0.24, CAM_DIST: 6.0, SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42, LOD_BOUNDARY: 6.0}},
                {name: 'lod_sweep_far14', mode: 0, params: {CAM_YAW: 0.0, CAM_PITCH: 0.24, CAM_DIST: 6.0, SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42, LOD_BOUNDARY: 14.0}},
            ];

            const captures = [];
            for (const spec of viewSpecs) {
                setParams(spec.params);
                setMode(spec.mode);
                const cap = captureStats();
                captures.push({
                    name: spec.name,
                    mode: spec.mode,
                    meanLuma: cap.meanLuma,
                    blackPct: cap.blackPct,
                    clipPct: cap.clipPct,
                    png: cap.png,
                });
            }
            setMode(0);
            return {captures, recoverySnapshots};
        }""", {"FIXED_DT": FIXED_DT})

        # ------------------------------------------------------------------
        # 3b. Opposite-direction contact test + locked detailing-loop captures
        # ------------------------------------------------------------------
        opposite_and_locked = page.evaluate("""({CONTACT_RES, CONTACT_CELL_SIZE, FIXED_DT}) => {
            function setMode(m) {
                const sel = element('mode');
                sel.value = String(m);
                const replacement = link(displaySource());
                gl.deleteProgram(image.p);
                image = replacement;
            }
            function unpackVel(packed, maxSpeed = 6.0) {
                const shifted = Math.min(Math.max(Math.floor(packed + 0.5) + 2096127.0, 0.0), 4192254.0);
                const qx = Math.floor(shifted / 2048.0);
                const qy = shifted - qx * 2048.0;
                return [(qx / 2046.0 * 2.0 - 1.0) * maxSpeed, (qy / 2046.0 * 2.0 - 1.0) * maxSpeed];
            }
            function sampleWorldCell(worldX, worldZ) {
                const raw = readContactField();
                const dim = CONTACT_RES;
                const rowStride = dim * 4;
                const originX = Math.round(raw[dim * rowStride]);
                const originZ = Math.round(raw[dim * rowStride + 1]);
                const wx = Math.floor(worldX / CONTACT_CELL_SIZE);
                const wz = Math.floor(worldZ / CONTACT_CELL_SIZE);
                let sx = 0, sz = 0, sw = 0, svx = 0, svz = 0, count = 0;
                for (let dz = -1; dz <= 1; dz++) {
                    for (let dx = -1; dx <= 1; dx++) {
                        const cx = wx + dx, cz = wz + dz;
                        if (cx < originX || cx >= originX + dim || cz < originZ || cz >= originZ + dim) continue;
                        const tx = ((cx % dim) + dim) % dim;
                        const tz = ((cz % dim) + dim) % dim;
                        const idx = (tz * dim + tx) * 4;
                        sx += raw[idx];
                        sz += raw[idx + 1];
                        sw += raw[idx + 2];
                        const [vx, vz] = unpackVel(raw[idx + 3]);
                        svx += vx;
                        svz += vz;
                        count++;
                    }
                }
                return {
                    disp: [sx / count, sz / count],
                    weight: sw / count,
                    vel: [svx / count, svz / count],
                    packedCenter: raw[((((wz % dim) + dim) % dim) * dim + (((wx % dim) + dim) % dim)) * 4 + 3],
                };
            }
            function snap(name) {
                show();
                const w = canvas.width, h = canvas.height;
                const px = new Uint8Array(w * h * 4);
                gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, px);
                if (gl.getError() !== gl.NO_ERROR) throw Error('WebGL readPixels error');
                let sumLuma = 0, black = 0, clipped = 0;
                const n = w * h;
                for (let i = 0; i < px.length; i += 4) {
                    const r = px[i], g = px[i + 1], b = px[i + 2];
                    sumLuma += 0.2126 * r + 0.7152 * g + 0.0722 * b;
                    if (r === 0 && g === 0 && b === 0) black++;
                    if (r === 255 && g === 255 && b === 255) clipped++;
                }
                return {
                    name,
                    meanLuma: +(sumLuma / n).toFixed(2),
                    blackPct: +(100 * black / n).toFixed(3),
                    clipPct: +(100 * clipped / n).toFixed(3),
                    png: canvas.toDataURL('image/png'),
                };
            }

            // 1) Opposite-direction contact pass test & 6 motion frames
            setParams({
                PROBE_MODE: 1, PROBE_X: -3.5, PROBE_Z: 6.0,
                WIND_STRENGTH: 0.65, SUN_AZIMUTH: 0.85, SUN_ELEVATION: 0.38,
                CAM_YAW: 0.0, CAM_PITCH: 0.26, CAM_DIST: 4.6, LOD_BOUNDARY: 9.5,
            });
            setMode(0);
            reset();

            const motionFrames = [];
            let pass1Cross = null, pass1End = null, pass2Cross = null, pass2End = null;
            for (let i = 1; i <= 42; i++) {
                const u = i / 42;
                setParams({PROBE_X: -3.5 + 7.0 * u, PROBE_Z: 6.0});
                stepDisplay(FIXED_DT);
                if (i === 22) {
                    pass1Cross = sampleWorldCell(0.0, 6.0);
                    motionFrames.push(snap('p1_cross_+X'));
                }
                if (i === 42) {
                    pass1End = sampleWorldCell(0.0, 6.0);
                    motionFrames.push(snap('p1_end_+3.5'));
                }
            }
            for (let i = 1; i <= 42; i++) {
                const u = i / 42;
                setParams({PROBE_X: 3.5 - 7.0 * u, PROBE_Z: 6.0});
                stepDisplay(FIXED_DT);
                if (i === 22) {
                    pass2Cross = sampleWorldCell(0.0, 6.0);
                    motionFrames.push(snap('p2_cross_-X'));
                }
                if (i === 42) {
                    pass2End = sampleWorldCell(0.0, 6.0);
                    motionFrames.push(snap('p2_end_-3.5'));
                }
            }
            const recoverySamples = [];
            for (let s = 1; s <= 90; s++) {
                stepDisplay(FIXED_DT);
                if (s === 30 || s === 60 || s === 90) {
                    recoverySamples.push({holdSteps: s, ...sampleWorldCell(0.0, 6.0)});
                    if (s === 30) motionFrames.push(snap('opp_rec_0.5s'));
                    if (s === 60) motionFrames.push(snap('opp_rec_1.0s'));
                }
            }

            // 2) Locked close-up view (low-angle blade/contact/probe inspection)
            setParams({
                PROBE_MODE: 1, PROBE_X: 0.0, PROBE_Z: 5.2,
                WIND_STRENGTH: 0.65, SUN_AZIMUTH: 0.95, SUN_ELEVATION: 0.34,
                CAM_YAW: -0.42, CAM_PITCH: 0.11, CAM_DIST: 2.45, LOD_BOUNDARY: 9.5,
            });
            reset();
            for (let i = 1; i <= 36; i++) {
                const u = i / 36;
                setParams({PROBE_X: 1.8 * u, PROBE_Z: 5.2 + 1.6 * u});
                stepDisplay(FIXED_DT);
            }
            for (let h = 0; h < 6; h++) stepDisplay(FIXED_DT);
            const lockedCloseup = snap('locked_closeup');

            // 3) Locked hero, locked LOD transition, and scripted LOD motion frames
            setParams({
                PROBE_MODE: 0, WIND_STRENGTH: 0.65,
                SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42,
                CAM_YAW: 0.0, CAM_PITCH: 0.24, CAM_DIST: 6.0, LOD_BOUNDARY: 9.5,
            });
            reset();
            for (let s = 0; s < 150; s++) stepDisplay(FIXED_DT);
            motionFrames.push(snap('lod_cross_t2.5s'));
            for (let s = 150; s < 240; s++) stepDisplay(FIXED_DT);
            const lockedHero = snap('locked_hero');
            motionFrames.push(snap('lod_cross_t4.0s'));

            setParams({CAM_YAW: 0.35, CAM_PITCH: 0.20, CAM_DIST: 5.2, LOD_BOUNDARY: 7.2});
            const lockedLodTransition = snap('locked_lod_transition');
            setMode(3);
            const lockedLodTransitionM3 = snap('locked_lod_transition_m3');
            setMode(0);

            return {
                oppositeDirTest: {
                    pass1Cross,
                    pass1End,
                    pass2Cross,
                    pass2End,
                    recoverySamples,
                },
                lockedHero,
                lockedCloseup,
                lockedLodTransition,
                lockedLodTransitionM3,
                motionFrames,
            };
        }""", {"CONTACT_RES": CONTACT_RES, "CONTACT_CELL_SIZE": CONTACT_CELL_SIZE, "FIXED_DT": FIXED_DT})

        # ------------------------------------------------------------------
        # 4. Performance benchmark & peak target bytes
        # ------------------------------------------------------------------
        perf_res = page.evaluate("""({warmup, samples}) => {
            setParams({
                PROBE_MODE: 0, WIND_STRENGTH: 0.65,
                SUN_AZIMUTH: 0.75, SUN_ELEVATION: 0.42,
                CAM_YAW: 0.0, CAM_PITCH: 0.24, CAM_DIST: 6.0,
                LOD_BOUNDARY: 9.5,
            });
            reset();
            const px = new Uint8Array(4);
            const fpx = new Float32Array(4);

            for (let i = 0; i < warmup; i++) {
                draw(buffer, targets[1], targets[0].tex, simStep++);
                targets.reverse();
                gl.bindFramebuffer(gl.FRAMEBUFFER, targets[0].fb);
                gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, fpx);
                show();
                gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px);
            }

            const simMs = [];
            const renMs = [];
            for (let i = 0; i < samples; i++) {
                const s0 = performance.now();
                draw(buffer, targets[1], targets[0].tex, simStep++);
                targets.reverse();
                gl.bindFramebuffer(gl.FRAMEBUFFER, targets[0].fb);
                gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, fpx);
                simMs.push(performance.now() - s0);

                const r0 = performance.now();
                draw(image, null, targets[0].tex, simStep);
                gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px);
                renMs.push(performance.now() - r0);
            }
            if (gl.getError() !== gl.NO_ERROR) throw Error('WebGL benchmark error');

            const simTargetBytes = targets.reduce((acc, t) => acc + t.w * t.h * 16, 0); // RGBA32F = 16 B/texel
            const canvasColorBytes = canvas.width * canvas.height * 4;
            return {
                simMs,
                renMs,
                simTargetBytes,
                canvasColorBytes,
                peakTargetBytes: simTargetBytes + canvasColorBytes,
            };
        }""", {"warmup": args.warmup, "samples": args.samples})

        # Compose contact sheets inside browser canvas if --out-dir is provided
        if args.out_dir is not None:
            out_dir = args.out_dir
            out_dir.mkdir(parents=True, exist_ok=True)
            for cap in lod_views["captures"]:
                save_png(out_dir / f"{cap['name']}.png", cap["png"])
            save_png(out_dir / "teleport_field_before.png", teleport_res["pngFieldBefore"])
            save_png(out_dir / "teleport_beauty_before.png", teleport_res["pngBeautyBefore"])
            save_png(out_dir / "teleport_field_after.png", teleport_res["pngFieldAfter"])
            save_png(out_dir / "teleport_beauty_after.png", teleport_res["pngBeautyAfter"])

            def build_sheet_in_page(panel_pairs: list[tuple[str, str]], cols: int) -> str:
                return page.evaluate("""async ({panelPairs, cols, w, h}) => {
                    const rows = Math.ceil(panelPairs.length / cols);
                    const labelH = 26;
                    const sheet = document.createElement('canvas');
                    sheet.width = cols * w;
                    sheet.height = rows * (h + labelH);
                    const ctx = sheet.getContext('2d');
                    ctx.fillStyle = '#14171a';
                    ctx.fillRect(0, 0, sheet.width, sheet.height);
                    ctx.font = 'bold 16px sans-serif';
                    for (let i = 0; i < panelPairs.length; i++) {
                        const [label, url] = panelPairs[i];
                        const img = new Image();
                        img.src = url;
                        await img.decode();
                        const col = i % cols;
                        const row = Math.floor(i / cols);
                        const x = col * w;
                        const y = row * (h + labelH);
                        ctx.fillStyle = '#e6ece4';
                        ctx.fillText(label, x + 10, y + 18);
                        ctx.drawImage(img, x, y + labelH, w, h);
                    }
                    return sheet.toDataURL('image/png');
                }""", {"panelPairs": panel_pairs, "cols": cols, "w": render_w, "h": render_h})

            main_panels = [(f"{c['name']} (L={c['meanLuma']})", c["png"]) for c in lod_views["captures"][:8]]
            save_png(out_dir / "qa_sheet_views.png", build_sheet_in_page(main_panels, 4))

            sweep_panels = [
                (f"LOD=6.0 (near cut)", lod_views["captures"][8]["png"]),
                (f"LOD=9.5 (hero)", lod_views["captures"][0]["png"]),
                (f"LOD=14.0 (all blades)", lod_views["captures"][9]["png"]),
                ("Teleport before (field)", teleport_res["pngFieldBefore"]),
                ("Teleport after >32m (field)", teleport_res["pngFieldAfter"]),
                ("Teleport after >32m (beauty)", teleport_res["pngBeautyAfter"]),
            ]
            save_png(out_dir / "qa_sheet_lod_teleport.png", build_sheet_in_page(sweep_panels, 3))

            rec_panels = [(f"t={r['simTime']}s (L={r['meanLuma']})", r["png"]) for r in lod_views["recoverySnapshots"]]
            save_png(out_dir / "qa_sheet_recovery.png", build_sheet_in_page(rec_panels, 4))

            for item in (
                opposite_and_locked["lockedHero"],
                opposite_and_locked["lockedCloseup"],
                opposite_and_locked["lockedLodTransition"],
                opposite_and_locked["lockedLodTransitionM3"],
            ):
                save_png(out_dir / f"{item['name']}.png", item["png"])

            triptych_panels = [
                (f"Locked Hero (L={opposite_and_locked['lockedHero']['meanLuma']})", opposite_and_locked["lockedHero"]["png"]),
                (f"Locked Close-up (L={opposite_and_locked['lockedCloseup']['meanLuma']})", opposite_and_locked["lockedCloseup"]["png"]),
                (f"Locked LOD Boundary (L={opposite_and_locked['lockedLodTransition']['meanLuma']})", opposite_and_locked["lockedLodTransition"]["png"]),
            ]
            save_png(out_dir / "locked_detail_triptych.png", build_sheet_in_page(triptych_panels, 3))

            motion_panels = [(f"{m['name']} (L={m['meanLuma']})", m["png"]) for m in opposite_and_locked["motionFrames"]]
            save_png(out_dir / "locked_motion_sheet.png", build_sheet_in_page(motion_panels, 4))

        browser.close()

    # Strip large data URLs before JSON summary
    for k in ("pngFieldBefore", "pngBeautyBefore", "pngFieldAfter", "pngBeautyAfter"):
        teleport_res.pop(k, None)
    for cap in lod_views["captures"]:
        cap.pop("png", None)
    for rec in lod_views["recoverySnapshots"]:
        rec.pop("png", None)
    for item in (
        opposite_and_locked["lockedHero"],
        opposite_and_locked["lockedCloseup"],
        opposite_and_locked["lockedLodTransition"],
        opposite_and_locked["lockedLodTransitionM3"],
    ):
        item.pop("png", None)
    for m in opposite_and_locked["motionFrames"]:
        m.pop("png", None)

    summary = {
        "adapter": adapter_info,
        "pageErrors": page_errors,
        "teleportTest": teleport_res,
        "replayInvariance30vs120": invariance_res,
        "oppositeDirectionTest": opposite_and_locked["oppositeDirTest"],
        "lockedDetailViews": {
            "hero": opposite_and_locked["lockedHero"],
            "closeup": opposite_and_locked["lockedCloseup"],
            "lodTransition": opposite_and_locked["lockedLodTransition"],
            "lodTransitionM3": opposite_and_locked["lockedLodTransitionM3"],
            "motionFrames": opposite_and_locked["motionFrames"],
        },
        "lodAndVisualChecks": lod_views,
        "performance": {
            "resolution": f"{render_w}x{render_h}",
            "warmup": args.warmup,
            "samples": args.samples,
            "simulation": summarize_ms(perf_res["simMs"]),
            "render": summarize_ms(perf_res["renMs"]),
            "simTargetBytes": perf_res["simTargetBytes"],
            "canvasColorBytes": perf_res["canvasColorBytes"],
            "peakTargetBytes": perf_res["peakTargetBytes"],
        },
    }

    if args.out_dir is not None:
        (args.out_dir / "report.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")

    print(json.dumps(summary, indent=2))

    # Strict assertions
    assert not page_errors, f"Page errors: {page_errors}"
    assert teleport_res["beforeTrail"]["nonFinite"] == 0
    assert teleport_res["beforeTrail"]["activeCells"] > 10
    assert teleport_res["partialScroll"]["nonFinite"] == 0
    assert teleport_res["partialScroll"]["oldTrailCellsInsideNewWindow"] > 0
    assert teleport_res["fullTeleport"]["nonFinite"] == 0
    assert teleport_res["fullTeleport"]["jumpMeters"] > CONTACT_GRID_WIDTH
    assert teleport_res["fullTeleport"]["activeCells"] > 0
    assert teleport_res["fullTeleport"]["staleOutsideFootprint"] == 0, teleport_res["fullTeleport"]

    assert invariance_res["simStep30"] == invariance_res["simStep120"], invariance_res
    assert invariance_res["maxFieldDiff"] < 1e-5, invariance_res
    assert invariance_res["beautyDiff"]["maxRGBDiff"] == 0, invariance_res["beautyDiff"]
    assert invariance_res["fieldVisDiff"]["maxRGBDiff"] == 0, invariance_res["fieldVisDiff"]

    opp = opposite_and_locked["oppositeDirTest"]
    p1c, p1e = opp["pass1Cross"], opp["pass1End"]
    p2c, p2e = opp["pass2Cross"], opp["pass2End"]
    assert p1c["disp"][0] > 0.12 and p1e["disp"][0] > 0.12 and p1c["weight"] > 0.4, (p1c, p1e)
    assert p2c["disp"][0] < -0.12 and p2e["disp"][0] < -0.12 and p2c["weight"] > 0.5, (p2c, p2e)
    assert p2c["packedCenter"] != p1c["packedCenter"] and p2c["vel"][0] < -0.05, opp
    recs = opp["recoverySamples"]
    mags = [math.hypot(*r["disp"]) for r in recs]
    assert mags[2] < mags[1] < mags[0] < math.hypot(*opp["pass2End"]["disp"]), (mags, opp["pass2End"])
    assert recs[2]["weight"] < recs[1]["weight"] < recs[0]["weight"], recs

    for cap in lod_views["captures"]:
        assert 10.0 < cap["meanLuma"] < 245.0, cap
        if cap["mode"] == 0:
            assert cap["blackPct"] < 5.0, cap
            assert cap["clipPct"] < 1.0, cap
    for rec in lod_views["recoverySnapshots"]:
        assert 10.0 < rec["meanLuma"] < 245.0, rec
        assert rec["blackPct"] < 5.0, rec
    for item in (
        opposite_and_locked["lockedHero"],
        opposite_and_locked["lockedCloseup"],
        opposite_and_locked["lockedLodTransition"],
        *opposite_and_locked["motionFrames"],
    ):
        assert 10.0 < item["meanLuma"] < 245.0 and item["blackPct"] < 5.0 and item["clipPct"] < 1.0, item
    luma_by_name = {c["name"]: c["meanLuma"] for c in lod_views["captures"]}
    assert abs(luma_by_name["lod_sweep_near6"] - luma_by_name["lod_sweep_far14"]) < 6.0, luma_by_name
    return 0


if __name__ == "__main__":
    sys.exit(main())
