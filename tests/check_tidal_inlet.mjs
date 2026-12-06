#!/usr/bin/env node
/**
 * Independent WebGL2 verification & visual QA suite for tidal-inlet & shader-skills viewer.
 *
 * Uses Node v26 native WebSocket + fetch + Chrome DevTools Protocol (CDP),
 * trying default ANGLE/Metal first and falling back to SwiftShader if unavailable.
 *
 * Usage:
 *   node tests/check_tidal_inlet.mjs [--phase1] [--phase2] [--no-harness] [--save-gallery] [--out-dir <dir>]
 */

import { spawn } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, '..');
const CHROME_BIN = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.webp': 'image/webp',
  '.glsl': 'text/plain; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
};

function parseArgs(argv) {
  const opts = {
    phase1: false,
    phase2: false,
    harness: true,
    saveGallery: false,
    outDir: null,
  };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--phase1') opts.phase1 = true;
    else if (a === '--phase2') opts.phase2 = true;
    else if (a === '--no-harness') opts.harness = false;
    else if (a === '--save-gallery') opts.saveGallery = true;
    else if (a === '--out-dir' && i + 1 < argv.length) opts.outDir = argv[++i];
    else throw new Error(`Unknown argument: ${a}`);
  }
  if (!opts.phase1 && !opts.phase2) {
    opts.phase1 = true;
    opts.phase2 = true;
  }
  return opts;
}

function startStaticServer() {
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => {
      const reqPath = decodeURIComponent((req.url || '/').split('?')[0]);
      if (req.method === 'POST') {
        req.resume();
        res.writeHead(204);
        res.end();
        return;
      }
      const safeRel = reqPath === '/' ? 'gallery/studies.html' : reqPath.replace(/^\/+/, '');
      const fullPath = path.resolve(ROOT, safeRel);
      if (!fullPath.startsWith(ROOT)) {
        res.writeHead(403);
        res.end('Forbidden');
        return;
      }
      fs.readFile(fullPath, (err, data) => {
        if (err) {
          res.writeHead(404);
          res.end('Not found');
          return;
        }
        const ext = path.extname(fullPath);
        res.writeHead(200, { 'Content-Type': MIME_TYPES[ext] || 'application/octet-stream' });
        res.end(data);
      });
    });
    server.on('error', reject);
    server.listen(0, '127.0.0.1', () => {
      const addr = server.address();
      resolve({ server, port: addr.port, baseUrl: `http://127.0.0.1:${addr.port}` });
    });
  });
}

class CdpClient {
  constructor(ws) {
    this.ws = ws;
    this.nextId = 1;
    this.pending = new Map();
    this.events = [];
    ws.onmessage = (ev) => {
      const msg = JSON.parse(ev.data);
      if (msg.id && this.pending.has(msg.id)) {
        const { resolve, reject } = this.pending.get(msg.id);
        this.pending.delete(msg.id);
        if (msg.error) reject(new Error(`${msg.error.code}: ${msg.error.message}`));
        else resolve(msg.result);
      } else if (msg.method) {
        this.events.push(msg);
      }
    };
  }
  send(method, params = {}) {
    const id = this.nextId++;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }
  async evaluate(expression) {
    const res = await this.send('Runtime.evaluate', {
      expression,
      awaitPromise: true,
      returnByValue: true,
    });
    if (res.exceptionDetails) {
      const desc = res.exceptionDetails.exception?.description || res.exceptionDetails.text || 'Eval error';
      throw new Error(desc);
    }
    return res.result?.value;
  }
  async waitFor(predicateJs, timeoutMs = 60000, pollMs = 150) {
    const start = Date.now();
    while (Date.now() - start < timeoutMs) {
      const ok = await this.evaluate(`Boolean(${predicateJs})`);
      if (ok) return;
      await new Promise((r) => setTimeout(r, pollMs));
    }
    throw new Error(`Timeout waiting for: ${predicateJs}`);
  }
  close() {
    this.ws.close();
  }
}

async function launchChrome(extraArgs = []) {
  const userDataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'check-tidal-'));
  const args = [
    '--headless=new',
    '--remote-debugging-port=0',
    `--user-data-dir=${userDataDir}`,
    '--no-first-run',
    '--no-default-browser-check',
    '--ignore-gpu-blocklist',
    ...extraArgs,
    'about:blank',
  ];
  const chrome = spawn(CHROME_BIN, args, { stdio: ['ignore', 'pipe', 'pipe'] });
  const wsUrl = await new Promise((resolve, reject) => {
    let buf = '';
    let settled = false;
    const timer = setTimeout(() => {
      if (!settled) {
        settled = true;
        reject(new Error(`Chrome startup timeout. stderr:\n${buf}`));
      }
    }, 15000);
    chrome.stderr.on('data', (chunk) => {
      buf += chunk.toString();
      const m = buf.match(/DevTools listening on (ws:\/\/[^\s]+)/);
      if (m && !settled) {
        settled = true;
        clearTimeout(timer);
        resolve(m[1]);
      }
    });
    chrome.once('exit', (code) => {
      if (!settled) {
        settled = true;
        clearTimeout(timer);
        reject(new Error(`Chrome exited early (${code}). stderr:\n${buf}`));
      }
    });
  });

  const port = new URL(wsUrl).port;
  const targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
  const pageTarget = targets.find((t) => t.type === 'page') || targets[0];
  const ws = new WebSocket(pageTarget.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    ws.onopen = resolve;
    ws.onerror = (e) => reject(new Error(`WebSocket error: ${e.message || e}`));
  });
  const cdp = new CdpClient(ws);
  await cdp.send('Runtime.enable');
  await cdp.send('Page.enable');

  const cleanup = async () => {
    try { cdp.close(); } catch {}
    await new Promise((resolve) => {
      chrome.once('exit', resolve);
      chrome.kill('SIGKILL');
      setTimeout(resolve, 1000);
    });
    try { fs.rmSync(userDataDir, { recursive: true, force: true }); } catch {}
  };

  return { cdp, cleanup };
}

async function openWebGL2Browser() {
  for (const [label, extraArgs] of [
    ['ANGLE/Metal (default)', []],
    ['SwiftShader fallback', ['--enable-unsafe-swiftshader']],
  ]) {
    let session;
    try {
      session = await launchChrome(extraArgs);
      const info = await session.cdp.evaluate(`(() => {
        const c = document.createElement('canvas');
        const gl = c.getContext('webgl2', { preserveDrawingBuffer: true, antialias: false });
        if (!gl) return { ok: false };
        const dbg = gl.getExtension('WEBGL_debug_renderer_info');
        return {
          ok: true,
          renderer: dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
          vendor: dbg ? gl.getParameter(dbg.UNMASKED_VENDOR_WEBGL) : gl.getParameter(gl.VENDOR),
          glRenderer: gl.getParameter(gl.RENDERER),
          floatTex: !!gl.getExtension('EXT_color_buffer_float'),
        };
      })()`);
      if (info && info.ok && info.floatTex) {
        return { ...session, info, label };
      }
      await session.cleanup();
    } catch (err) {
      if (session) await session.cleanup();
      console.warn(`WebGL2 init failed under ${label}: ${err.message}`);
    }
  }
  throw new Error('Could not initialize WebGL2 with EXT_color_buffer_float in headless Chrome');
}

function saveDataUrlPng(dataUrl, outPath) {
  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  const b64 = dataUrl.split(',', 2)[1];
  fs.writeFileSync(outPath, Buffer.from(b64, 'base64'));
}

function assert(cond, msg) {
  if (!cond) throw new Error(`ASSERTION FAILED: ${msg}`);
}

async function navigateAndWaitViewer(cdp, url) {
  await cdp.send('Page.navigate', { url });
  await cdp.waitFor("document.readyState === 'complete' && window.VIEWER && window.VIEWER.gl && !document.getElementById('error').textContent", 30000);
  const hashIdx = url.indexOf('#');
  const wantedScene = hashIdx >= 0 ? url.slice(hashIdx + 1) : '';
  // Pause live RAF loop and ensure hash scene is loaded (hash-only CDP navigate doesn't reload page)
  await cdp.evaluate(`(async () => {
    const btn = document.getElementById('play');
    if (btn && btn.textContent === 'Pause') btn.click();
    const wanted = ${JSON.stringify(wantedScene)};
    const menu = document.getElementById('scene');
    if (wanted && menu && menu.value !== wanted) {
      menu.value = wanted;
      menu.dispatchEvent(new Event('change'));
      await new Promise((r) => setTimeout(r, 30));
    }
    const err = document.getElementById('error').textContent;
    if (err) throw new Error(err);
    return true;
  })()`);
}

async function injectViewerHelpers(cdp) {
  return await cdp.evaluate(`(() => {
    const V = window.VIEWER;
    if (!V) throw new Error('window.VIEWER missing');
    window.__qa = {
      smoothstep(e0, e1, x) {
        const t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)));
        return t * t * (3 - 2 * t);
      },
      inletCenterZ(x) {
        const s = this.smoothstep(2.0, 10.0, Math.abs(x));
        return s * (2.6 * Math.sin(0.14 * x) + 1.15 * Math.sin(0.27 * x + 0.7));
      },
      inletErodibility(x, z) {
        if (Math.abs(x) < 2.2) return 0.0;
        const zc = this.inletCenterZ(x);
        const distC = Math.abs(z - zc);
        const halfW = this.smoothstep(1.8, 7.0, Math.abs(x)) * (4.1 + 0.65 * Math.sin(0.12 * x) - 3.2) + 3.2;
        const bank = this.smoothstep(halfW * 0.55, halfW * 1.45, distC);
        return bank > 0.7 ? 0.15 : 0.85;
      },
      setParams(p) {
        for (const [k, v] of Object.entries(p)) {
          V.parameters[k] = v;
        }
      },
      setDt(dt) {
        if (V.scene && V.scene.clock) V.scene.clock.fixedDt = dt;
      },
      getDt() {
        return V.scene?.clock?.fixedDt ?? 0.025;
      },
      readTargetInfo(name) {
        const res = V.readTarget(name);
        if (res && res.data) return res;
        // Fallback if readTarget returns a raw Float32Array
        const entry = V.pipelineTargets?.[name];
        const t = entry?.curr || entry?.read || entry;
        return { width: t.w, height: t.h, data: res };
      },
      measureState() {
        const st = this.readTargetInfo('state');
        const dg = this.readTargetInfo('diag');
        const w = st.width, h = st.height;
        const dx = 48.0 / w, dy = 32.0 / h, cellArea = dx * dy;
        let vol = 0, minDepth = Infinity, maxDepth = -Infinity;
        let bedPlusSed = 0, nonFinite = 0;
        let maxSpeed = 0, maxAbsVel = 0;
        let ledgerSum = 0, sedLedgerSum = 0;
        const sd = st.data, dd = dg.data;
        for (let i = 0; i < w * h; i++) {
          const o = i * 4;
          const bed = sd[o], depth = sd[o + 1], sed = sd[o + 2], wet = sd[o + 3];
          const vx = dd[o], vz = dd[o + 1], leg = dd[o + 2], sleg = dd[o + 3];
          if (!Number.isFinite(bed) || !Number.isFinite(depth) || !Number.isFinite(sed) || !Number.isFinite(wet) ||
              !Number.isFinite(vx) || !Number.isFinite(vz) || !Number.isFinite(leg) || !Number.isFinite(sleg)) {
            nonFinite++;
            continue;
          }
          vol += depth * cellArea;
          bedPlusSed += (bed + sed) * cellArea;
          if (depth < minDepth) minDepth = depth;
          if (depth > maxDepth) maxDepth = depth;
          const spd = Math.hypot(vx, vz);
          if (spd > maxSpeed) maxSpeed = spd;
          maxAbsVel = Math.max(maxAbsVel, Math.abs(vx), Math.abs(vz));
          ledgerSum += leg;
          sedLedgerSum += sleg;
        }
        return {
          w, h, dx, dy, cellArea, vol, bedPlusSed, minDepth, maxDepth,
          nonFinite, maxSpeed, maxAbsVel,
          ledger: ledgerSum,
          ledgerScaled: ledgerSum * cellArea,
          sedLedger: sedLedgerSum,
          sedLedgerScaled: sedLedgerSum * cellArea,
        };
      },
      sampleProbes(xs) {
        const st = this.readTargetInfo('state');
        const w = st.width, h = st.height, sd = st.data;
        return xs.map((x) => {
          const z = this.inletCenterZ(x);
          const col = Math.max(0, Math.min(w - 1, Math.floor(((x + 24.0) / 48.0) * w)));
          const row = Math.max(0, Math.min(h - 1, Math.floor(((z + 16.0) / 32.0) * h)));
          const o = (row * w + col) * 4;
          return { x, z, col, row, bed: sd[o], h: sd[o + 1], sed: sd[o + 2], wet: sd[o + 3] };
        });
      },
    };
    return {
      simW: window.__qa.readTargetInfo('state').width,
      simH: window.__qa.readTargetInfo('state').height,
      fixedDt: window.__qa.getDt(),
      params: { ...V.parameters },
      modes: V.scene.modes,
    };
  })()`);
}

async function runGateA(cdp, dt) {
  const res = await cdp.evaluate(`(async () => {
    const qa = window.__qa, V = window.VIEWER;
    const steps = Math.round(1000 * (qa.baseDt / ${dt}));
    qa.setDt(${dt});
    qa.setParams({ INIT_MODE: 1, BOUNDARY_MODE: 0, GATE_OPEN: 1, SEDIMENT_RATE: 0 });
    V.reset();
    const initSt = qa.readTargetInfo('state');
    const h0 = new Float32Array(initSt.width * initSt.height);
    for (let i = 0; i < h0.length; i++) h0[i] = initSt.data[i * 4 + 1];
    const m0 = qa.measureState();

    V.advanceSimulation(steps);
    const endSt = qa.readTargetInfo('state');
    const m1 = qa.measureState();

    let maxDepthDrift = 0;
    for (let i = 0; i < h0.length; i++) {
      const d = Math.abs(endSt.data[i * 4 + 1] - h0[i]);
      if (d > maxDepthDrift) maxDepthDrift = d;
    }
    const massResidual = Math.abs(m1.vol - m0.vol);
    return {
      dt: ${dt}, steps, V0: m0.vol, V1: m1.vol,
      maxUnintendedFlow: m1.maxAbsVel,
      maxSpeed: m1.maxSpeed,
      maxDepthDrift,
      massResidual,
      nonFinite: m1.nonFinite,
      glErr: V.gl.getError(),
    };
  })()`);
  assert(res.glErr === 0, `Gate A glErr=${res.glErr}`);
  assert(res.nonFinite === 0, `Gate A nonFinite=${res.nonFinite}`);
  assert(res.maxUnintendedFlow < 1e-5, `Gate A dt=${dt}: maxUnintendedFlow=${res.maxUnintendedFlow} >= 1e-5`);
  assert(res.maxDepthDrift < 1e-5, `Gate A dt=${dt}: maxDepthDrift=${res.maxDepthDrift} >= 1e-5`);
  assert(res.massResidual < 1e-5, `Gate A dt=${dt}: massResidual=${res.massResidual} >= 1e-5`);
  return res;
}

async function runGateB(cdp, dt) {
  const res = await cdp.evaluate(`(() => {
    const qa = window.__qa, V = window.VIEWER;
    const steps = Math.round(1000 * (qa.baseDt / ${dt}));
    qa.setDt(${dt});
    qa.setParams({ INIT_MODE: 0, BOUNDARY_MODE: 0, GATE_OPEN: 1, SEDIMENT_RATE: 0 });
    V.reset();
    const m0 = qa.measureState();
    V.advanceSimulation(steps);
    const m1 = qa.measureState();
    const relResidual = Math.abs(m1.vol - m0.vol) / Math.max(m0.vol, 1e-12);
    return {
      dt: ${dt}, steps, V0: m0.vol, V1: m1.vol,
      relResidual,
      ledger: m1.ledger,
      minDepth: m1.minDepth,
      nonFinite: m1.nonFinite,
      glErr: V.gl.getError(),
    };
  })()`);
  assert(res.glErr === 0, `Gate B glErr=${res.glErr}`);
  assert(res.nonFinite === 0, `Gate B nonFinite=${res.nonFinite}`);
  assert(res.minDepth >= 0, `Gate B dt=${dt}: minDepth=${res.minDepth} < 0`);
  assert(Math.abs(res.ledger) < 1e-7, `Gate B dt=${dt}: ledger=${res.ledger} != 0`);
  assert(res.relResidual < 1e-4, `Gate B dt=${dt}: relResidual=${res.relResidual} >= 1e-4`);
  return res;
}

async function runGateC(cdp, dt) {
  const res = await cdp.evaluate(`(() => {
    const qa = window.__qa, V = window.VIEWER;
    const scale = Math.round(qa.baseDt / ${dt});
    const chunk = 5 * scale;
    const maxSteps = 2000 * scale;
    qa.setDt(${dt});
    qa.setParams({ INIT_MODE: 0, BOUNDARY_MODE: 1, GATE_OPEN: 1, SEDIMENT_RATE: 0 });
    V.reset();
    const xs = [3, 10, 18];
    const p0 = qa.sampleProbes(xs);
    const arrivals = [null, null, null];
    const peakH = [p0[0].h, p0[1].h, p0[2].h];
    for (let s = chunk; s <= maxSteps; s += chunk) {
      V.advanceSimulation(chunk);
      const p = qa.sampleProbes(xs);
      for (let k = 0; k < 3; k++) {
        if (p[k].h > peakH[k]) peakH[k] = p[k].h;
        if (arrivals[k] === null && p[k].h > p0[k].h + 0.02) {
          arrivals[k] = s * ${dt};
        }
      }
      if (arrivals.every((a) => a !== null) && s >= 600 * scale) break;
    }
    return { dt: ${dt}, arrivals, peakH, p0h: p0.map((p) => p.h), glErr: V.gl.getError() };
  })()`);
  assert(res.glErr === 0, `Gate C glErr=${res.glErr}`);
  const [t1, t2, t3] = res.arrivals;
  assert(t1 !== null && t2 !== null && t3 !== null, `Gate C dt=${dt}: probe(s) never arrived: ${JSON.stringify(res.arrivals)}`);
  assert(0 < t1 && t1 < t2 && t2 < t3, `Gate C dt=${dt}: arrival order invalid: ${JSON.stringify(res.arrivals)}`);
  return res;
}

async function runGateD(cdp, boundaryMode, dt) {
  const res = await cdp.evaluate(`(() => {
    const qa = window.__qa, V = window.VIEWER;
    const steps = Math.round(1000 * (qa.baseDt / ${dt}));
    qa.setDt(${dt});
    qa.setParams({ INIT_MODE: 0, BOUNDARY_MODE: ${boundaryMode}, GATE_OPEN: 1, SEDIMENT_RATE: 0 });
    V.reset();
    const m0 = qa.measureState();
    V.advanceSimulation(steps);
    const m1 = qa.measureState();
    const dv = m1.vol - m0.vol;
    // Check both raw ledger (if stored in m^3) and area-scaled ledger (if stored in m depth)
    const errRaw = Math.abs(dv - m1.ledger) / Math.max(m0.vol, m1.vol, 1e-12);
    const errScaled = Math.abs(dv - m1.ledgerScaled) / Math.max(m0.vol, m1.vol, 1e-12);
    const unit = errRaw <= errScaled ? 'm3' : 'm_depth';
    const ledger = unit === 'm3' ? m1.ledger : m1.ledgerScaled;
    const relErr = Math.min(errRaw, errScaled);
    return {
      boundaryMode: ${boundaryMode}, dt: ${dt}, steps,
      V0: m0.vol, V1: m1.vol, dv, ledger, unit, relErr,
      errRaw, errScaled, nonFinite: m1.nonFinite, glErr: V.gl.getError(),
    };
  })()`);
  assert(res.glErr === 0, `Gate D glErr=${res.glErr}`);
  assert(res.nonFinite === 0, `Gate D nonFinite=${res.nonFinite}`);
  assert(Math.abs(res.ledger) > 0, `Gate D mode=${boundaryMode} dt=${dt}: ledger == 0`);
  assert(res.relErr < 1e-4, `Gate D mode=${boundaryMode} dt=${dt}: relErr=${res.relErr} >= 1e-4 (dv=${res.dv}, ledger=${res.ledger})`);
  return res;
}

async function runGateE(cdp, baseUrl, runHarness) {
  const report = {};

  // 1. Reaction-diffusion + all viewer scenes
  await navigateAndWaitViewer(cdp, `${baseUrl}/gallery/studies.html#reaction-diffusion`);
  report.viewerScenes = await cdp.evaluate(`(async () => {
    const V = window.VIEWER;
    const menu = document.getElementById('scene');
    const modes = document.getElementById('mode');
    const scenes = Array.from(menu.options).map((o) => o.value);
    const meanRGB = {};
    for (const name of scenes) {
      menu.value = name;
      menu.dispatchEvent(new Event('change'));
      await new Promise((r) => setTimeout(r, 20));
      const err = document.getElementById('error').textContent;
      if (err) throw new Error(name + ': ' + err);
      const modeOpts = Array.from(modes.options).map((o) => o.value);
      if (modeOpts.length > 1) {
        modes.value = modeOpts[modeOpts.length - 1];
        modes.dispatchEvent(new Event('change'));
        modes.value = '0';
        modes.dispatchEvent(new Event('change'));
      }
      V.show();
      const gl = V.gl, c = V.canvas;
      const px = new Uint8Array(c.width * c.height * 4);
      gl.readPixels(0, 0, c.width, c.height, gl.RGBA, gl.UNSIGNED_BYTE, px);
      if (gl.getError() !== gl.NO_ERROR) throw new Error(name + ': WebGL error');
      let sum = 0;
      for (let i = 0; i < px.length; i += 4) sum += px[i] + px[i + 1] + px[i + 2];
      const mean = sum / (3 * c.width * c.height);
      if (!(mean > 2 && mean < 250)) throw new Error(name + ': bad mean RGB ' + mean);
      const shaders = [
        typeof image !== 'undefined' ? image : null,
        typeof buffer !== 'undefined' ? buffer : null,
        ...(typeof passes !== 'undefined' ? passes.map((p) => p.shader) : []),
      ];
      // Verify every art control uniform is active in at least one compiled program of the scene
      const live = Object.keys(V.parameters).every((k) =>
        shaders.some((sh) => sh && sh.p && gl.getUniformLocation(sh.p, k) !== null)
      );
      if (!live) throw new Error(name + ': inactive art control uniform');
      meanRGB[name] = +mean.toFixed(2);
    }

    // Reaction-diffusion deterministic reset + step 400 change > 0.1
    menu.value = 'reaction-diffusion';
    menu.dispatchEvent(new Event('change'));
    await new Promise((r) => setTimeout(r, 20));
    function readRD() {
      const t = targets[0], gl = V.gl;
      gl.bindFramebuffer(gl.FRAMEBUFFER, t.fb);
      const v = new Float32Array(t.w * t.h * 4);
      gl.readPixels(0, 0, t.w, t.h, gl.RGBA, gl.FLOAT, v);
      if (gl.getError() !== gl.NO_ERROR) throw new Error('RD readback failed');
      return v;
    }
    V.reset();
    const initial = new Float32Array(readRD());
    V.advanceSimulation(400);
    const evolved = new Float32Array(readRD());
    let changed = 0, low = 1, high = 0;
    for (let i = 0; i < evolved.length; i += 4) {
      const v = evolved[i + 1];
      if (!Number.isFinite(v)) throw new Error('RD nonfinite concentration');
      if (Math.abs(v - initial[i + 1]) > 0.08) changed++;
      low = Math.min(low, v);
      high = Math.max(high, v);
    }
    V.reset();
    const replay = new Float32Array(readRD());
    const repeat = initial.every((v, i) => v === replay[i]);
    const changedFrac = changed / (initial.length / 4);
    if (!repeat || !(changedFrac > 0.1) || !(low >= 0 && low < 0.1 && high > 0.1 && high < 1)) {
      throw new Error('RD failed: ' + JSON.stringify({ repeat, changedFrac, low, high }));
    }
    return { count: scenes.length, meanRGB, rd: { changedFrac: +changedFrac.toFixed(4), low: +low.toFixed(4), high: +high.toFixed(4), repeat } };
  })()`);

  // 2. build/harness.html (use SwiftShader just like CI tests/run_webgl.py so fp32 ULP tests match)
  if (runHarness) {
    const harnessPath = path.join(ROOT, 'build/harness.html');
    assert(fs.existsSync(harnessPath), 'build/harness.html missing; run python3 tests/build_harness.py first');
    const sw = await launchChrome(['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader']);
    try {
      await sw.cdp.send('Page.navigate', { url: `${baseUrl}/build/harness.html?w=320&h=180` });
      await sw.cdp.waitFor('window.DONE === true', 300000, 500);
      const hRes = await sw.cdp.evaluate(`(() => {
        const r = window.RESULTS;
        const compileFail = r.compile.filter((c) => !c.ok);
        const testFail = r.tests.filter((t) => !t.ok);
        const renderFail = r.renders.filter((x) => !x.ok);
        return {
          renderer: r.renderer,
          fatal: r.fatal || null,
          compileTotal: r.compile.length,
          compileFail,
          testTotal: r.tests.length,
          testFail,
          renderTotal: r.renders.length,
          renderFail,
        };
      })()`);
      assert(!hRes.fatal, `Harness fatal: ${hRes.fatal}`);
      assert(hRes.compileFail.length === 0, `Harness compile fails: ${JSON.stringify(hRes.compileFail)}`);
      assert(hRes.testFail.length === 0, `Harness property test fails: ${JSON.stringify(hRes.testFail)}`);
      assert(hRes.renderFail.length === 0, `Harness render fails: ${JSON.stringify(hRes.renderFail)}`);
      report.harness = {
        renderer: hRes.renderer,
        compile: `${hRes.compileTotal}/${hRes.compileTotal}`,
        tests: `${hRes.testTotal}/${hRes.testTotal}`,
        renders: `${hRes.renderTotal}/${hRes.renderTotal}`,
      };
    } finally {
      await sw.cleanup();
    }
  }
  return report;
}

async function runGateF(cdp, baseUrl) {
  await navigateAndWaitViewer(cdp, `${baseUrl}/gallery/studies.html#tidal-inlet`);
  await injectViewerHelpers(cdp);
  const results = [];
  for (const dim of [256, 512]) {
    const r = await cdp.evaluate(`(() => {
      const V = window.VIEWER, gl = V.gl;
      V.resizeGrid(${dim}, ${dim});
      V.reset();
      const warmup = 50;
      V.advanceSimulation(warmup);
      gl.finish();

      const N = 60;
      const simTimes = [];
      const drawTimes = [];
      const fpx = new Float32Array(4);
      const px = new Uint8Array(4);
      while (gl.getError() !== gl.NO_ERROR) {}
      for (let i = 0; i < N; i++) {
        const t0 = performance.now();
        V.stepPipeline ? V.stepPipeline() : V.advanceSimulation(1);
        gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, fpx);
        simTimes.push(performance.now() - t0);

        const t1 = performance.now();
        V.show();
        gl.bindFramebuffer(gl.FRAMEBUFFER, null);
        gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px);
        drawTimes.push(performance.now() - t1);
      }
      if (gl.getError() !== gl.NO_ERROR) throw new Error('Gate F WebGL error during benchmark');
      const pct = (arr, q) => {
        const s = [...arr].sort((a, b) => a - b);
        const idx = Math.min(s.length - 1, Math.max(0, Math.ceil(q * s.length) - 1));
        return +s[idx].toFixed(3);
      };
      // Count RGBA32F render targets allocated by pipelineTargets
      let targetTextures = 0;
      for (const t of Object.values(V.pipelineTargets || {})) {
        targetTextures += (t && t.pingPong) || (t && t.prev && t.curr) ? 2 : 1;
      }
      const peakBytes = targetTextures * ${dim} * ${dim} * 16;
      const dbg = gl.getExtension('WEBGL_debug_renderer_info');
      return {
        simGrid: '${dim}x${dim}',
        canvasRes: V.canvas.width + 'x' + V.canvas.height,
        warmupSteps: warmup,
        samples: N,
        renderer: dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
        simP50Ms: pct(simTimes, 0.50),
        simP95Ms: pct(simTimes, 0.95),
        drawP50Ms: pct(drawTimes, 0.50),
        drawP95Ms: pct(drawTimes, 0.95),
        targetTextures,
        peakRGBA32FBytes: peakBytes,
        peakRGBA32FMB: +(peakBytes / (1024 * 1024)).toFixed(2),
      };
    })()`);
    results.push(r);
  }
  return results;
}

async function runGateG(cdp, baseUrl, outDir) {
  await navigateAndWaitViewer(cdp, `${baseUrl}/gallery/studies.html#tidal-inlet`);
  await cdp.evaluate(`window.VIEWER.resizeGrid(256, 144)`);
  await injectViewerHelpers(cdp);
  const res = await cdp.evaluate(`(() => {
    const qa = window.__qa, V = window.VIEWER;
    const xs = [3, 10, 18];

    // Flood 1 with SEDIMENT_RATE = 1.0
    qa.setParams({ INIT_MODE: 0, BOUNDARY_MODE: 1, GATE_OPEN: 1, SEDIMENT_RATE: 1.0 });
    V.reset();
    const st0 = qa.readTargetInfo('state');
    const w = st0.width, h = st0.height, cellArea = (48.0 / w) * (32.0 / h);
    const bed0 = new Float32Array(w * h);
    const erodMask = new Float32Array(w * h);
    for (let r = 0; r < h; r++) {
      const z = ((r + 0.5) / h) * 32.0 - 16.0;
      for (let c = 0; c < w; c++) {
        const x = ((c + 0.5) / w) * 48.0 - 24.0;
        const idx = r * w + c;
        bed0[idx] = st0.data[idx * 4];
        erodMask[idx] = qa.inletErodibility(x, z);
      }
    }
    const m0 = qa.measureState();
    const p0_f1 = qa.sampleProbes(xs);
    const f1Arrivals = [null, null, null];
    const f1PeakH = [p0_f1[0].h, p0_f1[1].h, p0_f1[2].h];
    const dt = qa.getDt();

    for (let s = 5; s <= 2000; s += 5) {
      V.advanceSimulation(5);
      const p = qa.sampleProbes(xs);
      for (let k = 0; k < 3; k++) {
        if (p[k].h > f1PeakH[k]) f1PeakH[k] = p[k].h;
        if (f1Arrivals[k] === null && p[k].h > p0_f1[k].h + 0.02) f1Arrivals[k] = +(s * dt).toFixed(3);
      }
    }
    const m1 = qa.measureState();
    const st1 = qa.readTargetInfo('state');
    let maxMasonryDelta = 0, maxCreekScour = 0, maxCreekDeposit = 0;
    const peakWet = new Float32Array(w * h);
    const peakH = new Float32Array(w * h);
    for (let i = 0; i < w * h; i++) {
      const dBed = st1.data[i * 4] - bed0[i];
      peakH[i] = st1.data[i * 4 + 1];
      peakWet[i] = st1.data[i * 4 + 3];
      if (erodMask[i] === 0.0) {
        maxMasonryDelta = Math.max(maxMasonryDelta, Math.abs(dBed));
      } else {
        if (dBed < 0) maxCreekScour = Math.max(maxCreekScour, -dBed);
        if (dBed > 0) maxCreekDeposit = Math.max(maxCreekDeposit, dBed);
      }
    }
    const sedErrRaw = Math.abs((m1.bedPlusSed - m0.bedPlusSed) - m1.sedLedger) / Math.max(Math.abs(m0.bedPlusSed), 1);
    const sedErrScaled = Math.abs((m1.bedPlusSed - m0.bedPlusSed) - m1.sedLedgerScaled) / Math.max(Math.abs(m0.bedPlusSed), 1);
    const sedMassResidual = Math.min(sedErrRaw, sedErrScaled);

    // Close gate & check wetness decay on exposed cells
    qa.setParams({ GATE_OPEN: 0 });
    V.advanceSimulation(400);
    const stDry = qa.readTargetInfo('state');
    let exposedWetSamples = 0, wetDecayCount = 0, maxWetDecay = 0;
    for (let i = 0; i < w * h; i++) {
      if (peakWet[i] > 0.8 && stDry.data[i * 4 + 1] < 0.005) {
        exposedWetSamples++;
        const dw = peakWet[i] - stDry.data[i * 4 + 3];
        if (dw > 0.01) wetDecayCount++;
        if (dw > maxWetDecay) maxWetDecay = dw;
      }
    }
    const bedBeforeFlood2 = new Float32Array(w * h);
    for (let i = 0; i < w * h; i++) bedBeforeFlood2[i] = stDry.data[i * 4];

    // Flood 2 with INIT_MODE = 3 (preserving changed bed)
    qa.setParams({ INIT_MODE: 3, BOUNDARY_MODE: 1, GATE_OPEN: 1, SEDIMENT_RATE: 1.0 });
    V.reset();
    const stF2Init = qa.readTargetInfo('state');
    let maxBedResetDrift = 0;
    for (let i = 0; i < w * h; i++) {
      maxBedResetDrift = Math.max(maxBedResetDrift, Math.abs(stF2Init.data[i * 4] - bedBeforeFlood2[i]));
    }
    const p0_f2 = qa.sampleProbes(xs);
    const f2Arrivals = [null, null, null];
    const f2PeakH = [p0_f2[0].h, p0_f2[1].h, p0_f2[2].h];
    for (let s = 5; s <= 2000; s += 5) {
      V.advanceSimulation(5);
      const p = qa.sampleProbes(xs);
      for (let k = 0; k < 3; k++) {
        if (p[k].h > f2PeakH[k]) f2PeakH[k] = p[k].h;
        if (f2Arrivals[k] === null && p[k].h > p0_f2[k].h + 0.02) f2Arrivals[k] = +(s * dt).toFixed(3);
      }
    }
    const f2EndProbes = qa.sampleProbes(xs);
    return {
      sedMassResidual,
      maxMasonryDelta,
      maxCreekScour,
      maxCreekDeposit,
      exposedWetSamples,
      wetDecayCount,
      maxWetDecay,
      maxBedResetDrift,
      f1Arrivals,
      f2Arrivals,
      f1PeakH: f1PeakH.map((v) => +v.toFixed(4)),
      f2PeakH: f2PeakH.map((v) => +v.toFixed(4)),
      f2EndProbes,
      nonFinite: qa.measureState().nonFinite,
      glErr: V.gl.getError(),
    };
  })()`);

  assert(res.glErr === 0, `Gate G glErr=${res.glErr}`);
  assert(res.nonFinite === 0, `Gate G nonFinite=${res.nonFinite}`);
  assert(res.sedMassResidual < 1e-4, `Gate G sedMassResidual=${res.sedMassResidual} >= 1e-4`);
  assert(res.maxMasonryDelta < 1e-6, `Gate G masonry eroded! maxMasonryDelta=${res.maxMasonryDelta}`);
  assert(res.maxCreekScour > 1e-3 && res.maxCreekDeposit > 1e-3, `Gate G insufficient scour/deposit: scour=${res.maxCreekScour}, dep=${res.maxCreekDeposit}`);
  assert(res.wetDecayCount > 0 && res.maxWetDecay > 0.01, `Gate G wetness did not decay: ${JSON.stringify({ exposed: res.exposedWetSamples, wetDecayCount: res.wetDecayCount, maxWetDecay: res.maxWetDecay })}`);
  assert(res.maxBedResetDrift < 1e-6, `Gate G INIT_MODE=3 did not preserve bed! maxBedResetDrift=${res.maxBedResetDrift}`);

  // Render hero & diagnostic screenshots for visual inspection
  if (outDir) {
    await captureScreenshots(cdp, baseUrl, outDir, false, 1.0);
  }
  return res;
}

async function captureScreenshots(cdp, baseUrl, outDir, saveGallery, sedimentRate = 0.0) {
  await navigateAndWaitViewer(cdp, `${baseUrl}/gallery/studies.html#tidal-inlet`);
  await injectViewerHelpers(cdp);
  const shots = await cdp.evaluate(`(() => {
    const qa = window.__qa, V = window.VIEWER;
    qa.setParams({ INIT_MODE: 0, BOUNDARY_MODE: 2, GATE_OPEN: 1.0, SEDIMENT_RATE: ${sedimentRate} });
    V.reset();
    V.advanceSimulation(600);
    const modeSel = document.getElementById('mode');
    const modes = Array.from(modeSel.options).map((o) => ({ val: o.value, text: o.text }));
    const captures = {};
    for (const m of modes) {
      modeSel.value = m.val;
      modeSel.dispatchEvent(new Event('change'));
      V.show();
      captures[m.val] = V.canvas.toDataURL('image/png');
    }
    modeSel.value = '0';
    modeSel.dispatchEvent(new Event('change'));
    V.show();
    return { modes, captures };
  })()`);

  for (const m of shots.modes) {
    const p = path.join(outDir, `tidal-inlet-mode-${m.val}.png`);
    saveDataUrlPng(shots.captures[m.val], p);
  }
  const heroOut = path.join(outDir, 'tidal-inlet-hero.png');
  saveDataUrlPng(shots.captures['0'], heroOut);
  if (saveGallery) {
    saveDataUrlPng(shots.captures['0'], path.join(ROOT, 'gallery/tidal-inlet.png'));
  }
  return shots.modes.map((m) => ({
    mode: m.val,
    label: m.text,
    path: path.join(outDir, `tidal-inlet-mode-${m.val}.png`),
  }));
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  const outDir = opts.outDir || path.join(ROOT, 'build/tidal-inlet-qa');
  const { server, baseUrl } = await startStaticServer();
  const browser = await openWebGL2Browser();

  try {
    console.log(`WebGL2: ${browser.label}`);
    console.log(`RENDERER: ${browser.info.glRenderer}`);
    console.log(`UNMASKED_RENDERER_WEBGL: ${browser.info.renderer}`);

    const summary = {
      webgl: browser.label,
      renderer: browser.info.renderer,
      glRenderer: browser.info.glRenderer,
    };

    if (opts.phase1) {
      await navigateAndWaitViewer(browser.cdp, `${baseUrl}/gallery/studies.html#tidal-inlet`);
      const info = await injectViewerHelpers(browser.cdp);
      await browser.cdp.evaluate(`window.__qa.baseDt = ${info.fixedDt};`);
      const dt1 = info.fixedDt;
      const dt2 = dt1 / 2;
      console.log(`tidal-inlet grid=${info.simW}x${info.simH}, dt1=${dt1}, dt2=${dt2}`);

      console.log('--- Gate A (Lake-at-rest) ---');
      summary.gateA = [await runGateA(browser.cdp, dt1), await runGateA(browser.cdp, dt2)];
      console.log('Gate A PASS:', JSON.stringify(summary.gateA));

      console.log('--- Gate B (Closed basin conservation) ---');
      summary.gateB = [await runGateB(browser.cdp, dt1), await runGateB(browser.cdp, dt2)];
      console.log('Gate B PASS:', JSON.stringify(summary.gateB));

      console.log('--- Gate C (3-probe wave arrival) ---');
      summary.gateC = [await runGateC(browser.cdp, dt1), await runGateC(browser.cdp, dt2)];
      console.log('Gate C PASS:', JSON.stringify(summary.gateC));

      console.log('--- Gate D (Boundary mass ledger) ---');
      summary.gateD = [
        await runGateD(browser.cdp, 1, dt1),
        await runGateD(browser.cdp, 1, dt2),
        await runGateD(browser.cdp, 2, dt1),
        await runGateD(browser.cdp, 2, dt2),
      ];
      console.log('Gate D PASS:', JSON.stringify(summary.gateD));

      console.log('--- Gate E (Regression: viewer + harness) ---');
      summary.gateE = await runGateE(browser.cdp, baseUrl, opts.harness);
      console.log('Gate E PASS:', JSON.stringify({ ...summary.gateE, viewerScenes: { count: summary.gateE.viewerScenes.count, rd: summary.gateE.viewerScenes.rd } }));

      console.log('--- Gate F (Benchmarks 256x256 and 512x512) ---');
      summary.gateF = await runGateF(browser.cdp, baseUrl);
      console.log('Gate F PASS:', JSON.stringify(summary.gateF));

      summary.phase1Screenshots = await captureScreenshots(browser.cdp, baseUrl, outDir, opts.saveGallery && !opts.phase2, 0.0);
    }

    if (opts.phase2) {
      console.log('--- Gate G (Mobile sediment + wetness + second flood) ---');
      summary.gateG = await runGateG(browser.cdp, baseUrl, outDir);
      if (opts.saveGallery) {
        await captureScreenshots(browser.cdp, baseUrl, outDir, true, 1.0);
      }
      console.log('Gate G PASS:', JSON.stringify(summary.gateG));
    }

    console.log('\nALL REQUESTED GATES PASSED');
  } finally {
    await browser.cleanup();
    server.closeAllConnections?.();
    server.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
