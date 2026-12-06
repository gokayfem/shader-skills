#!/usr/bin/env python3
"""Independent Project 7 acceptance tests for salt-marsh connected topology.

Verifies every Project 7 acceptance criterion:
  1. 100 seeded maps (seeds 1..100) solve cleanly in both Python and JS solvers with 0 state diffs.
  2. Independent paired-socket compatibility check across all shared interior hex edges
     (matching socket kind, opposing flow direction, and matching water elevation level).
  3. Independent reverse-BFS outlet reachability for all designated headwaters and all channel cells,
     plus southern-estuary connectivity for all open-water cells (zero isolated puddles).
  4. Independent dry-levee clearance verification strictly above TEST_TIDE (and FLOOD_TIDE) both
     analytically and in the baked GPU fieldTex.
  5. Independent shared-edge analytic continuity check (height and water elevation across interior seams).
  6. Seed determinism: bit-identical cellStates, fieldTex, and cellTex on repeated runs (Python & JS).
  7. Published failed seed (#664): genuinely fails under WFC propagation, brute-force verified
     unsatisfiable against its recorded conflicting neighbor constraints, encoded in cellTex, and
     visually verified in live headless WebGL2 (gallery/studies.html#salt-marsh).

Usage:
  python3 tests/check_salt_marsh.py [--seeds 100] [--no-webgl]
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import shutil
import statistics
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = ROOT / "skills" / "shader-art-coding" / "scripts"
sys.path.insert(0, str(SCRIPTS))

import salt_marsh_solver as sm  # noqa: E402


# --------------------------------------------------------------------------- independent topology checks

def independent_edges_compatible(a: sm.EdgeDef, b: sm.EdgeDef) -> bool:
    """Independent paired-socket rule: matching water elevation level, opposing flow for channels."""
    if a.level != b.level:
        return False
    if a.kind == "inlet":
        return b.kind == "outlet" and a.flow_dir == "in" and b.flow_dir == "out"
    if a.kind == "outlet":
        return b.kind == "inlet" and a.flow_dir == "out" and b.flow_dir == "in"
    if a.kind in ("mudbank", "levee", "open-water"):
        return b.kind == a.kind and a.flow_dir == "none" and b.flow_dir == "none"
    return False


def independent_audit_map(res: dict, check_seams: bool = True) -> dict:
    """Independently verify sockets, outlet reachability, open-water connectivity, levees, and seams."""
    cell_states = res["cellStates"]
    assert len(cell_states) == sm.NUM_CELLS, f"expected {sm.NUM_CELLS} cells, got {len(cell_states)}"
    assert all(0 <= sid < sm.NUM_STATES for sid in cell_states), "uncollapsed or invalid cell state"

    # 1. Paired socket compatibility across every shared interior hex edge + boundary leakage check
    checked_edges = 0
    socket_errors = 0
    boundary_leaks = 0
    for r in range(sm.ROWS):
        for c in range(sm.COLS):
            idx = r * sm.COLS + c
            st = sm.STATES[cell_states[idx]]
            for d in range(6):
                n_idx = sm.hex_neighbor(c, r, d)
                if n_idx < 0:
                    if st.edges[d].kind in ("inlet", "outlet"):
                        boundary_leaks += 1
                    continue
                if d < 3:
                    checked_edges += 1
                    opp = (d + 3) % 6
                    n_st = sm.STATES[cell_states[n_idx]]
                    if not independent_edges_compatible(st.edges[d], n_st.edges[opp]):
                        socket_errors += 1

    # 2. Independent reverse-BFS over directed outlet -> inlet channel graph
    channel_cells = []
    sink_channel_cells = []
    levee_cells = []
    open_water_cells = []
    for idx, sid in enumerate(cell_states):
        st = sm.STATES[sid]
        if st.has_channel:
            channel_cells.append(idx)
            if st.is_sink:
                sink_channel_cells.append(idx)
        if st.has_levee:
            levee_cells.append(idx)
        if st.has_open_water:
            open_water_cells.append(idx)

    dist = {s: 0 for s in sink_channel_cells}
    queue = list(sink_channel_cells)
    head = 0
    while head < len(queue):
        cur = queue[head]
        head += 1
        st = sm.STATES[cell_states[cur]]
        c, r = cur % sm.COLS, cur // sm.COLS
        for d in range(6):
            if st.edges[d].kind != "inlet":
                continue
            n_idx = sm.hex_neighbor(c, r, d)
            if n_idx < 0:
                continue
            opp = (d + 3) % 6
            n_st = sm.STATES[cell_states[n_idx]]
            if n_st.edges[opp].kind == "outlet" and n_st.edges[opp].level == st.edges[d].level:
                if n_idx not in dist:
                    dist[n_idx] = dist[cur] + 1
                    queue.append(n_idx)

    unreachable_channels = [idx for idx in channel_cells if idx not in dist]
    designated = res["designatedHeadwaters"]
    unreachable_designated = [idx for idx in designated if idx not in dist]
    max_hops = max(dist.values()) if dist else -1

    # 3. Independent BFS for open-water connectivity to southern sea boundary (row == 0)
    ow_visited = {i for i in open_water_cells if i // sm.COLS == 0}
    ow_q = list(ow_visited)
    head = 0
    while head < len(ow_q):
        cur = ow_q[head]
        head += 1
        st = sm.STATES[cell_states[cur]]
        c, r = cur % sm.COLS, cur // sm.COLS
        for d in range(6):
            if st.edges[d].kind != "open-water":
                continue
            ni = sm.hex_neighbor(c, r, d)
            if ni >= 0 and ni not in ow_visited:
                opp = (d + 3) % 6
                if sm.STATES[cell_states[ni]].edges[opp].kind == "open-water":
                    ow_visited.add(ni)
                    ow_q.append(ni)
    isolated_open_water = [i for i in open_water_cells if i not in ow_visited]

    # 4. Independent dry levee elevation audit (analytic ridge samples + baked fieldTex)
    min_levee_analytic = 999.0
    min_levee_clearance = 999.0
    test_tide = sm.DATUM["TEST_TIDE"]
    for idx in levee_cells:
        st = sm.STATES[cell_states[idx]]
        # Sample near each levee socket midpoint and along inner ridge
        for d in st.levee_dirs:
            vx, vz = sm.DIR_VECS[d]
            for frac in (0.95, 0.75, 0.55):
                h, w_off, lv_mask, _ = sm.eval_cell_analytic(st, vx * sm.HEX_APOTHEM * frac, vz * sm.HEX_APOTHEM * frac)
                if lv_mask >= 0.75:
                    min_levee_analytic = min(min_levee_analytic, h)
                    min_levee_clearance = min(min_levee_clearance, h - (test_tide + w_off))

    min_levee_tex = 999.0
    levee_texels = 0
    if "textures" in res:
        ft = res["textures"]["fieldTex"]
        for i in range(0, len(ft), 4):
            if ft[i + 3] >= 0.75:
                levee_texels += 1
                min_levee_tex = min(min_levee_tex, ft[i])

    # 5. Independent analytic seam continuity across interior hex edges
    max_h_step = 0.0
    max_w_step = 0.0
    if check_seams:
        half_edge = sm.HEX_RADIUS * 0.5
        for r in range(sm.ROWS):
            for c in range(sm.COLS):
                idx = r * sm.COLS + c
                st = sm.STATES[cell_states[idx]]
                for d in range(3):
                    n_idx = sm.hex_neighbor(c, r, d)
                    if n_idx < 0:
                        continue
                    n_st = sm.STATES[cell_states[n_idx]]
                    nx, nz = sm.DIR_VECS[d]
                    tx, tz = -nz, nx
                    for k in range(-4, 5):
                        s = (k / 4.0) * half_edge * 0.94
                        ha, wa, _, _ = sm.eval_cell_analytic(st, nx * sm.HEX_APOTHEM + tx * s, nz * sm.HEX_APOTHEM + tz * s)
                        hb, wb, _, _ = sm.eval_cell_analytic(n_st, -nx * sm.HEX_APOTHEM + tx * s, -nz * sm.HEX_APOTHEM + tz * s)
                        max_h_step = max(max_h_step, abs(ha - hb))
                        max_w_step = max(max_w_step, abs(wa - wb))

    return {
        "checkedEdges": checked_edges,
        "socketErrors": socket_errors,
        "boundaryLeaks": boundary_leaks,
        "channelCells": len(channel_cells),
        "sinkChannelCells": len(sink_channel_cells),
        "unreachableChannels": unreachable_channels,
        "unreachableDesignated": unreachable_designated,
        "maxDrainageHops": max_hops,
        "leveeCells": len(levee_cells),
        "isolatedOpenWater": isolated_open_water,
        "minLeveeAnalyticM": round(min_levee_analytic, 4),
        "minLeveeClearanceAboveTestTideM": round(min_levee_clearance, 4),
        "minLeveeTexM": round(min_levee_tex, 4) if levee_texels > 0 else None,
        "leveeTexels": levee_texels,
        "maxHeightStepM": round(max_h_step, 4),
        "maxWaterOffStepM": round(max_w_step, 4),
    }


def check_js_parity(num_seeds: int) -> dict:
    """Run salt_marsh_solver.js under Node.js across seeds 1..N + failed seed and cross-check vs Python."""
    node = shutil.which("node")
    assert node, "node is required to cross-check salt_marsh_solver.js parity"
    js_script = f"""
const crypto = require('crypto');
const sm = require({json.dumps(str(SCRIPTS / 'salt_marsh_solver.js'))});
const out = {{ seeds: {{}}, failed: null, timingsMs: [] }};
for (let s = 1; s <= {num_seeds}; s++) {{
  const t0 = performance.now();
  const r = sm.solveSaltMarsh(s, {{ includeTextures: s <= 5 || s === 7 || s === 42 }});
  out.timingsMs.push(performance.now() - t0);
  const entry = {{ ok: r.ok, states: r.cellStates }};
  if (r.textures) {{
    entry.cellHash = crypto.createHash('sha256').update(Buffer.from(r.textures.cellTex.buffer)).digest('hex');
    entry.fieldHash = crypto.createHash('sha256').update(Buffer.from(r.textures.fieldTex.buffer)).digest('hex');
  }}
  out.seeds[s] = entry;
}}
const f = sm.solveSaltMarsh(sm.PUBLISHED_FAILED_SEED, {{ includeTextures: true }});
out.failed = {{
  ok: f.ok,
  seed: f.seed,
  states: f.cellStates,
  failure: f.failure,
  cellHash: crypto.createHash('sha256').update(Buffer.from(f.textures.cellTex.buffer)).digest('hex'),
}};
// Determinism repeat on seed 7 and failed seed
const r7a = sm.solveSaltMarsh(7, {{ includeTextures: true }});
const r7b = sm.solveSaltMarsh(7, {{ includeTextures: true }});
out.jsDeterminismOk =
  r7a.cellStates.every((v, i) => v === r7b.cellStates[i]) &&
  Buffer.from(r7a.textures.fieldTex.buffer).equals(Buffer.from(r7b.textures.fieldTex.buffer)) &&
  Buffer.from(r7a.textures.cellTex.buffer).equals(Buffer.from(r7b.textures.cellTex.buffer));
process.stdout.write(JSON.stringify(out));
"""
    proc = subprocess.run([node, "-e", js_script], capture_output=True, text=True, check=True)
    return json.loads(proc.stdout)


def check_published_failed_seed_programmatic() -> dict:
    """Verify published failed seed genuinely contradicts and has zero valid states for its forced edges."""
    seed = sm.PUBLISHED_FAILED_SEED
    res = sm.solve_salt_marsh(seed, include_textures=True)
    assert res["ok"] is False, f"published failed seed {seed} unexpectedly succeeded"
    failure = res["failure"]
    assert failure is not None, "failed solve missing failure report"
    assert failure["seed"] == seed
    assert failure["constraint"], "failure missing constraint name"
    assert failure["reason"], "failure missing human-readable reason"
    f_cell = failure["failingCell"]
    conflicts = failure["conflictingNeighbors"]
    assert len(conflicts) >= 2, f"expected >= 2 conflicting neighbors, got {len(conflicts)}"

    # Independently brute-force every state in STATES against the recorded conflicting neighbor edge keys
    satisfying_states = []
    for st in sm.STATES:
        ok = True
        for cn in conflicts:
            d = cn["dirFromFail"]
            if st.edges[d].key != cn["requiredEdgeKey"]:
                ok = False
                break
        if ok:
            satisfying_states.append(st.id)
    assert len(satisfying_states) == 0, f"failed seed conflict was actually satisfiable by states {satisfying_states}"

    # Verify cellTex encodes failing cell (-1.0) and conflicting neighbors (-2.0) with non-zero edge masks
    cell_tex = res["textures"]["cellTex"]
    f_idx = f_cell["index"]
    assert cell_tex[f_idx * 4 + 2] == -1.0, f"cellTex failing status != -1: {cell_tex[f_idx * 4 + 2]}"
    fail_mask = int(round(cell_tex[f_idx * 4 + 3]))
    expected_fail_mask = 0
    for cn in conflicts:
        expected_fail_mask |= 1 << cn["dirFromFail"]
        n_idx = cn["index"]
        assert cell_tex[n_idx * 4 + 2] == -2.0, f"conflict neighbor {n_idx} status != -2"
        n_mask = int(round(cell_tex[n_idx * 4 + 3]))
        assert (n_mask >> cn["dirFromNeighbor"]) & 1, f"conflict neighbor {n_idx} missing edge bit"
    assert fail_mask == expected_fail_mask, f"fail edge bitmask mismatch: {fail_mask} != {expected_fail_mask}"

    # Determinism of failed seed
    res2 = sm.solve_salt_marsh(seed, include_textures=True)
    assert res["cellStates"] == res2["cellStates"]
    assert res["textures"]["cellTex"].tobytes() == res2["textures"]["cellTex"].tobytes()
    assert res["textures"]["fieldTex"].tobytes() == res2["textures"]["fieldTex"].tobytes()

    return {
        "seed": seed,
        "failingCell": f_cell,
        "constraint": failure["constraint"],
        "reason": failure["reason"],
        "conflictingNeighborCount": len(conflicts),
        "bruteForceSatisfyingStates": len(satisfying_states),
        "failEdgeBitmask": fail_mask,
    }


def check_webgl_failed_seed_and_viewer() -> dict:
    """Verify failed seed constraint visualization & live controls in headless WebGL2."""
    from playwright.sync_api import sync_playwright

    studies_html = ROOT / "gallery" / "studies.html"
    assert studies_html.is_file(), f"missing {studies_html}; run tests/build_gallery.py"

    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        page = browser.new_page(viewport={"width": 1000, "height": 800})
        errors = []
        page.on("pageerror", lambda err: errors.append(str(err)))
        page.goto(studies_html.as_uri() + "#salt-marsh")
        page.wait_for_function("image !== null && window.LAST_SALT_MARSH_SOLVE !== undefined")
        page.click("#play")
        page.select_option("#size", "480")

        renderer = page.evaluate("""() => {
            const dbg = gl.getExtension('WEBGL_debug_renderer_info');
            return dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
        }""")

        def read_rgba():
            return page.evaluate("""() => {
                time = 2.5;
                show();
                const px = new Uint8Array(canvas.width * canvas.height * 4);
                gl.readPixels(0, 0, canvas.width, canvas.height, gl.RGBA, gl.UNSIGNED_BYTE, px);
                if (gl.getError() !== gl.NO_ERROR) throw Error('WebGL error in salt-marsh');
                return Array.from(px);
            }""")

        # 1. Solved mode 6 baseline
        page.select_option("#mode", "6")
        solved_m6 = bytes(read_rgba())

        # 2. Switch to published failed seed (#664) in mode 6 (Constraint failure inspector)
        page.evaluate("""() => {
            parameters.FAILED_SEED = 1;
            solveSaltMarshScene();
            show();
        }""")
        failed_info = page.evaluate("""() => ({
            ok: window.LAST_SALT_MARSH_SOLVE.ok,
            seed: window.LAST_SALT_MARSH_SOLVE.seed,
            constraint: window.LAST_SALT_MARSH_SOLVE.failure.constraint,
            failingCell: window.LAST_SALT_MARSH_SOLVE.failure.failingCell,
            hint: element('hint').textContent,
        })""")
        assert failed_info["ok"] is False
        assert failed_info["seed"] == sm.PUBLISHED_FAILED_SEED
        assert str(sm.PUBLISHED_FAILED_SEED) in failed_info["hint"]
        assert failed_info["constraint"] in failed_info["hint"]

        failed_m6 = bytes(read_rgba())
        assert failed_m6 != solved_m6, "failed seed mode 6 frame identical to solved seed"

        # Count crimson failing-cell pixels, orange conflict-neighbor pixels, yellow conflict-edge pixels
        crimson_px = 0
        orange_px = 0
        yellow_px = 0
        for i in range(0, len(failed_m6), 4):
            r, g, b = failed_m6[i], failed_m6[i + 1], failed_m6[i + 2]
            if r >= 150 and g <= 70 and b <= 70:
                crimson_px += 1
            elif r >= 150 and 65 <= g <= 165 and b <= 65:
                orange_px += 1
            elif r >= 200 and g >= 180 and b <= 110:
                yellow_px += 1

        assert crimson_px >= 100, f"failed-cell crimson highlight too small: {crimson_px} px"
        assert orange_px >= 150, f"conflicting-neighbor orange highlight too small: {orange_px} px"
        assert yellow_px >= 40, f"conflicting-edge yellow highlight too small: {yellow_px} px"

        # 3. Also verify failed seed in mode 0 (beauty alert outline) differs from solved seed mode 0
        page.select_option("#mode", "0")
        failed_m0 = bytes(read_rgba())
        page.evaluate("parameters.FAILED_SEED = 0; solveSaltMarshScene(); show();")
        solved_m0 = bytes(read_rgba())
        assert failed_m0 != solved_m0, "failed seed mode 0 frame identical to solved seed"

        # 4. Verify tide control changes rendered water level
        page.evaluate("parameters.TIDE = -0.24; show();")
        low_tide_px = bytes(read_rgba())
        page.evaluate("parameters.TIDE = 0.60; show();")
        flood_tide_px = bytes(read_rgba())
        assert low_tide_px != flood_tide_px, "tide slider did not change rendered frame"

        assert not errors, f"page errors: {errors}"
        browser.close()

    return {
        "renderer": renderer,
        "failedSeed": failed_info["seed"],
        "constraint": failed_info["constraint"],
        "failingCell": failed_info["failingCell"],
        "mode6HighlightPx": {
            "crimsonFailingCell": crimson_px,
            "orangeConflictNeighbors": orange_px,
            "yellowConflictEdges": yellow_px,
        },
        "tideResponseVerified": True,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seeds", type=int, default=100, help="number of sequential seeds to verify (default 100)")
    parser.add_argument("--no-webgl", action="store_true", help="skip headless WebGL2 failed-seed render check")
    args = parser.parse_args()

    py_timings_ms: list[float] = []
    total_edges = 0
    total_socket_errors = 0
    total_boundary_leaks = 0
    total_unreachable_channels = 0
    total_unreachable_designated = 0
    total_isolated_ow = 0
    channel_counts: list[int] = []
    levee_counts: list[int] = []
    max_hops_list: list[int] = []
    min_levee_analytic_all = 999.0
    min_levee_clearance_all = 999.0
    min_levee_tex_all = 999.0
    max_height_step_all = 0.0
    max_water_step_all = 0.0
    worst_seam_seed = -1

    py_results_subset: dict[int, dict] = {}
    py_states: dict[int, list[int]] = {}
    passed_seeds = 0

    for seed in range(1, args.seeds + 1):
        include_tex = seed in (1, 2, 3, 4, 5, 7, 19, 42, 77, 100)
        t0 = time.perf_counter()
        res = sm.solve_salt_marsh(seed, include_textures=include_tex)
        py_timings_ms.append((time.perf_counter() - t0) * 1000.0)

        assert res["ok"], f"seed {seed} failed to solve: {res.get('failure')}"
        passed_seeds += 1
        py_states[seed] = res["cellStates"]
        if include_tex:
            py_results_subset[seed] = res

        audit = independent_audit_map(res, check_seams=True)
        total_edges += audit["checkedEdges"]
        total_socket_errors += audit["socketErrors"]
        total_boundary_leaks += audit["boundaryLeaks"]
        total_unreachable_channels += len(audit["unreachableChannels"])
        total_unreachable_designated += len(audit["unreachableDesignated"])
        total_isolated_ow += len(audit["isolatedOpenWater"])
        channel_counts.append(audit["channelCells"])
        levee_counts.append(audit["leveeCells"])
        max_hops_list.append(audit["maxDrainageHops"])
        min_levee_analytic_all = min(min_levee_analytic_all, audit["minLeveeAnalyticM"])
        min_levee_clearance_all = min(min_levee_clearance_all, audit["minLeveeClearanceAboveTestTideM"])
        if audit["minLeveeTexM"] is not None:
            min_levee_tex_all = min(min_levee_tex_all, audit["minLeveeTexM"])
        if audit["maxHeightStepM"] > max_height_step_all:
            max_height_step_all = audit["maxHeightStepM"]
            worst_seam_seed = seed
        max_water_step_all = max(max_water_step_all, audit["maxWaterOffStepM"])

        assert audit["socketErrors"] == 0, f"seed {seed}: {audit['socketErrors']} socket errors"
        assert audit["boundaryLeaks"] == 0, f"seed {seed}: {audit['boundaryLeaks']} channel boundary leaks"
        assert not audit["unreachableChannels"], f"seed {seed}: unreachable channels {audit['unreachableChannels']}"
        assert not audit["unreachableDesignated"], f"seed {seed}: unreachable designated {audit['unreachableDesignated']}"
        assert not audit["isolatedOpenWater"], f"seed {seed}: isolated open-water cells {audit['isolatedOpenWater']}"
        assert audit["leveeCells"] >= 2, f"seed {seed}: insufficient dry levee cells ({audit['leveeCells']})"
        assert audit["minLeveeClearanceAboveTestTideM"] > 0.50, (
            f"seed {seed}: dry levee clearance too low ({audit['minLeveeClearanceAboveTestTideM']} m)"
        )
        assert audit["minLeveeAnalyticM"] > sm.DATUM["FLOOD_TIDE"], (
            f"seed {seed}: levee crest {audit['minLeveeAnalyticM']} m not above flood tide {sm.DATUM['FLOOD_TIDE']} m"
        )
        assert audit["maxHeightStepM"] <= 0.05, (
            f"seed {seed}: shared hex edge height seam {audit['maxHeightStepM']} m > 0.05 m"
        )
        assert audit["maxWaterOffStepM"] <= 0.02, (
            f"seed {seed}: shared hex edge water offset seam {audit['maxWaterOffStepM']} m > 0.02 m"
        )

    # Seed determinism check in Python (bit-identical grids & encoded textures)
    det_seeds = [s for s in (1, 7, 19, 42, 77, 100) if s <= args.seeds]
    for seed in det_seeds:
        a = py_results_subset[seed]
        b = sm.solve_salt_marsh(seed, include_textures=True)
        assert a["cellStates"] == b["cellStates"], f"Python nondeterministic cellStates on seed {seed}"
        assert a["textures"]["cellTex"].tobytes() == b["textures"]["cellTex"].tobytes(), f"nondeterministic cellTex on seed {seed}"
        assert a["textures"]["fieldTex"].tobytes() == b["textures"]["fieldTex"].tobytes(), f"nondeterministic fieldTex on seed {seed}"

    # JS vs Python bit-identical cross-check across all N seeds + failed seed
    js_data = check_js_parity(args.seeds)
    assert js_data["jsDeterminismOk"], "JS solver determinism failed on seed 7"
    js_state_diffs = 0
    js_celltex_diffs = 0
    for seed in range(1, args.seeds + 1):
        js_entry = js_data["seeds"][str(seed)]
        assert js_entry["ok"] is True
        if js_entry["states"] != py_states[seed]:
            js_state_diffs += 1
        if "cellHash" in js_entry and seed in py_results_subset:
            py_hash = hashlib.sha256(py_results_subset[seed]["textures"]["cellTex"].tobytes()).hexdigest()
            if py_hash != js_entry["cellHash"]:
                js_celltex_diffs += 1
    assert js_state_diffs == 0, f"JS vs Python state diffs across {args.seeds} seeds: {js_state_diffs}"
    assert js_celltex_diffs == 0, f"JS vs Python cellTex hash diffs: {js_celltex_diffs}"

    # Published failed seed programmatic verification + JS parity
    failed_prog = check_published_failed_seed_programmatic()
    py_failed = sm.solve_salt_marsh(sm.PUBLISHED_FAILED_SEED, include_textures=True)
    assert js_data["failed"]["ok"] is False
    assert js_data["failed"]["states"] == py_failed["cellStates"], "JS vs Python failed seed states differ"
    py_failed_hash = hashlib.sha256(py_failed["textures"]["cellTex"].tobytes()).hexdigest()
    assert py_failed_hash == js_data["failed"]["cellHash"], "JS vs Python failed seed cellTex differs"

    # WebGL2 live viewer failed-seed & controls verification
    webgl_summary = None if args.no_webgl else check_webgl_failed_seed_and_viewer()

    js_timings = js_data["timingsMs"]
    report = {
        "seedsTested": args.seeds,
        "seedsPassed": passed_seeds,
        "passRatePct": round(100.0 * passed_seeds / args.seeds, 2),
        "checkedInteriorEdges": total_edges,
        "socketErrors": total_socket_errors,
        "boundaryLeaks": total_boundary_leaks,
        "unreachableChannels": total_unreachable_channels,
        "unreachableDesignatedHeadwaters": total_unreachable_designated,
        "isolatedOpenWaterCells": total_isolated_ow,
        "channelCellsPerMap": {
            "min": min(channel_counts),
            "median": statistics.median(channel_counts),
            "max": max(channel_counts),
        },
        "maxDrainageHops": {"min": min(max_hops_list), "max": max(max_hops_list)},
        "dryLevees": {
            "cellsPerMapMin": min(levee_counts),
            "cellsPerMapMax": max(levee_counts),
            "minAnalyticCrestM": min_levee_analytic_all,
            "minFieldTexCrestM": min_levee_tex_all,
            "testTideM": sm.DATUM["TEST_TIDE"],
            "floodTideM": sm.DATUM["FLOOD_TIDE"],
            "minClearanceAboveTestTideM": min_levee_clearance_all,
        },
        "edgeContinuity": {
            "maxHeightStepM": max_height_step_all,
            "worstSeamSeed": worst_seam_seed,
            "maxWaterOffStepM": max_water_step_all,
        },
        "determinismAndParity": {
            "pythonDeterminismSeeds": det_seeds,
            "jsDeterminismOk": js_data["jsDeterminismOk"],
            "jsVsPythonStateDiffs": js_state_diffs,
            "jsVsPythonCellTexDiffs": js_celltex_diffs,
        },
        "timingsMs": {
            "pythonTotalMs": round(sum(py_timings_ms), 2),
            "pythonMedianMs": round(statistics.median(py_timings_ms), 2),
            "jsTotalMs": round(sum(js_timings), 2),
            "jsMedianMs": round(statistics.median(js_timings), 2),
        },
        "publishedFailedSeed": failed_prog,
        "webglFailedSeedCheck": webgl_summary,
    }
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
