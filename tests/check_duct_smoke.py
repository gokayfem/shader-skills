#!/usr/bin/env python3
"""Automated WebGL2 acceptance and benchmark test for the duct-smoke 2D MAC + Multigrid solver.

Measures at two grid sizes (128x128 and 256x256):
  1. Wall-normal flux on duct walls and interior baffle (before and after projection)
  2. Pressure residual (L2 and Linf)
  3. Pre-projection and post-projection L2 divergence
  4. GPU milliseconds and iteration/V-cycle counts to reach a fixed pressure residual (Jacobi vs Multigrid)
  5. Advected dye mass and numerical loss logged separately from pressure convergence

Usage:
  python3 tests/check_duct_smoke.py [--save-gallery] [--save-views DIR]
"""

from __future__ import annotations

import argparse
import base64
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]


BENCHMARK_JS = r"""async ({N, targetRelL2, warmupSteps}) => {
    parameters.GRID_SIZE = N;
    parameters.SOLVER_MODE = 1;
    initDuct(N);
    reset();
    stepDuct(warmupSteps);

    const h = 1.0 / N;
    const probe = new Float32Array(4);
    const readTex = t => {
        gl.bindFramebuffer(gl.FRAMEBUFFER, t.fb);
        const arr = new Float32Array(t.w * t.h * 4);
        gl.readPixels(0, 0, t.w, t.h, gl.RGBA, gl.FLOAT, arr);
        if (gl.getError() !== gl.NO_ERROR) throw Error('WebGL readback error');
        return arr;
    };
    const syncGpu = () => {
        gl.bindFramebuffer(gl.FRAMEBUFFER, duct.pLevels[0][0].fb);
        gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, probe);
    };

    // Geometry helper matching common.glsl for separate duct-wall vs interior-baffle boundary attribution
    const uvToDuct = (u, v) => [-0.85 + 1.80 * u, -0.95 + 1.80 * v];
    const sdSeg = (px, py, ax, ay, bx, by) => {
        const pax = px - ax, pay = py - ay, bax = bx - ax, bay = by - ay;
        const t = Math.max(0, Math.min(1, (pax * bax + pay * bay) / (bax * bax + bay * bay)));
        return Math.hypot(pax - bax * t, pay - bay * t);
    };
    const baffleDist = (px, py) => {
        const dx = 0.70710678, dy = -0.70710678;
        const rTip = 1.0 - parameters.BAFFLE_LEN;
        return sdSeg(px, py, -0.15 + rTip * dx, 0.15 + rTip * dy, -0.15 + 1.02 * dx, 0.15 + 1.02 * dy) - 0.025;
    };
    const channelDist = (px, py) => {
        const dIn = sdSeg(px, py, -2.0, -0.55, -0.15, -0.55);
        const dOut = sdSeg(px, py, 0.55, 0.15, 0.55, 2.0);
        const qx = px + 0.15, qy = py - 0.15;
        const dArc = (qx >= 0 && qy <= 0)
            ? Math.abs(Math.hypot(qx, qy) - 0.70)
            : Math.min(Math.hypot(qx, qy + 0.70), Math.hypot(qx - 0.70, qy));
        return Math.min(dIn, dOut, dArc) - 0.30;
    };

    const maskArr = readTex(duct.maskLevels[0]);
    const isFluid = idx => maskArr[idx * 4 + 3] > 0.5 && maskArr[idx * 4 + 3] < 1.5;
    const isSolid = idx => maskArr[idx * 4 + 3] < 0.5;

    // 1. Run one advection + pre-projection divergence step
    draw(buffer, duct.vel[1], [duct.vel[0], duct.dye[0], duct.maskLevels[0]], frame);
    duct.vel.reverse();
    draw(duct.progs['advect-dye'], duct.dye[1], [duct.dye[0], duct.vel[0], duct.maskLevels[0]], frame);
    duct.dye.reverse();
    draw(duct.progs.divergence, duct.rhsLevels[0], [duct.vel[0], duct.maskLevels[0]], 0);

    const velPre = readTex(duct.vel[0]);
    const rhsArr = readTex(duct.rhsLevels[0]);

    const measureResidual = () => {
        draw(duct.progs.residual, duct.resLevels[0], [duct.pLevels[0][0], duct.rhsLevels[0], duct.maskLevels[0]], 0);
        const rArr = readTex(duct.resLevels[0]);
        let sum2 = 0, maxAbs = 0, count = 0;
        for (let i = 0; i < N * N; i++) {
            if (!isFluid(i)) continue;
            const r = rArr[i * 4];
            sum2 += r * r;
            if (Math.abs(r) > maxAbs) maxAbs = Math.abs(r);
            count++;
        }
        return { l2: Math.sqrt(sum2 / count), linf: maxAbs };
    };

    const measureWallFlux = velArr => {
        let wallFaceSum2 = 0, wallFaceMax = 0, wallFaces = 0;
        let bafFaceSum2 = 0, bafFaceMax = 0, bafFaces = 0;
        let nearWallSum2 = 0, nearWallCount = 0;
        let nearBafSum2 = 0, nearBafCount = 0;

        for (let j = 0; j < N; j++) {
            for (let i = 0; i < N; i++) {
                const idx = j * N + i;
                const [px, py] = uvToDuct((i + 0.5) / N, (j + 0.5) / N);
                const db = baffleDist(px, py);
                const dc = channelDist(px, py);

                // Left face (u_{i,j}) if solid-fluid interface
                if (i > 0) {
                    const leftIdx = j * N + (i - 1);
                    if (isFluid(idx) !== isFluid(leftIdx) && (isSolid(idx) || isSolid(leftIdx))) {
                        const uf = Math.abs(velArr[idx * 4]);
                        if (Math.abs(db) < 0.08) { bafFaceSum2 += uf * uf; bafFaceMax = Math.max(bafFaceMax, uf); bafFaces++; }
                        else { wallFaceSum2 += uf * uf; wallFaceMax = Math.max(wallFaceMax, uf); wallFaces++; }
                    }
                }
                // Bottom face (v_{i,j}) if solid-fluid interface
                if (j > 0) {
                    const botIdx = (j - 1) * N + i;
                    if (isFluid(idx) !== isFluid(botIdx) && (isSolid(idx) || isSolid(botIdx))) {
                        const vf = Math.abs(velArr[idx * 4 + 1]);
                        if (Math.abs(db) < 0.08) { bafFaceSum2 += vf * vf; bafFaceMax = Math.max(bafFaceMax, vf); bafFaces++; }
                        else { wallFaceSum2 += vf * vf; wallFaceMax = Math.max(wallFaceMax, vf); wallFaces++; }
                    }
                }

                // Near-wall / near-baffle cell-center normal velocity in the 1.5-cell fluid boundary band
                if (isFluid(idx) && i > 0 && i + 1 < N && j > 0 && j + 1 < N) {
                    const uc = 0.5 * (velArr[idx * 4] + velArr[(idx + 1) * 4]);
                    const vc = 0.5 * (velArr[idx * 4 + 1] + velArr[((j + 1) * N + i) * 4 + 1]);
                    const nearBaf = Math.abs(db) < 2.0 * h * 1.8;
                    const nearWall = !nearBaf && Math.abs(dc) < 2.0 * h * 1.8;
                    if (nearBaf) {
                        const eps = 1e-4;
                        const gx = (baffleDist(px + eps, py) - baffleDist(px - eps, py)) / (2 * eps);
                        const gy = (baffleDist(px, py + eps) - baffleDist(px, py - eps)) / (2 * eps);
                        const gl = Math.hypot(gx, gy) || 1;
                        const vn = (uc * gx + vc * gy) / gl;
                        nearBafSum2 += vn * vn; nearBafCount++;
                    } else if (nearWall) {
                        const eps = 1e-4;
                        const gx = (channelDist(px + eps, py) - channelDist(px - eps, py)) / (2 * eps);
                        const gy = (channelDist(px, py + eps) - channelDist(px, py - eps)) / (2 * eps);
                        const gl = Math.hypot(gx, gy) || 1;
                        const vn = (uc * gx + vc * gy) / gl;
                        nearWallSum2 += vn * vn; nearWallCount++;
                    }
                }
            }
        }
        return {
            ductWallFaceL2: wallFaces ? Math.sqrt(wallFaceSum2 / wallFaces) : 0,
            ductWallFaceMax: wallFaceMax,
            baffleFaceL2: bafFaces ? Math.sqrt(bafFaceSum2 / bafFaces) : 0,
            baffleFaceMax: bafFaceMax,
            nearDuctWallNormalL2: nearWallCount ? Math.sqrt(nearWallSum2 / nearWallCount) : 0,
            nearBaffleNormalL2: nearBafCount ? Math.sqrt(nearBafSum2 / nearBafCount) : 0,
        };
    };

    // Pre-projection divergence & RHS norm
    let preDivSum2 = 0, rhsSum2 = 0, rhsLinf = 0, fluidCount = 0;
    for (let i = 0; i < N * N; i++) {
        if (!isFluid(i)) continue;
        const d = rhsArr[i * 4 + 1];
        const r = rhsArr[i * 4];
        preDivSum2 += d * d;
        rhsSum2 += r * r;
        if (Math.abs(r) > rhsLinf) rhsLinf = Math.abs(r);
        fluidCount++;
    }
    const preDivL2 = Math.sqrt(preDivSum2 / fluidCount);
    const rhsL2 = Math.sqrt(rhsSum2 / fluidCount);
    const fluxBefore = measureWallFlux(velPre);

    // 2. Find Multigrid V-cycle count to reach targetRelL2
    clearTarget(duct.pLevels[0][0]);
    let mgCycles = 0, mgRes = { l2: rhsL2, linf: rhsLinf };
    for (let c = 1; c <= 20; c++) {
        vCycleDuct(0);
        mgCycles = c;
        mgRes = measureResidual();
        if (mgRes.l2 / rhsL2 <= targetRelL2) break;
    }

    // Time Multigrid GPU ms (median of 3 clean runs without mid-loop readbacks)
    const mgTimings = [];
    for (let run = 0; run < 3; run++) {
        clearTarget(duct.pLevels[0][0]);
        syncGpu();
        const t0 = performance.now();
        for (let c = 0; c < mgCycles; c++) vCycleDuct(0);
        syncGpu();
        mgTimings.push(performance.now() - t0);
    }
    mgTimings.sort((a, b) => a - b);

    // 3. Find Jacobi iteration count to reach the same targetRelL2
    clearTarget(duct.pLevels[0][0]);
    let jacobiIters = 0, jacobiRes = { l2: rhsL2, linf: rhsLinf };
    const jacobiBatch = N <= 128 ? 40 : 120;
    const maxJacobi = N <= 128 ? 4000 : 12000;
    while (jacobiIters < maxJacobi) {
        const p = duct.pLevels[0], rhs = duct.rhsLevels[0], mask = duct.maskLevels[0];
        for (let k = 0; k < jacobiBatch; k++) {
            draw(duct.progs.smooth, p[1], [p[0], rhs, mask], 0);
            p.reverse();
        }
        jacobiIters += jacobiBatch;
        jacobiRes = measureResidual();
        if (jacobiRes.l2 / rhsL2 <= targetRelL2) break;
    }

    // Time Jacobi GPU ms (clean run without mid-loop readbacks)
    const jacobiTimings = [];
    const jacobiRuns = jacobiIters <= 1500 ? 3 : 1;
    for (let run = 0; run < jacobiRuns; run++) {
        clearTarget(duct.pLevels[0][0]);
        syncGpu();
        const t0 = performance.now();
        const p = duct.pLevels[0], rhs = duct.rhsLevels[0], mask = duct.maskLevels[0];
        for (let k = 0; k < jacobiIters; k++) {
            draw(duct.progs.smooth, p[1], [p[0], rhs, mask], 0);
            p.reverse();
        }
        syncGpu();
        jacobiTimings.push(performance.now() - t0);
    }
    jacobiTimings.sort((a, b) => a - b);

    // 4. Re-run Multigrid for final projection & post-projection divergence check, plus equal-residual comparison
    clearTarget(duct.pLevels[0][0]);
    for (let c = 0; c < mgCycles; c++) vCycleDuct(0);
    draw(duct.progs.project, duct.vel[1], [duct.vel[0], duct.pLevels[0][0], duct.maskLevels[0]], 0);
    draw(duct.progs.divergence, duct.diag, [duct.vel[1], duct.maskLevels[0], duct.pLevels[0][0], duct.rhsLevels[0]], 1);
    const pMG = readTex(duct.pLevels[0][0]);
    const velMG = readTex(duct.vel[1]);
    const diagArr = readTex(duct.diag);

    // Also project Jacobi solution from the same vel[0] & rhs0 to measure field/pixel agreement at equal residual
    clearTarget(duct.pLevels[0][0]);
    {
        const p = duct.pLevels[0], rhs = duct.rhsLevels[0], mask = duct.maskLevels[0];
        for (let k = 0; k < jacobiIters; k++) {
            draw(duct.progs.smooth, p[1], [p[0], rhs, mask], 0);
            p.reverse();
        }
    }
    draw(duct.progs.project, duct.vel[1], [duct.vel[0], duct.pLevels[0][0], duct.maskLevels[0]], 0);
    const pJac = readTex(duct.pLevels[0][0]);
    const velJac = readTex(duct.vel[1]);

    // Advance vel[0] using MG for the dye-mass check below
    clearTarget(duct.pLevels[0][0]);
    for (let c = 0; c < mgCycles; c++) vCycleDuct(0);
    draw(duct.progs.project, duct.vel[1], [duct.vel[0], duct.pLevels[0][0], duct.maskLevels[0]], 0);
    duct.vel.reverse();

    let postDivSum2 = 0, resSum2 = 0, resLinf = 0, pDiff2 = 0, vDiff2 = 0;
    for (let i = 0; i < N * N; i++) {
        if (!isFluid(i)) continue;
        const pd = diagArr[i * 4 + 3];
        const r = diagArr[i * 4 + 1];
        postDivSum2 += pd * pd;
        resSum2 += r * r;
        if (Math.abs(r) > resLinf) resLinf = Math.abs(r);
        const dp = pMG[i * 4] - pJac[i * 4];
        pDiff2 += dp * dp;
        const du = velMG[i * 4] - velJac[i * 4], dv = velMG[i * 4 + 1] - velJac[i * 4 + 1];
        vDiff2 += du * du + dv * dv;
    }
    const postDivL2 = Math.sqrt(postDivSum2 / fluidCount);
    const finalResL2 = Math.sqrt(resSum2 / fluidCount);
    const fluxAfter = measureWallFlux(velMG);
    const equalResidualAgreement = {
        pressureDiffL2: Math.sqrt(pDiff2 / fluidCount),
        velocityDiffL2: Math.sqrt(vDiff2 / fluidCount),
    };

    // 5. Advected dye mass & numerical loss (separate control-volume balance over 15 steps)
    // Control volume: fluid cells past injection zone (u > 0.04, i >= iCut) and below outlet row (j < N - 1)
    const iCut = Math.ceil(0.05 * N);
    const dt = 0.012;
    const measureCVMass = dyeArr => {
        let m = 0;
        for (let j = 0; j < N - 1; j++) {
            for (let i = iCut; i < N; i++) {
                const idx = j * N + i;
                if (isFluid(idx)) m += dyeArr[idx * 4] * h * h;
            }
        }
        return m;
    };
    const dyeStart = readTex(duct.dye[0]);
    const massInitial = measureCVMass(dyeStart);
    let fluxInTotal = 0, fluxOutTotal = 0;
    for (let s = 0; s < 15; s++) {
        draw(buffer, duct.vel[1], [duct.vel[0], duct.dye[0], duct.maskLevels[0]], frame);
        duct.vel.reverse();
        draw(duct.progs['advect-dye'], duct.dye[1], [duct.dye[0], duct.vel[0], duct.maskLevels[0]], frame);
        duct.dye.reverse();
        draw(duct.progs.divergence, duct.rhsLevels[0], [duct.vel[0], duct.maskLevels[0]], 0);
        solveDuctPressure(1, mgCycles);
        draw(duct.progs.project, duct.vel[1], [duct.vel[0], duct.pLevels[0][0], duct.maskLevels[0]], 0);
        duct.vel.reverse();
        frame++;

        const dCur = readTex(duct.dye[0]);
        const vCur = readTex(duct.vel[0]);
        for (let j = 0; j < N - 1; j++) {
            const idx = j * N + iCut;
            if (isFluid(idx) && isFluid(idx - 1)) {
                const uFace = vCur[idx * 4];
                const dFace = 0.5 * (dCur[(idx - 1) * 4] + dCur[idx * 4]);
                fluxInTotal += dt * uFace * dFace * h;
            }
        }
        for (let i = iCut; i < N; i++) {
            const idxTop = (N - 1) * N + i;
            const idxBelow = (N - 2) * N + i;
            if (maskArr[idxTop * 4 + 3] > 1.5 && isFluid(idxBelow)) {
                const vFace = vCur[idxTop * 4 + 1];
                fluxOutTotal += dt * vFace * dCur[idxBelow * 4] * h;
            }
        }
    }
    const dyeEnd = readTex(duct.dye[0]);
    const massFinal = measureCVMass(dyeEnd);
    const expectedMass = massInitial + fluxInTotal - fluxOutTotal;
    const unaccountedLoss = expectedMass - massFinal;
    const unaccountedLossPct = 100.0 * unaccountedLoss / Math.max(massInitial + fluxInTotal, 1e-8);

    return {
        gridSize: N,
        fluidCells: fluidCount,
        targetRelResidualL2: targetRelL2,
        divergence: {
            preProjectionL2: preDivL2,
            postProjectionL2: postDivL2,
            reductionFactor: preDivL2 / Math.max(postDivL2, 1e-12),
        },
        pressureResidual: {
            initialRhsL2: rhsL2,
            initialRhsLinf: rhsLinf,
            finalL2: finalResL2,
            finalLinf: resLinf,
            finalRelL2: finalResL2 / rhsL2,
        },
        wallNormalFlux: {
            beforeProjection: fluxBefore,
            afterProjection: fluxAfter,
        },
        solverComparison: {
            jacobi: {
                iterations: jacobiIters,
                achievedRelL2: jacobiRes.l2 / rhsL2,
                achievedL2: jacobiRes.l2,
                achievedLinf: jacobiRes.linf,
                gpuMs: jacobiTimings[Math.floor(jacobiTimings.length / 2)],
            },
            multigridVCycle: {
                vCycles: mgCycles,
                achievedRelL2: mgRes.l2 / rhsL2,
                achievedL2: mgRes.l2,
                achievedLinf: mgRes.linf,
                gpuMs: mgTimings[Math.floor(mgTimings.length / 2)],
            },
            speedupFactor: jacobiTimings[Math.floor(jacobiTimings.length / 2)] /
                           Math.max(mgTimings[Math.floor(mgTimings.length / 2)], 1e-6),
            equalResidualAgreement,
        },
        dyeMassBalance: {
            steps: 15,
            massInitial,
            massFinal,
            inflowFlux: fluxInTotal,
            outflowFlux: fluxOutTotal,
            unaccountedLoss,
            unaccountedLossPct,
        },
    };
}"""


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--save-gallery", action="store_true")
    parser.add_argument("--save-views", type=Path, default=None)
    args = parser.parse_args()

    results = []
    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        page = browser.new_page(viewport={"width": 1280, "height": 860})
        errors = []
        page.on("pageerror", lambda err: errors.append(str(err)))
        page.goto((ROOT / "gallery/studies.html").as_uri() + "#duct-smoke")
        page.wait_for_function("element('error').textContent || (image !== null && duct !== null)")
        err_text = page.locator("#error").inner_text()
        assert not err_text, err_text
        page.click("#play")

        for N in (128, 256):
            res = page.evaluate(BENCHMARK_JS, {"N": N, "targetRelL2": 0.025, "warmupSteps": 50})
            results.append(res)

            # Enforce acceptance gates
            div = res["divergence"]
            assert div["postProjectionL2"] < div["preProjectionL2"] * 0.03, res
            pres = res["pressureResidual"]
            assert pres["finalRelL2"] <= 0.0255, res
            flux = res["wallNormalFlux"]["afterProjection"]
            assert flux["ductWallFaceMax"] == 0.0 and flux["baffleFaceMax"] == 0.0, res
            comp = res["solverComparison"]
            assert comp["multigridVCycle"]["achievedRelL2"] <= 0.0255, res
            assert comp["jacobi"]["achievedRelL2"] <= 0.0255, res
            assert comp["multigridVCycle"]["gpuMs"] < comp["jacobi"]["gpuMs"], res
            assert comp["multigridVCycle"]["vCycles"] < comp["jacobi"]["iterations"], res
            assert comp["equalResidualAgreement"]["pressureDiffL2"] < 0.02, res
            assert comp["equalResidualAgreement"]["velocityDiffL2"] < 0.05, res
            dye = res["dyeMassBalance"]
            assert abs(dye["unaccountedLossPct"]) < 8.0, res

        if args.save_gallery or args.save_views:
            page.select_option("#size", "800")
            page.evaluate("""() => {
                parameters.GRID_SIZE = 256;
                parameters.SOLVER_MODE = 1;
                initDuct(256);
                reset();
                stepDuct(235);
                show();
            }""")
            if args.save_gallery:
                png_b64 = page.locator("#view").evaluate("c => c.toDataURL('image/png')")
                (ROOT / "gallery/duct-smoke.png").write_bytes(base64.b64decode(png_b64.split(",")[1]))
            if args.save_views:
                args.save_views.mkdir(parents=True, exist_ok=True)
                for mode in ("0", "2", "3", "5"):
                    page.select_option("#mode", mode)
                    page.evaluate("show()")
                    png_b64 = page.locator("#view").evaluate("c => c.toDataURL('image/png')")
                    (args.save_views / f"duct-mode-{mode}.png").write_bytes(base64.b64decode(png_b64.split(",")[1]))
                page.select_option("#mode", "0")

        assert not errors, errors
        browser.close()

    print(json.dumps({"ductSmoke": results}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
