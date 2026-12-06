#!/usr/bin/env python3
"""Verify Project 6 (terrain-lod) topology, 2:1 balance, shared-edge geometry/normal continuity,
frozen-LOD crack-free sweep, debug modes, and WebGL2 performance in headless Chromium."""

from __future__ import annotations

import argparse
import base64
import json
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--save-dir", type=Path, default=None, help="Optional directory to save verification PNGs")
    parser.add_argument("--width", type=int, default=800)
    parser.add_argument("--height", type=int, default=450)
    args = parser.parse_args()

    if args.save_dir:
        args.save_dir.mkdir(parents=True, exist_ok=True)

    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        page = browser.new_page(viewport={"width": max(args.width + 120, 1180), "height": max(args.height + 260, 820)})
        errors: list[str] = []
        page.on("pageerror", lambda err: errors.append(str(err)))

        url = (ROOT / "gallery/studies.html").as_uri() + "?scene=terrain-lod"
        page.goto(url)
        page.wait_for_function("() => Boolean(window.__terrainDebug)")
        page.click("#play")  # Pause auto-tick for deterministic inspection
        page.evaluate("([w, h]) => { resizeOutput(w); }", [args.width, args.height])

        # 1. Topology & Seam Geometry Tests (Flat + Sphere, camera-driven + forced checker-edges across all 12 edges & 8 corners)
        topo_results = page.evaluate("""() => {
            const dbg = window.__terrainDebug;
            const out = {};

            // A) Flat mode with camera-driven LOD
            dbg.setState({ mode: 'flat', freezeLOD: false, preset: 'ground-ridge', forceLodPattern: null, debugMode: 0 });
            const flatTopo = dbg.getTopology();
            const flatSeams = dbg.measureSeamDeltas();
            out.flat = { topo: { balanced: flatTopo.balanced, violations: flatTopo.balanceViolations, patchCount: flatTopo.patchCount }, seams: flatSeams };

            // B) Sphere mode forced checker-edges (exercises ALL 12 cube edges and ALL 8 cube corners with differing LODs)
            dbg.setState({ mode: 'sphere', freezeLOD: false, preset: 'orbit', forceLodPattern: 'checker-edges', debugMode: 0 });
            const sphereForcedTopo = dbg.getTopology();
            const sphereForcedSeams = dbg.measureSeamDeltas();
            out.sphereForced = {
                topo: {
                    balanced: sphereForcedTopo.balanced,
                    violations: sphereForcedTopo.balanceViolations,
                    patchCount: sphereForcedTopo.patchCount,
                    cubeEdgesCovered: sphereForcedTopo.cubeEdgesCovered,
                    cubeCornersCovered: sphereForcedTopo.cubeCornersCovered,
                },
                seams: sphereForcedSeams,
            };

            // C) Sphere mode camera-driven at cube-edge and cube-corner
            dbg.setState({ mode: 'sphere', freezeLOD: false, preset: 'cube-edge', forceLodPattern: null });
            const edgeTopo = dbg.getTopology();
            const edgeSeams = dbg.measureSeamDeltas();

            dbg.setState({ mode: 'sphere', freezeLOD: false, preset: 'cube-corner', forceLodPattern: null });
            const cornerTopo = dbg.getTopology();
            const cornerSeams = dbg.measureSeamDeltas();

            out.sphereCamera = {
                edge: { balanced: edgeTopo.balanced, patchCount: edgeTopo.patchCount, seams: edgeSeams },
                corner: { balanced: cornerTopo.balanced, patchCount: cornerTopo.patchCount, seams: cornerSeams },
            };
            return out;
        }""")

        assert not errors, f"Page errors: {errors}"
        assert topo_results["flat"]["topo"]["balanced"], topo_results["flat"]
        assert topo_results["flat"]["seams"]["maxEdgePosDelta"] < 1e-5, topo_results["flat"]
        assert topo_results["flat"]["seams"]["maxEdgeNormalAngleDeg"] < 0.1, topo_results["flat"]

        sf = topo_results["sphereForced"]
        assert sf["topo"]["balanced"], sf
        assert sf["topo"]["cubeEdgesCovered"] == 12, sf
        assert sf["seams"]["cubeEdgesTested"] == 12, sf
        assert sf["seams"]["cubeEdgesWithLodDiff"] == 12, sf
        assert sf["seams"]["cubeCornersTested"] == 8, sf
        assert sf["seams"]["cubeCornersWithLodDiff"] == 8, sf
        assert sf["seams"]["maxEdgePosDelta"] < 1e-5, sf
        assert sf["seams"]["maxEdgeNormalAngleDeg"] < 0.1, sf
        assert sf["seams"]["maxCubeEdgePosDelta"] < 1e-5, sf
        assert sf["seams"]["maxCubeEdgeNormalAngleDeg"] < 0.1, sf
        assert sf["seams"]["maxCubeCornerPosDelta"] < 1e-5, sf
        assert sf["seams"]["maxCubeCornerNormalAngleDeg"] < 0.1, sf

        # 2. Frozen-LOD Crack-Pixel Sweep (sphere + flat)
        crack_report = page.evaluate("""() => {
            const dbg = window.__terrainDebug;
            const w = canvas.width, h = canvas.height;
            const px = new Uint8Array(w * h * 4);

            function countInteriorCrackPixels() {
                gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, px);
                if (gl.getError() !== gl.NO_ERROR) throw Error('WebGL error during readPixels');
                // In debugMode 2 (normals), background slate is (15, 18, 23).
                // Flood-fill from image border so open sky & silhouette valleys are excluded;
                // any unreachable background-colored pixel enclosed inside the terrain is a crack!
                const isBg = (p) => {
                    const idx = p * 4;
                    return Math.abs(px[idx] - 15) <= 1 && Math.abs(px[idx + 1] - 18) <= 1 && Math.abs(px[idx + 2] - 23) <= 1;
                };
                const total = w * h;
                const visited = new Uint8Array(total);
                const queue = new Int32Array(total);
                let head = 0, tail = 0;
                for (let x = 0; x < w; x++) {
                    for (const y of [0, h - 1]) {
                        const p = y * w + x;
                        if (isBg(p) && !visited[p]) { visited[p] = 1; queue[tail++] = p; }
                    }
                }
                for (let y = 1; y < h - 1; y++) {
                    for (const x of [0, w - 1]) {
                        const p = y * w + x;
                        if (isBg(p) && !visited[p]) { visited[p] = 1; queue[tail++] = p; }
                    }
                }
                while (head < tail) {
                    const p = queue[head++];
                    const x = p % w, y = (p - x) / w;
                    if (x > 0     && !visited[p - 1] && isBg(p - 1)) { visited[p - 1] = 1; queue[tail++] = p - 1; }
                    if (x + 1 < w && !visited[p + 1] && isBg(p + 1)) { visited[p + 1] = 1; queue[tail++] = p + 1; }
                    if (y > 0     && !visited[p - w] && isBg(p - w)) { visited[p - w] = 1; queue[tail++] = p - w; }
                    if (y + 1 < h && !visited[p + w] && isBg(p + w)) { visited[p + w] = 1; queue[tail++] = p + w; }
                }
                let cracks = 0;
                let bgTotal = 0;
                for (let p = 0; p < total; p++) {
                    if (!isBg(p)) continue;
                    bgTotal++;
                    if (!visited[p]) cracks++;
                }
                return { cracks, bgTotal };
            }

            const steps = [];
            // Build initial LOD at cube-edge, then FREEZE LOD and sweep across orbit, cube-edge, cube-corner, mid-altitude, ground-ridge
            dbg.setState({ mode: 'sphere', freezeLOD: false, forceLodPattern: null, preset: 'cube-edge', debugMode: 2 });
            dbg.setFreezeLOD(true);
            for (const preset of ['cube-edge', 'cube-corner', 'mid-altitude', 'ground-ridge', 'orbit']) {
                dbg.setState({ preset, debugMode: 2 });
                steps.push({ mode: 'sphere', preset, ...countInteriorCrackPixels() });
            }
            for (const t of [0.0, 1.5, 3.0, 4.5, 6.0]) {
                dbg.setState({ preset: 'sweep', time: t, debugMode: 2 });
                steps.push({ mode: 'sphere', preset: 'sweep@' + t, ...countInteriorCrackPixels() });
            }

            // Flat mode frozen-LOD sweep
            dbg.setState({ mode: 'flat', freezeLOD: false, preset: 'ground-ridge', debugMode: 2 });
            dbg.setFreezeLOD(true);
            for (const preset of ['ground-ridge', 'cube-edge', 'cube-corner', 'mid-altitude', 'orbit']) {
                dbg.setState({ preset, debugMode: 2 });
                steps.push({ mode: 'flat', preset, ...countInteriorCrackPixels() });
            }
            return steps;
        }""")

        for step in crack_report:
            assert step["cracks"] == 0, f"Crack pixels detected: {step}"

        # 3. Neutral Grayscale R == G == B check & Grazing Light check
        grayscale_ok = page.evaluate("""() => {
            const dbg = window.__terrainDebug;
            dbg.setState({ mode: 'sphere', freezeLOD: false, preset: 'cube-edge', debugMode: 1, lightMode: 1 });
            const w = canvas.width, h = canvas.height;
            const px = new Uint8Array(w * h * 4);
            gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, px);
            let maxDiff = 0;
            for (let i = 0; i < px.length; i += 4) {
                maxDiff = Math.max(maxDiff, Math.abs(px[i] - px[i + 1]), Math.abs(px[i + 1] - px[i + 2]));
            }
            return maxDiff;
        }""")
        assert grayscale_ok == 0, f"Grayscale mode R!=G!=B diff={grayscale_ok}"

        # 4. Performance benchmark (flat & sphere)
        perf = page.evaluate("""() => {
            const dbg = window.__terrainDebug;
            dbg.setState({ mode: 'sphere', freezeLOD: false, preset: 'ground-ridge', debugMode: 0, lightMode: 0 });
            const sphereGround = dbg.measurePerformance(20);
            dbg.setState({ mode: 'sphere', freezeLOD: false, preset: 'orbit', debugMode: 0, lightMode: 0 });
            const sphereOrbit = dbg.measurePerformance(20);
            dbg.setState({ mode: 'flat', freezeLOD: false, preset: 'ground-ridge', debugMode: 0, lightMode: 0 });
            const flatGround = dbg.measurePerformance(20);
            return { sphereOrbit, sphereGround, flatGround };
        }""")

        # 5. Optional screenshot captures
        shots = []
        if args.save_dir:
            configs = [
                ("01-sphere-orbit.png", {"mode": "sphere", "freezeLOD": False, "preset": "orbit", "debugMode": 0, "lightMode": 0}),
                ("02-sphere-cube-edge.png", {"mode": "sphere", "freezeLOD": False, "preset": "cube-edge", "debugMode": 0, "lightMode": 1}),
                ("03-sphere-cube-corner.png", {"mode": "sphere", "freezeLOD": False, "preset": "cube-corner", "debugMode": 0, "lightMode": 0}),
                ("04-sphere-ground-ridge.png", {"mode": "sphere", "freezeLOD": False, "preset": "ground-ridge", "debugMode": 0, "lightMode": 1}),
                ("05-sphere-seam-highlight.png", {"mode": "sphere", "freezeLOD": False, "preset": "cube-edge", "debugMode": 3, "lightMode": 0}),
                ("06-sphere-normals.png", {"mode": "sphere", "freezeLOD": False, "preset": "cube-edge", "debugMode": 2, "lightMode": 0}),
                ("07-sphere-grayscale.png", {"mode": "sphere", "freezeLOD": False, "preset": "cube-edge", "debugMode": 1, "lightMode": 1}),
                ("08-flat-ground-ridge.png", {"mode": "flat", "freezeLOD": False, "preset": "ground-ridge", "debugMode": 0, "lightMode": 1}),
                ("09-flat-seam-highlight.png", {"mode": "flat", "freezeLOD": False, "preset": "cube-corner", "debugMode": 3, "lightMode": 0}),
                ("10-flat-orbit.png", {"mode": "flat", "freezeLOD": False, "preset": "orbit", "debugMode": 0, "lightMode": 0}),
            ]
            for fname, cfg in configs:
                page.evaluate("cfg => window.__terrainDebug.setState(cfg)", cfg)
                data_url = page.locator("#view").evaluate("c => c.toDataURL('image/png')")
                out_path = args.save_dir / fname
                out_path.write_bytes(base64.b64decode(data_url.split(",", 1)[1]))
                shots.append(str(out_path))

        browser.close()

    report = {
        "topology": topo_results,
        "crackSweep": crack_report,
        "grayscaleMaxChannelDiff": grayscale_ok,
        "performance": perf,
        "screenshots": shots,
    }
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
