#!/usr/bin/env python3
"""Project 2 acceptance test & benchmark for forest-lod in gallery/studies.html.

Fixed resolution, fixed instance list (seed), fixed camera routes (still, strafe,
wind-only run separately) comparing all-mesh, upright-cards, parallax-impostors,
and lod-2band. Measures silhouette disagreement, motion-compensated luminance error
on mutually visible pixels, disocclusion fraction, atlas bytes, and GPU time
(warmup + p50/p95), and captures the worst 5 frames + comparison sheets to
build/forest-lod/.
"""
from __future__ import annotations

import argparse
import base64
import json
import sys
from io import BytesIO
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "build" / "forest-lod"

RUN_PATH_REP_JS = """
({pathName, rep, frames, dt, seed, width, height}) => {
  const api = window.VIEWER_API;
  if (!api) throw Error('VIEWER_API unavailable');
  api.setPlaying(false);
  api.setSeed(seed);
  api.setResolution(width, height);
  api.setMode(0);
  api.setCustomOption('representation', rep);
  api.setPath(pathName);

  const w = width, h = height, n = w * h;
  const probe = new Uint8Array(4);
  const fbo = gl.createFramebuffer();
  const fbuf = new Float32Array(n * 4);

  function uint8ToBase64(u8) {
    let s = '';
    const chunk = 0x8000;
    for (let i = 0; i < u8.length; i += chunk) {
      s += String.fromCharCode.apply(null, u8.subarray(i, i + chunk));
    }
    return btoa(s);
  }

  function readBoundTexFloat(unit) {
    gl.activeTexture(gl.TEXTURE0 + unit);
    const tex = gl.getParameter(gl.TEXTURE_BINDING_2D);
    if (!tex) throw Error('Missing bound texture on unit ' + unit);
    gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
    gl.readPixels(0, 0, w, h, gl.RGBA, gl.FLOAT, fbuf);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    return fbuf;
  }

  let warmupMs = 0;
  const samplesMs = [];
  const frameStats = [];
  const beautyUrls = [];
  const masksB64 = [];

  let shimmerSumAll = 0, shimmerNAll = 0;
  let shimmerSumTree = 0, shimmerNTree = 0;
  let disoccSum = 0, disoccFrames = 0;
  let totalNan = 0;

  for (let f = 0; f < frames; f++) {
    const t0 = performance.now();
    if (f === 0) api.reset();
    else api.step(dt);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, probe);
    const ms = performance.now() - t0;
    if (f === 0) warmupMs = ms;
    else samplesMs.push(ms);

    const err = gl.getError();
    if (err !== gl.NO_ERROR) throw Error(`GL error ${err} in ${pathName}/${rep} frame ${f}`);

    beautyUrls.push(canvas.toDataURL('image/png'));

    // Read gHdrCov (TEXTURE0: rgb=HDR, a=treeCoverage)
    const hdrCov = readBoundTexFloat(0);
    const mask = new Uint8Array(n);
    for (let i = 0; i < n; i++) {
      const o = i * 4;
      if (!Number.isFinite(hdrCov[o]) || !Number.isFinite(hdrCov[o + 1]) || !Number.isFinite(hdrCov[o + 2])) {
        totalNan++;
      }
      mask[i] = Math.min(255, Math.max(0, Math.round(hdrCov[o + 3] * 255)));
    }
    masksB64.push(uint8ToBase64(mask));

    // Read diagTex (TEXTURE4: r=shimmerErr, g=disoccluded, b=mutuallyVisibleTree, a=curLum)
    const diag = readBoundTexFloat(4);
    let fShimAll = 0, fMutAll = 0, fShimTree = 0, fMutTree = 0, fDis = 0;
    for (let i = 0; i < n; i++) {
      const o = i * 4;
      const shim = diag[o];
      const dis = diag[o + 1];
      const mutTree = diag[o + 2];
      if (!Number.isFinite(shim)) { totalNan++; continue; }
      if (dis > 0.5) {
        fDis++;
      } else {
        fShimAll += shim;
        fMutAll++;
        if (mutTree > 0.5) {
          fShimTree += shim;
          fMutTree++;
        }
      }
    }

    const meanShimAll = fMutAll > 0 ? fShimAll / fMutAll : 0;
    const meanShimTree = fMutTree > 0 ? fShimTree / fMutTree : 0;
    const disFrac = fDis / n;

    if (f > 0) {
      shimmerSumAll += meanShimAll;
      shimmerNAll++;
      if (fMutTree > 0) {
        shimmerSumTree += meanShimTree;
        shimmerNTree++;
      }
      disoccSum += disFrac;
      disoccFrames++;
    }

    frameStats.push({
      frame: f,
      ms: Number(ms.toFixed(2)),
      shimmerMutAll: Number(meanShimAll.toFixed(6)),
      shimmerMutTree: Number(meanShimTree.toFixed(6)),
      disocclusionFraction: Number(disFrac.toFixed(5))
    });
  }

  gl.deleteFramebuffer(fbo);

  const stats = api.getState().customStats;
  const sorted = [...samplesMs].sort((a, b) => a - b);
  const pct = p => sorted.length ? sorted[Math.min(sorted.length - 1, Math.floor(p * (sorted.length - 1)))] : 0;

  return {
    path: pathName,
    representation: rep,
    frames,
    width,
    height,
    atlasBytes: stats.atlasBytes,
    instanceCount: stats.instanceCount,
    treeTriangleCount: stats.treeTriangleCount,
    nearMeshCount: stats.nearMeshCount,
    farImpostorCount: stats.farImpostorCount,
    cardCount: stats.cardCount,
    warmupMs: Number(warmupMs.toFixed(2)),
    p50Ms: Number(pct(0.50).toFixed(2)),
    p95Ms: Number(pct(0.95).toFixed(2)),
    meanMotionCompLumErrorAll: Number((shimmerSumAll / Math.max(shimmerNAll, 1)).toFixed(6)),
    meanMotionCompLumErrorTree: Number((shimmerSumTree / Math.max(shimmerNTree, 1)).toFixed(6)),
    meanDisocclusionFraction: Number((disoccSum / Math.max(disoccFrames, 1)).toFixed(5)),
    nanCount: totalNan,
    frameStats,
    beautyUrls,
    masksB64
  };
}
"""

CAPTURE_DIAG_AT_FRAME_JS = """
({pathName, rep, targetFrame, dt, seed, width, height, modes}) => {
  const api = window.VIEWER_API;
  api.setPlaying(false);
  api.setSeed(seed);
  api.setResolution(width, height);
  api.setCustomOption('representation', rep);
  api.setPath(pathName);

  const out = {};
  for (const m of modes) {
    api.setMode(m);
    for (let f = 0; f <= targetFrame; f++) {
      if (f === 0) api.reset();
      else api.step(dt);
    }
    out[m] = canvas.toDataURL('image/png');
  }
  api.setMode(0);
  return out;
}
"""

CHECK_DETERMINISM_JS = """
({seed, width, height}) => {
  const api = window.VIEWER_API;
  api.setPlaying(false);
  api.setResolution(width, height);
  api.setMode(0);
  api.setCustomOption('representation', 'lod-2band');
  api.replay('strafe', 10, {seed, width, height, dt: 1/30});
  const a = Array.from(api.readCanvas());
  api.replay('strafe', 10, {seed, width, height, dt: 1/30});
  const b = Array.from(api.readCanvas());
  let maxDiff = 0;
  for (let i = 0; i < a.length; i++) maxDiff = Math.max(maxDiff, Math.abs(a[i] - b[i]));
  return maxDiff;
}
"""


def decode_png(data_url: str) -> Image.Image:
    return Image.open(BytesIO(base64.b64decode(data_url.split(",", 1)[1]))).convert("RGB")


def decode_mask(b64: str) -> np.ndarray:
    return np.frombuffer(base64.b64decode(b64), dtype=np.uint8)


def compute_frame_comparison(ref_img: Image.Image, cand_img: Image.Image,
                             ref_mask: np.ndarray, cand_mask: np.ndarray) -> dict:
    ref_px = np.asarray(ref_img, dtype=np.float32) / 255.0
    cand_px = np.asarray(cand_img, dtype=np.float32) / 255.0
    sil_xor = float(np.mean((ref_mask >= 128) != (cand_mask >= 128)))
    sil_l1 = float(np.mean(np.abs(ref_mask.astype(np.float32) - cand_mask.astype(np.float32)) / 255.0))
    rgb_l1 = float(np.mean(np.abs(ref_px - cand_px)))
    weights = np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    rl = ref_px @ weights
    cl = cand_px @ weights
    lum_l1 = float(np.mean(np.abs(rl - cl)))
    return {
        "silhouetteDisagreement": sil_xor,
        "coverageMae": sil_l1,
        "beautyRgbMae": rgb_l1,
        "beautyLumMae": lum_l1,
    }


def make_sheet(panels: list[tuple[str, Image.Image]], out_path: Path, cols: int = 2) -> None:
    if not panels:
        return
    w, h = panels[0][1].size
    rows = (len(panels) + cols - 1) // cols
    pad = 24
    sheet = Image.new("RGB", (w * cols, (h + pad) * rows), (18, 20, 24))
    draw = ImageDraw.Draw(sheet)
    for idx, (label, im) in enumerate(panels):
        r, c = divmod(idx, cols)
        x, y = c * w, r * (h + pad)
        draw.text((x + 6, y + 5), label, fill=(235, 240, 245))
        sheet.paste(im, (x, y + pad))
    sheet.save(out_path)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--width", type=int, default=640)
    parser.add_argument("--height", type=int, default=360)
    parser.add_argument("--seed", type=int, default=1337)
    parser.add_argument("--frames", type=int, default=24)
    parser.add_argument("--out-dir", type=Path, default=OUT_DIR)
    args = parser.parse_args()

    out_dir = args.out_dir
    if not out_dir.is_absolute():
        out_dir = ROOT / out_dir

    studies_html = ROOT / "gallery" / "studies.html"
    if not studies_html.is_file():
        raise SystemExit(f"Missing {studies_html}; run tests/build_gallery.py first")

    out_dir.mkdir(parents=True, exist_ok=True)
    paths = ["still", "strafe", "wind-only"]
    reps = ["all-mesh", "upright-cards", "parallax-impostors", "lod-2band"]
    dt = 1.0 / 30.0

    raw_runs = {}
    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        page = browser.new_page()
        page_errors = []
        page.on("pageerror", lambda err: page_errors.append(str(err)))
        page.goto(studies_html.as_uri() + "#forest-lod")
        page.wait_for_function("() => window.VIEWER_API && window.VIEWER_API.getState().scene === 'forest-lod'")
        renderer = page.evaluate("""() => {
            const dbg = gl.getExtension('WEBGL_debug_renderer_info');
            return dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
        }""")

        det_diff = page.evaluate(CHECK_DETERMINISM_JS, {"seed": args.seed, "width": args.width, "height": args.height})
        assert det_diff == 0, f"Non-deterministic replay diff: {det_diff}"

        for p in paths:
            raw_runs[p] = {}
            for r in reps:
                res = page.evaluate(
                    RUN_PATH_REP_JS,
                    {
                        "pathName": p,
                        "rep": r,
                        "frames": args.frames,
                        "dt": dt,
                        "seed": args.seed,
                        "width": args.width,
                        "height": args.height,
                    },
                )
                assert res["nanCount"] == 0, f"NaN in {p}/{r}: {res['nanCount']}"
                res["images"] = [decode_png(u) for u in res.pop("beautyUrls")]
                res["masks"] = [decode_mask(m) for m in res.pop("masksB64")]
                raw_runs[p][r] = res

        # Compute per-frame comparison against all-mesh, save comparison sheets, and collect worst-5 frames
        summary_rows = []
        worst_candidates = []

        for p in paths:
            ref = raw_runs[p]["all-mesh"]
            mid = args.frames // 2
            comp_panels = []
            for r in reps:
                cand = raw_runs[p][r]
                comp_panels.append((f"{p} | {r} (f={mid})", cand["images"][mid]))
                sil_vals = []
                cov_vals = []
                lum_vals = []
                for f in range(args.frames):
                    cmp_f = compute_frame_comparison(
                        ref["images"][f], cand["images"][f], ref["masks"][f], cand["masks"][f]
                    )
                    cand["frameStats"][f].update({k: round(v, 6) for k, v in cmp_f.items()})
                    sil_vals.append(cmp_f["silhouetteDisagreement"])
                    cov_vals.append(cmp_f["coverageMae"])
                    lum_vals.append(cmp_f["beautyLumMae"])
                    if r != "all-mesh" and f > 0:
                        score = cmp_f["silhouetteDisagreement"] + 2.0 * cand["frameStats"][f]["shimmerMutTree"] + cmp_f["beautyLumMae"]
                        worst_candidates.append({
                            "score": score,
                            "path": p,
                            "representation": r,
                            "frame": f,
                            "silhouetteDisagreement": round(cmp_f["silhouetteDisagreement"], 5),
                            "shimmerMutTree": cand["frameStats"][f]["shimmerMutTree"],
                            "beautyLumMae": round(cmp_f["beautyLumMae"], 5),
                            "disocclusionFraction": cand["frameStats"][f]["disocclusionFraction"],
                        })
                summary_rows.append({
                    "path": p,
                    "representation": r,
                    "atlasBytes": cand["atlasBytes"],
                    "instanceCount": cand["instanceCount"],
                    "nearMeshCount": cand["nearMeshCount"],
                    "farImpostorCount": cand["farImpostorCount"],
                    "cardCount": cand["cardCount"],
                    "warmupMs": cand["warmupMs"],
                    "p50Ms": cand["p50Ms"],
                    "p95Ms": cand["p95Ms"],
                    "meanSilhouetteDisagreement": round(sum(sil_vals) / len(sil_vals), 5),
                    "meanCoverageMae": round(sum(cov_vals) / len(cov_vals), 5),
                    "meanBeautyLumMae": round(sum(lum_vals) / len(lum_vals), 5),
                    "meanMotionCompLumErrorAll": cand["meanMotionCompLumErrorAll"],
                    "meanMotionCompLumErrorTree": cand["meanMotionCompLumErrorTree"],
                    "meanDisocclusionFraction": cand["meanDisocclusionFraction"],
                })
            make_sheet(comp_panels, out_dir / f"compare_{p}.png", cols=2)
            if p in ("strafe", "wind-only"):
                idxs = sorted({min(args.frames - 1, max(1, (k * (args.frames - 1)) // 4)) for k in range(1, 5)})
                strip_panels = []
                for r in reps:
                    for fi in idxs:
                        strip_panels.append((f"{p} | {r} f={fi}", raw_runs[p][r]["images"][fi]))
                make_sheet(strip_panels, out_dir / f"{p}_motion_strip.png", cols=len(idxs))

        # Save hero frames (still) and mesh<->impostor transition zone / close-up check
        raw_runs["still"]["all-mesh"]["images"][-1].save(out_dir / "hero_still_all_mesh.png")
        raw_runs["still"]["lod-2band"]["images"][-1].save(out_dir / "hero_still_lod_2band.png")

        # Check if close-up preset/option is supported by forest-lod custom renderer
        closeup_hook = page.evaluate("""() => {
            const api = window.VIEWER_API;
            api.setCustomOption('viewPreset', 'closeup');
            const st = api.getState().customStats || {};
            const ok = st.viewPreset === 'closeup';
            if (ok) api.setCustomOption('viewPreset', 'hero');
            return ok;
        }""")
        if closeup_hook:
            cu_urls = page.evaluate("""({seed, width, height}) => {
                const api = window.VIEWER_API;
                api.setPlaying(false);
                api.setSeed(seed);
                api.setResolution(width, height);
                api.setPath('still');
                api.setCustomOption('viewPreset', 'closeup');
                const out = {};
                for (const rep of ['all-mesh', 'upright-cards', 'parallax-impostors', 'lod-2band']) {
                    api.setCustomOption('representation', rep);
                    api.setMode(0);
                    api.reset();
                    out[rep] = canvas.toDataURL('image/png');
                }
                api.setCustomOption('representation', 'lod-2band');
                api.setMode(3);
                api.reset();
                out['lod_bands'] = canvas.toDataURL('image/png');
                api.setMode(2);
                api.reset();
                out['normals'] = canvas.toDataURL('image/png');
                api.setMode(0);
                api.setCustomOption('viewPreset', 'hero');
                return out;
            }""", {"seed": args.seed, "width": args.width, "height": args.height})
            decode_png(cu_urls["lod-2band"]).save(out_dir / "lod_closeup_lod_2band.png")
            make_sheet(
                [
                    ("Closeup | all-mesh", decode_png(cu_urls["all-mesh"])),
                    ("Closeup | upright-cards", decode_png(cu_urls["upright-cards"])),
                    ("Closeup | parallax-impostors", decode_png(cu_urls["parallax-impostors"])),
                    ("Closeup | lod-2band", decode_png(cu_urls["lod-2band"])),
                    ("Closeup | LOD Band/Rep ID", decode_png(cu_urls["lod_bands"])),
                    ("Closeup | World Normals", decode_png(cu_urls["normals"])),
                ],
                out_dir / "lod_closeup_comparison.png",
                cols=3,
            )
        trans_urls = page.evaluate(
            CAPTURE_DIAG_AT_FRAME_JS,
            {
                "pathName": "disocclusion",
                "rep": "lod-2band",
                "targetFrame": args.frames // 2,
                "dt": dt,
                "seed": args.seed,
                "width": args.width,
                "height": args.height,
                "modes": [0, 1, 2, 3],
            },
        )
        make_sheet(
            [
                ("Transition Beauty (disocc)", decode_png(trans_urls["0"])),
                ("Transition Silhouette/Cov", decode_png(trans_urls["1"])),
                ("Transition World Normals", decode_png(trans_urls["2"])),
                ("Transition LOD Band/Rep ID", decode_png(trans_urls["3"])),
            ],
            out_dir / "lod_transition_zone.png",
            cols=2,
        )

        # Save hero diagnostic 6-panel sheet for lod-2band on strafe mid-frame
        diag_urls = page.evaluate(
            CAPTURE_DIAG_AT_FRAME_JS,
            {
                "pathName": "strafe",
                "rep": "lod-2band",
                "targetFrame": args.frames // 2,
                "dt": dt,
                "seed": args.seed,
                "width": args.width,
                "height": args.height,
                "modes": [0, 1, 2, 3, 4, 5],
            },
        )
        diag_names = {
            0: "0: Beauty",
            1: "1: Silhouette/Cov",
            2: "2: World Normals",
            3: "3: LOD Band/Rep ID",
            4: "4: Shimmer Error",
            5: "5: Disocclusion",
        }
        make_sheet(
            [(diag_names[int(m)], decode_png(u)) for m, u in diag_urls.items()],
            out_dir / "lod_2band_strafe_diagnostics.png",
            cols=3,
        )

        # Pick & capture the worst 5 frames (with side-by-side all-mesh ref + shimmer/silhouette diagnostics)
        worst_candidates.sort(key=lambda x: x["score"], reverse=True)
        worst5 = worst_candidates[:5]
        worst_panels = []
        for rank, item in enumerate(worst5, start=1):
            p = item["path"]
            r = item["representation"]
            f = item["frame"]
            ref_im = raw_runs[p]["all-mesh"]["images"][f]
            cand_im = raw_runs[p][r]["images"][f]
            d_urls = page.evaluate(
                CAPTURE_DIAG_AT_FRAME_JS,
                {
                    "pathName": p,
                    "rep": r,
                    "targetFrame": f,
                    "dt": dt,
                    "seed": args.seed,
                    "width": args.width,
                    "height": args.height,
                    "modes": [1, 4],
                },
            )
            sil_im = decode_png(d_urls["1"])
            shim_im = decode_png(d_urls["4"])
            make_sheet(
                [
                    (f"Ref all-mesh ({p} f={f})", ref_im),
                    (f"Worst #{rank}: {r} (sil={item['silhouetteDisagreement']:.3f})", cand_im),
                    (f"{r} Silhouette", sil_im),
                    (f"{r} Shimmer (tree={item['shimmerMutTree']:.4f})", shim_im),
                ],
                out_dir / f"worst_{rank}_{p}_{r}_f{f}.png",
                cols=2,
            )
            worst_panels.append((f"#{rank} {p}/{r} f={f} sil={item['silhouetteDisagreement']:.3f} shim={item['shimmerMutTree']:.4f}", cand_im))

        make_sheet(worst_panels, out_dir / "worst5_overview.png", cols=2)
        browser.close()

    assert not page_errors, f"Page errors: {page_errors}"

    report = {
        "scene": "forest-lod",
        "renderer": renderer,
        "resolution": [args.width, args.height],
        "seed": args.seed,
        "framesPerRun": args.frames,
        "closeUpHookAvailable": closeup_hook,
        "determinismMaxDiff": det_diff,
        "summary": summary_rows,
        "worst5": worst5,
    }
    (out_dir / "results.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))

    # Acceptance assertions: parallax-impostors and lod-2band must beat upright-cards on silhouette & beauty error vs all-mesh,
    # and lod-2band must stay within reference (all-mesh) shimmer bounds.
    by_pr = {(row["path"], row["representation"]): row for row in summary_rows}
    for p in paths:
        assert by_pr[(p, "parallax-impostors")]["meanSilhouetteDisagreement"] < by_pr[(p, "upright-cards")]["meanSilhouetteDisagreement"], p
        assert by_pr[(p, "lod-2band")]["meanSilhouetteDisagreement"] < by_pr[(p, "upright-cards")]["meanSilhouetteDisagreement"], p
        assert by_pr[(p, "parallax-impostors")]["meanBeautyLumMae"] < by_pr[(p, "upright-cards")]["meanBeautyLumMae"], p
        assert by_pr[(p, "lod-2band")]["meanBeautyLumMae"] < by_pr[(p, "upright-cards")]["meanBeautyLumMae"], p
        assert by_pr[(p, "lod-2band")]["meanMotionCompLumErrorTree"] <= by_pr[(p, "all-mesh")]["meanMotionCompLumErrorTree"] * 1.05, p
    return 0


if __name__ == "__main__":
    sys.exit(main())
