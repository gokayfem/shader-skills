#!/usr/bin/env python3
"""Project 11 acceptance test for temporal-slate-reed in gallery/studies.html.

Exercises deterministic replay across all 5 camera-path fixtures (still, strafe,
wind-only, disocclusion, cut), verifies history rejection on cuts/disocclusions
and parameter changes, measures whole-image vs disoccluded vs mutually-visible
temporal errors, bright-trail survival, deterministic replay, and GPU timings,
and saves diagnostic & trail strips to build/temporal-reproject/.
"""
from __future__ import annotations

import argparse
import base64
import json
import sys
from pathlib import Path

from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "build" / "temporal-reproject"

EVAL_PATH_JS = """
({pathName, frames, dt, seed, width, height, captureFrame, stripFrames}) => {
  const api = window.VIEWER_API;
  if (!api) throw Error('VIEWER_API unavailable');
  api.setPlaying(false);
  api.setSeed(seed);
  api.setResolution(width, height);
  api.setMode(0);
  api.setPath(pathName);

  const w = width, h = height, n = w * h;
  const tonemapLum = (r, g, b) => {
    const tr = r / (1 + Math.max(r, 0));
    const tg = g / (1 + Math.max(g, 0));
    const tb = b / (1 + Math.max(b, 0));
    const sr = Math.pow(Math.min(Math.max(tr, 0), 1), 1 / 2.2);
    const sg = Math.pow(Math.min(Math.max(tg, 0), 1), 1 / 2.2);
    const sb = Math.pow(Math.min(Math.max(tb, 0), 1), 1 / 2.2);
    return 0.2126 * sr + 0.7152 * sg + 0.0722 * sb;
  };

  let prevAccum = null;
  let prevRaw = null;
  let prevMeta = null;
  const trailRun = new Uint16Array(n);
  let maxTrailFrames = 0;
  let trailEvents = 0;

  let wholeSum = 0, wholeCount = 0;
  let disoccSum = 0, disoccCount = 0;
  let mutSum = 0, mutCount = 0;
  let mutMcSum = 0, mutMcCount = 0;
  let waterAfterReedSum = 0, waterAfterReedMax = 0, waterAfterReedCount = 0;
  let waterReflDisoccSum = 0, waterReflDisoccMax = 0, waterReflDisoccCount = 0;
  let waterStableCount = 0, waterFalseRejCount = 0;
  let cutChecked = false, cutRejectedPct = 0, cutMaxRawDiff = 0;
  let maxAgeSeen = 0, minDisoccPct = 100, maxDisoccPct = 0;
  const frameSamplesMs = [];
  let warmupMs = 0;
  const probe = new Uint8Array(4);

  const captures = {};
  const stripSet = new Set(stripFrames || []);

  for (let f = 0; f < frames; f++) {
    const t0 = performance.now();
    if (f === 0) api.reset();
    else api.step(dt);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, probe);
    const ms = performance.now() - t0;
    if (f === 0) warmupMs = ms;
    else frameSamplesMs.push(ms);

    const st = api.getState();
    const raw = api.readTarget('raw');
    const meta = api.readTarget('meta');
    const accum = api.readTarget('accum');

    let nanCount = 0;
    let rejectedPx = 0;
    let fWhole = 0, fDisocc = 0, fDisoccN = 0, fMut = 0, fMutN = 0;
    let cutDiff = 0;

    for (let i = 0; i < n; i++) {
      const o = i * 4;
      const rr = raw[o], rg = raw[o + 1], rb = raw[o + 2];
      const ar = accum[o], ag = accum[o + 1], ab = accum[o + 2], age = accum[o + 3];
      if (!Number.isFinite(ar) || !Number.isFinite(ag) || !Number.isFinite(ab) || !Number.isFinite(age)) {
        nanCount++;
        continue;
      }
      if (age > maxAgeSeen) maxAgeSeen = age;
      const lRaw = tonemapLum(rr, rg, rb);
      const lAcc = tonemapLum(ar, ag, ab);
      const err = Math.abs(lAcc - lRaw);
      fWhole += err;

      if (st.cut) {
        const d = Math.max(Math.abs(ar - rr), Math.abs(ag - rg), Math.abs(ab - rb));
        if (d > cutDiff) cutDiff = d;
      }

      const rejected = age <= 1.25;
      if (rejected) {
        rejectedPx++;
        fDisocc += err;
        fDisoccN++;
      } else {
        fMut += err;
        fMutN++;
        if (prevAccum) {
          const u = meta[o + 2], v = meta[o + 3];
          if (u >= 0 && u <= 1 && v >= 0 && v <= 1) {
            const px = Math.min(w - 1, Math.max(0, Math.round(u * w - 0.5)));
            const py = Math.min(h - 1, Math.max(0, Math.round(v * h - 0.5)));
            const po = (py * w + px) * 4;
            const lPrev = tonemapLum(prevAccum[po], prevAccum[po + 1], prevAccum[po + 2]);
            mutMcSum += Math.abs(lAcc - lPrev);
            mutMcCount++;
          }
        }
      }

      // Bright-trail survival check: when a pixel's 3x3 raw neighborhood transitions from
      // bright history to dark (or on a camera cut), track how many consecutive frames
      // accumulated luminance remains > 0.08 brighter than the current 3x3 raw maximum
      // (distinguishes genuine stale ghost trails from stationary/edge subpixel TAA).
      if (prevAccum && pathName !== 'still') {
        const x = i % w, y = (i / w) | 0;
        let max3x3Raw = lRaw;
        for (let dy = -1; dy <= 1; dy++) {
          const yy = Math.min(h - 1, Math.max(0, y + dy));
          for (let dx = -1; dx <= 1; dx++) {
            const xx = Math.min(w - 1, Math.max(0, x + dx));
            const no = (yy * w + xx) * 4;
            const nl = tonemapLum(raw[no], raw[no + 1], raw[no + 2]);
            if (nl > max3x3Raw) max3x3Raw = nl;
          }
        }
        const lPrevAcc = tonemapLum(prevAccum[o], prevAccum[o + 1], prevAccum[o + 2]);
        const darkened = (lPrevAcc - max3x3Raw > 0.12) || (st.cut && (lPrevAcc - lRaw > 0.12));
        const trailExceeds = st.cut ? (lAcc - lRaw > 0.08) : (lAcc - max3x3Raw > 0.08);
        if ((darkened || trailRun[i] > 0) && trailExceeds) {
          if (trailRun[i] === 0) trailEvents++;
          trailRun[i]++;
          if (trailRun[i] > maxTrailFrames) maxTrailFrames = trailRun[i];
        } else {
          trailRun[i] = 0;
        }
      }

      // Wet-reflection disocclusion ghosting & false-rejection metrics on FEAT_WATER (meta.x == 2)
      if (prevRaw && prevMeta && f > 0 && !st.cut && Math.abs(meta[o] - 2.0) < 0.25) {
        const lPrevRaw = tonemapLum(prevRaw[o], prevRaw[o + 1], prevRaw[o + 2]);
        const prevIsReed = Math.abs(prevMeta[o] - 3.0) < 0.25;
        const prevIsWater = Math.abs(prevMeta[o] - 2.0) < 0.25;
        if (prevIsReed) {
          waterAfterReedSum += err;
          if (err > waterAfterReedMax) waterAfterReedMax = err;
          waterAfterReedCount++;
        }
        if (prevIsReed || (prevIsWater && Math.abs(lRaw - lPrevRaw) > 0.12)) {
          waterReflDisoccSum += err;
          if (err > waterReflDisoccMax) waterReflDisoccMax = err;
          waterReflDisoccCount++;
        }
        if (prevIsWater && Math.abs(lRaw - lPrevRaw) < 0.05) {
          waterStableCount++;
          if (rejected) waterFalseRejCount++;
        }
      }
    }

    if (nanCount > 0) throw Error(`NaN/Inf in ${pathName} frame ${f}: ${nanCount}`);

    if (f > 0) {
      wholeSum += fWhole / n;
      wholeCount++;
      if (fDisoccN > 0) {
        disoccSum += fDisocc / fDisoccN;
        disoccCount++;
      }
      if (fMutN > 0) {
        mutSum += fMut / fMutN;
        mutCount++;
      }
      const rPct = 100 * rejectedPx / n;
      if (rPct < minDisoccPct) minDisoccPct = rPct;
      if (rPct > maxDisoccPct) maxDisoccPct = rPct;
    }

    if (st.cut && f > 0) {
      cutChecked = true;
      cutRejectedPct = 100 * rejectedPx / n;
      cutMaxRawDiff = cutDiff;
    }

    // Capture diagnostic snapshots on requested frame or cut frame
    const wantDiag = (f === captureFrame) || (pathName === 'cut' && st.cut && f > 0);
    if (wantDiag) {
      const tag = (pathName === 'cut' && st.cut && f > 0) ? `cut_f${f}` : `f${f}`;
      // Capture beauty (mode 0) and debug modes (1=raw,2=motion,3=feat,4=depth,5=age,6=reject)
      // Safe because mode change on temporal scene only re-links & draws image pass without advancing Buffer C!
      const modePngs = {};
      for (const m of [0, 1, 2, 3, 4, 5, 6]) {
        api.setMode(m);
        modePngs[m] = canvas.toDataURL('image/png');
      }
      api.setMode(0);
      captures[tag] = { frame: f, time: st.time, cut: st.cut, rejectedPct: 100 * rejectedPx / n, modePngs };
    } else if (stripSet.has(f)) {
      const tag = `strip_f${String(f).padStart(2, '0')}`;
      const modePngs = {};
      for (const m of [1, 0, 5, 6, 2]) {
        api.setMode(m);
        modePngs[m] = canvas.toDataURL('image/png');
      }
      api.setMode(0);
      captures[tag] = { frame: f, time: st.time, cut: st.cut, rejectedPct: 100 * rejectedPx / n, modePngs };
    } else if (pathName === 'cut' && f >= captureFrame - 2 && f <= captureFrame + 3) {
      const tag = `seq_f${f}`;
      const modePngs = {};
      for (const m of [0, 1, 6]) {
        api.setMode(m);
        modePngs[m] = canvas.toDataURL('image/png');
      }
      api.setMode(0);
      captures[tag] = { frame: f, time: st.time, cut: st.cut, rejectedPct: 100 * rejectedPx / n, modePngs };
    }

    prevAccum = accum;
    prevRaw = raw;
    prevMeta = meta;
  }

  const sortedMs = [...frameSamplesMs].sort((a, b) => a - b);
  const pct = p => sortedMs.length ? sortedMs[Math.min(sortedMs.length - 1, Math.floor(p * (sortedMs.length - 1)))] : 0;

  return {
    path: pathName,
    frames,
    dt,
    width,
    height,
    warmupMs: Number(warmupMs.toFixed(2)),
    p50Ms: Number(pct(0.50).toFixed(2)),
    p95Ms: Number(pct(0.95).toFixed(2)),
    wholeImageError: Number((wholeSum / Math.max(wholeCount, 1)).toFixed(6)),
    disoccludedPixelError: Number((disoccSum / Math.max(disoccCount, 1)).toFixed(6)),
    mutuallyVisibleError: Number((mutSum / Math.max(mutCount, 1)).toFixed(6)),
    mutuallyVisibleMotionCompError: Number((mutMcSum / Math.max(mutMcCount, 1)).toFixed(6)),
    waterAfterReedDirectGhostErr: Number((waterAfterReedSum / Math.max(waterAfterReedCount, 1)).toFixed(6)),
    waterAfterReedDirectGhostMax: Number(waterAfterReedMax.toFixed(6)),
    waterAfterReedPixels: waterAfterReedCount,
    waterReflDisoccGhostErr: Number((waterReflDisoccSum / Math.max(waterReflDisoccCount, 1)).toFixed(6)),
    waterReflDisoccGhostMax: Number(waterReflDisoccMax.toFixed(6)),
    waterReflDisoccPixels: waterReflDisoccCount,
    waterFalseRejectionPct: Number((100 * waterFalseRejCount / Math.max(waterStableCount, 1)).toFixed(3)),
    minDisoccludedPct: Number(minDisoccPct.toFixed(3)),
    maxDisoccludedPct: Number(maxDisoccPct.toFixed(3)),
    maxHistoryAge: Number(maxAgeSeen.toFixed(2)),
    maxBrightTrailFrames: maxTrailFrames,
    brightTrailEvents: trailEvents,
    cutChecked,
    cutRejectedPct: Number(cutRejectedPct.toFixed(2)),
    cutMaxRawDiff: Number(cutMaxRawDiff.toFixed(6)),
    captures
  };
}
"""

EVAL_DETERMINISM_AND_RESET_JS = """
({seed, width, height}) => {
  const api = window.VIEWER_API;
  api.setPlaying(false);
  api.setResolution(width, height);
  api.setMode(0);

  // 1. Deterministic replay check (same seed, same dt, same path)
  api.replay('strafe', 12, {seed, width, height, dt: 1/60});
  const c1 = Array.from(api.readCanvas());
  const t1 = Array.from(api.readTarget('accum'));
  const s1 = api.getState();

  api.replay('strafe', 12, {seed, width, height, dt: 1/60});
  const c2 = Array.from(api.readCanvas());
  const t2 = Array.from(api.readTarget('accum'));
  const s2 = api.getState();

  let maxCanvasDiff = 0, maxFloatDiff = 0;
  for (let i = 0; i < c1.length; i++) maxCanvasDiff = Math.max(maxCanvasDiff, Math.abs(c1[i] - c2[i]));
  for (let i = 0; i < t1.length; i++) maxFloatDiff = Math.max(maxFloatDiff, Math.abs(t1[i] - t2[i]));

  // 2. Parameter-change history reset check
  api.replay('still', 8, {seed, width, height, dt: 1/60});
  const beforeReset = api.readTarget('accum');
  let maxAgeBefore = 0;
  for (let i = 3; i < beforeReset.length; i += 4) maxAgeBefore = Math.max(maxAgeBefore, beforeReset[i]);

  // Simulate UI parameter change via #controls input event
  const slider = document.querySelector('#controls input[type="range"]');
  if (!slider) throw Error('No parameter slider found for temporal-slate-reed');
  slider.value = String(Number(slider.value) + 0.15);
  slider.dispatchEvent(new Event('input', {bubbles: true}));
  const afterReset = api.readTarget('accum');
  let maxAgeAfter = 0;
  for (let i = 3; i < afterReset.length; i += 4) maxAgeAfter = Math.max(maxAgeAfter, afterReset[i]);

  return {
    deterministicCanvasMaxDiff: maxCanvasDiff,
    deterministicFloatMaxDiff: maxFloatDiff,
    frameSeedMatch: s1.frameSeed === s2.frameSeed,
    maxAgeBeforeParamReset: Number(maxAgeBefore.toFixed(2)),
    maxAgeAfterParamReset: Number(maxAgeAfter.toFixed(2))
  };
}
"""


def decode_png(data_url: str) -> Image.Image:
    from PIL import Image

    from io import BytesIO
    raw = base64.b64decode(data_url.split(",", 1)[1])
    return Image.open(BytesIO(raw)).convert("RGB")


def save_grid(panels: list[tuple[str, Image.Image]], out_path: Path, cols: int = 3) -> None:
    from PIL import Image, ImageDraw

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
    from playwright.sync_api import sync_playwright

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--width", type=int, default=480)
    parser.add_argument("--height", type=int, default=270)
    parser.add_argument("--seed", type=int, default=1337)
    parser.add_argument("--frames", type=int, default=36)
    parser.add_argument("--out-dir", type=Path, default=OUT_DIR)
    args = parser.parse_args()

    out_dir = args.out_dir
    if not out_dir.is_absolute():
        out_dir = ROOT / out_dir

    studies_html = ROOT / "gallery" / "studies.html"
    if not studies_html.is_file():
        raise SystemExit(f"Missing {studies_html}; run tests/build_gallery.py first")

    out_dir.mkdir(parents=True, exist_ok=True)
    path_specs = [
        ("still", args.frames, 1.0 / 60.0, args.frames - 1, []),
        ("strafe", args.frames, 1.0 / 30.0, args.frames // 2, []),
        ("wind-only", args.frames, 1.0 / 30.0, args.frames // 2, [6, 12, 24]),
        ("disocclusion", args.frames, 1.0 / 30.0, args.frames // 2, [6, 12, 24]),
        ("cut", 38, 1.0 / 60.0, 30, []),
    ]

    mode_labels = {
        0: "0: Accumulated",
        1: "1: Raw",
        2: "2: Motion",
        3: "3: Feature IDs",
        4: "4: Depth + ReflDepth",
        5: "5: History Age",
        6: "6: Rejection Mask",
    }

    all_metrics = []
    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        page = browser.new_page()
        page_errors = []
        page.on("pageerror", lambda err: page_errors.append(str(err)))
        page.goto(studies_html.as_uri() + "#temporal-slate-reed")
        page.wait_for_function("() => window.VIEWER_API && window.VIEWER_API.getState().scene === 'temporal-slate-reed'")
        renderer = page.evaluate("""() => {
            const dbg = gl.getExtension('WEBGL_debug_renderer_info');
            return dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
        }""")

        det_res = page.evaluate(
            EVAL_DETERMINISM_AND_RESET_JS,
            {"seed": args.seed, "width": args.width, "height": args.height},
        )

        for path_name, n_frames, dt, cap_frame, strip_frames in path_specs:
            res = page.evaluate(
                EVAL_PATH_JS,
                {
                    "pathName": path_name,
                    "frames": n_frames,
                    "dt": dt,
                    "seed": args.seed,
                    "width": args.width,
                    "height": args.height,
                    "captureFrame": cap_frame,
                    "stripFrames": strip_frames,
                },
            )
            captures = res.pop("captures")
            all_metrics.append(res)

            # Save diagnostic grids, motion strips, and individual beauty/raw/rejection PNGs
            seq_panels = []
            motion_strip_rows = []
            for tag, cap in sorted(captures.items(), key=lambda kv: (kv[1]["frame"], kv[0])):
                imgs = {int(m): decode_png(url) for m, url in cap["modePngs"].items()}
                if tag.startswith("seq_"):
                    for m in (0, 1, 6):
                        if m in imgs:
                            seq_panels.append((f"{path_name} {tag} {mode_labels[m]}", imgs[m]))
                elif tag.startswith("strip_"):
                    for m in (1, 0, 5, 6, 2):
                        if m in imgs:
                            motion_strip_rows.append((f"{path_name} f={cap['frame']} {mode_labels[m]}", imgs[m]))
                else:
                    panels = [(f"{path_name} {tag} {mode_labels[m]}", imgs[m]) for m in sorted(imgs)]
                    save_grid(panels, out_dir / f"{path_name}_{tag}_diagnostics.png", cols=3)
                    imgs[0].save(out_dir / f"{path_name}_{tag}_accum.png")
                    if 1 in imgs:
                        imgs[1].save(out_dir / f"{path_name}_{tag}_raw.png")
                    if 6 in imgs:
                        imgs[6].save(out_dir / f"{path_name}_{tag}_reject.png")
                    if path_name in ("wind-only", "disocclusion"):
                        for m in (1, 0, 5, 6, 2):
                            if m in imgs:
                                motion_strip_rows.append((f"{path_name} f={cap['frame']} {mode_labels[m]}", imgs[m]))
            if motion_strip_rows:
                save_grid(motion_strip_rows, out_dir / f"{path_name}_motion_strip.png", cols=5)
            if seq_panels:
                save_grid(seq_panels, out_dir / f"{path_name}_cut_trail_sequence.png", cols=3)

        browser.close()

    assert not page_errors, f"Page errors: {page_errors}"

    # Verify acceptance criteria
    assert det_res["deterministicCanvasMaxDiff"] == 0, det_res
    assert det_res["deterministicFloatMaxDiff"] == 0, det_res
    assert det_res["frameSeedMatch"], det_res
    assert det_res["maxAgeBeforeParamReset"] > 4.0, det_res
    assert det_res["maxAgeAfterParamReset"] <= 1.01, det_res

    by_path = {m["path"]: m for m in all_metrics}
    assert by_path["still"]["maxHistoryAge"] >= 20.0, by_path["still"]
    assert by_path["still"]["maxDisoccludedPct"] < 1.0, by_path["still"]
    assert by_path["strafe"]["maxDisoccludedPct"] > 0.5, by_path["strafe"]
    assert by_path["disocclusion"]["maxDisoccludedPct"] > 1.0, by_path["disocclusion"]
    assert by_path["cut"]["cutChecked"] and by_path["cut"]["cutRejectedPct"] == 100.0, by_path["cut"]
    assert by_path["cut"]["cutMaxRawDiff"] < 1e-4, by_path["cut"]
    for m in all_metrics:
        assert m["disoccludedPixelError"] < 1e-3, m
        assert m["maxBrightTrailFrames"] <= 1, m

    report = {
        "scene": "temporal-slate-reed",
        "renderer": renderer,
        "resolution": [args.width, args.height],
        "seed": args.seed,
        "determinismAndReset": det_res,
        "paths": all_metrics,
    }
    (out_dir / "results.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
