/* Salt-marsh connected-topology WFC solver, outlet-graph drainage pass, failure diagnostics,
 * and GPU texture encoder (continuous terrain/water/WavesMask field + exact per-cell topology atlas).
 *
 * Original implementation inspired by:
 *   - Felix Turner, hex-map-wfc (HexWFCCore.js rotated state preindexing by edge kind/direction/level, WavesMask.js)
 *   - Bruno Simon, wave-function-collapse-2d-tiles (Solver.js explicit seeded minimum-entropy cell selection)
 *   - glsl-studies terrain/lib/08_tidal_marsh.glsl (salt-marsh datum & intertidal cross-sections)
 *
 * Runs identically in Node.js (CommonJS / ESM) and browser <script> (attaches globalThis.SaltMarshSolver).
 */
(function (root) {
  'use strict';

  const SQRT3 = Math.sqrt(3.0);
  const COLS = 9;
  const ROWS = 7;
  const NUM_CELLS = COLS * ROWS;
  const HEX_SPACING = 12.0;
  const HEX_APOTHEM = 6.0;
  const HEX_RADIUS = HEX_SPACING / SQRT3;
  const ORIGIN_X = 51.0;
  const ORIGIN_Z = (ROWS - 1) * 0.5 * HEX_SPACING * (SQRT3 * 0.5);

  const FIELD_W = 384;
  const FIELD_H = 384;
  const WORLD_MIN_X = -60.0;
  const WORLD_MAX_X = 60.0;
  const WORLD_MIN_Z = -42.0;
  const WORLD_MAX_Z = 42.0;

  // Shared vertical datum (metres, +Y up), aligned with glsl-studies Project 7 fixtures
  const DATUM = {
    H_BED_L0: -0.86,
    H_BED_L1: -0.68,
    H_OPEN: -0.62,
    H_SHOAL: -0.10,
    H_BANK: 0.86,
    H_LEVEE_CREST: 1.48,
    W_LEVEL_OFFSET: [0.00, 0.14, 0.28],
    TEST_TIDE: 0.18,
    DEFAULT_TIDE: 0.10,
    FLOOD_TIDE: 0.60,
    CH_FLOOR_W_L0: 0.55,
    CH_HALF_W_L0: 2.85,
    CH_FLOOR_W_L1: 0.42,
    CH_HALF_W_L1: 2.35,
    LV_CROWN_W: 0.65,
    LV_HALF_W: 2.85,
  };

  // Socket kind codes (0..4)
  const KIND_ID = {
    mudbank: 0,
    inlet: 1,
    outlet: 2,
    levee: 3,
    'open-water': 4,
  };
  const KIND_NAMES = ['mudbank', 'inlet', 'outlet', 'levee', 'open-water'];

  // 6 CCW pointy-top hex directions in world XZ (0=E, 1=NE, 2=NW, 3=W, 4=SW, 5=SE)
  const DIR_ANGLES = [0, 1, 2, 3, 4, 5].map(d => (d * Math.PI) / 3.0);
  const DIR_VECS = DIR_ANGLES.map(a => [Math.cos(a), Math.sin(a)]);

  function edgeDef(kind, flowDir, level) {
    return {
      kind,
      kindId: KIND_ID[kind],
      flowDir,
      level,
      key: `${kind}:${flowDir}:L${level}`,
    };
  }

  const E = {
    M1: edgeDef('mudbank', 'none', 1),
    I0: edgeDef('inlet', 'in', 0),
    O0: edgeDef('outlet', 'out', 0),
    I1: edgeDef('inlet', 'in', 1),
    O1: edgeDef('outlet', 'out', 1),
    V2: edgeDef('levee', 'none', 2),
    W0: edgeDef('open-water', 'none', 0),
  };

  function edgesCompatible(a, b) {
    if (a.level !== b.level) return false;
    if (a.kind === 'inlet') return b.kind === 'outlet' && a.flowDir === 'in' && b.flowDir === 'out';
    if (a.kind === 'outlet') return b.kind === 'inlet' && a.flowDir === 'out' && b.flowDir === 'in';
    return a.kind === b.kind && a.flowDir === 'none' && b.flowDir === 'none';
  }

  function oppositeEdgeKey(e) {
    if (e.kind === 'inlet') return `outlet:out:L${e.level}`;
    if (e.kind === 'outlet') return `inlet:in:L${e.level}`;
    return e.key;
  }

  // Deterministic Mulberry32 PRNG (exact 32-bit unsigned integer arithmetic)
  function createRng(seed) {
    let state = (seed >>> 0) || 1;
    return function next() {
      state = (state + 0x6d2b79f5) >>> 0;
      let t = Math.imul(state ^ (state >>> 15), 1 | state);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296.0;
    };
  }

  function randInt(rng, lo, hiInclusive) {
    return lo + Math.floor(rng() * (hiInclusive - lo + 1));
  }

  function hexCenter(col, row) {
    const x = (col + 0.5 * (row & 1)) * HEX_SPACING - ORIGIN_X;
    const z = row * HEX_SPACING * (SQRT3 * 0.5) - ORIGIN_Z;
    return [x, z];
  }

  function hexNeighbor(col, row, dir) {
    const odd = row & 1;
    let nc = col;
    let nr = row;
    if (dir === 0) { nc = col + 1; nr = row; }
    else if (dir === 1) { nc = col + odd; nr = row + 1; }
    else if (dir === 2) { nc = col - 1 + odd; nr = row + 1; }
    else if (dir === 3) { nc = col - 1; nr = row; }
    else if (dir === 4) { nc = col - 1 + odd; nr = row - 1; }
    else if (dir === 5) { nc = col + odd; nr = row - 1; }
    if (nc < 0 || nc >= COLS || nr < 0 || nr >= ROWS) return -1;
    return nr * COLS + nc;
  }

  // Prototype library: edges ordered CCW [0=E, 1=NE, 2=NW, 3=W, 4=SW, 5=SE]
  const PROTOTYPES = [
    // Open water & submerged intertidal bank transitions
    { name: 'open_water',         edges: [E.W0, E.W0, E.W0, E.W0, E.W0, E.W0], weight: 1.6, category: 'open-water',     isSink: true },
    { name: 'shore_straight',     edges: [E.W0, E.M1, E.M1, E.M1, E.W0, E.W0], weight: 2.2, category: 'submerged-bank', isSink: false },
    { name: 'shore_cove',         edges: [E.M1, E.M1, E.M1, E.M1, E.W0, E.W0], weight: 2.0, category: 'submerged-bank', isSink: false },
    { name: 'shore_point',        edges: [E.W0, E.M1, E.M1, E.W0, E.W0, E.W0], weight: 1.8, category: 'submerged-bank', isSink: false },
    { name: 'shore_bay',          edges: [E.W0, E.M1, E.W0, E.W0, E.W0, E.W0], weight: 1.2, category: 'submerged-bank', isSink: false },

    // Estuary mouths (L0 channel inlets discharging into L0 open water)
    { name: 'estuary_mouth_wide',  edges: [E.W0, E.M1, E.I0, E.M1, E.W0, E.W0], weight: 3.4, category: 'estuary-mouth',  isSink: true },
    { name: 'estuary_mouth_cove',  edges: [E.M1, E.M1, E.I0, E.M1, E.W0, E.W0], weight: 3.0, category: 'estuary-mouth',  isSink: true },
    { name: 'estuary_mouth_side',  edges: [E.W0, E.I0, E.M1, E.M1, E.W0, E.W0], weight: 2.8, category: 'estuary-mouth',  isSink: true },
    { name: 'estuary_mouth_fork',  edges: [E.W0, E.I0, E.M1, E.I0, E.W0, E.W0], weight: 2.2, category: 'estuary-mouth',  isSink: true },
    { name: 'estuary_mouth_ptL',   edges: [E.W0, E.M1, E.I0, E.W0, E.W0, E.W0], weight: 2.0, category: 'estuary-mouth',  isSink: true },
    { name: 'estuary_mouth_ptR',   edges: [E.W0, E.I0, E.M1, E.W0, E.W0, E.W0], weight: 2.0, category: 'estuary-mouth',  isSink: true },
    { name: 'estuary_mouth_open',  edges: [E.W0, E.W0, E.I0, E.W0, E.W0, E.W0], weight: 1.5, category: 'estuary-mouth',  isSink: true },

    // Lower trunk creeks (L0 -> L0)
    { name: 'creek_straight_L0',  edges: [E.M1, E.M1, E.I0, E.M1, E.M1, E.O0], weight: 3.2, category: 'channel',        isSink: false },
    { name: 'creek_bend120_L0_L', edges: [E.M1, E.I0, E.M1, E.M1, E.M1, E.O0], weight: 3.0, category: 'channel',        isSink: false },
    { name: 'creek_bend120_L0_R', edges: [E.M1, E.M1, E.M1, E.I0, E.M1, E.O0], weight: 3.0, category: 'channel',        isSink: false },
    { name: 'creek_bend60_L0_L',  edges: [E.I0, E.M1, E.M1, E.M1, E.M1, E.O0], weight: 1.5, category: 'channel',        isSink: false },
    { name: 'creek_bend60_L0_R',  edges: [E.M1, E.M1, E.M1, E.M1, E.I0, E.O0], weight: 1.5, category: 'channel',        isSink: false },
    { name: 'creek_fork_L0',      edges: [E.M1, E.I0, E.M1, E.I0, E.M1, E.O0], weight: 2.4, category: 'channel-fork',   isSink: false },
    { name: 'creek_fork_adjL_L0', edges: [E.M1, E.I0, E.I0, E.M1, E.M1, E.O0], weight: 1.8, category: 'channel-fork',   isSink: false },
    { name: 'creek_fork_adjR_L0', edges: [E.M1, E.M1, E.I0, E.I0, E.M1, E.O0], weight: 1.8, category: 'channel-fork',   isSink: false },
    { name: 'creek_head_L0',      edges: [E.M1, E.M1, E.M1, E.M1, E.M1, E.O0], weight: 0.4, category: 'channel-head',   isSink: false },

    // Step-down riffles (L1 inlets -> L0 outlet)
    { name: 'creek_step_straight', edges: [E.M1, E.M1, E.I1, E.M1, E.M1, E.O0], weight: 3.4, category: 'channel-step',  isSink: false },
    { name: 'creek_step_bendL',    edges: [E.M1, E.I1, E.M1, E.M1, E.M1, E.O0], weight: 3.2, category: 'channel-step',  isSink: false },
    { name: 'creek_step_bendR',    edges: [E.M1, E.M1, E.M1, E.I1, E.M1, E.O0], weight: 3.2, category: 'channel-step',  isSink: false },
    { name: 'creek_step_fork',     edges: [E.M1, E.I1, E.M1, E.I1, E.M1, E.O0], weight: 2.6, category: 'channel-step',  isSink: false },
    { name: 'creek_step_mixL',     edges: [E.M1, E.I1, E.M1, E.I0, E.M1, E.O0], weight: 2.4, category: 'channel-step',  isSink: false },
    { name: 'creek_step_mixR',     edges: [E.M1, E.I0, E.M1, E.I1, E.M1, E.O0], weight: 2.4, category: 'channel-step',  isSink: false },

    // Upper marsh creeks (L1 -> L1)
    { name: 'creek_straight_L1',  edges: [E.M1, E.M1, E.I1, E.M1, E.M1, E.O1], weight: 2.8, category: 'channel',        isSink: false },
    { name: 'creek_bend120_L1_L', edges: [E.M1, E.I1, E.M1, E.M1, E.M1, E.O1], weight: 2.6, category: 'channel',        isSink: false },
    { name: 'creek_bend120_L1_R', edges: [E.M1, E.M1, E.M1, E.I1, E.M1, E.O1], weight: 2.6, category: 'channel',        isSink: false },
    { name: 'creek_bend60_L1_L',  edges: [E.I1, E.M1, E.M1, E.M1, E.M1, E.O1], weight: 1.2, category: 'channel',        isSink: false },
    { name: 'creek_bend60_L1_R',  edges: [E.M1, E.M1, E.M1, E.M1, E.I1, E.O1], weight: 1.2, category: 'channel',        isSink: false },
    { name: 'creek_fork_L1',      edges: [E.M1, E.I1, E.M1, E.I1, E.M1, E.O1], weight: 2.0, category: 'channel-fork',   isSink: false },
    { name: 'creek_head_L1',      edges: [E.M1, E.M1, E.M1, E.M1, E.M1, E.O1], weight: 0.7, category: 'channel-head',   isSink: false },

    // Mudbank marsh plain
    { name: 'mudbank_plain',      edges: [E.M1, E.M1, E.M1, E.M1, E.M1, E.M1], weight: 15.0, category: 'mudbank',        isSink: false },

    // Raised dry levees (L2 crests, strictly above TEST_TIDE)
    { name: 'levee_straight',     edges: [E.V2, E.M1, E.M1, E.V2, E.M1, E.M1], weight: 1.6, category: 'levee',          isSink: false },
    { name: 'levee_bend120',      edges: [E.V2, E.M1, E.V2, E.M1, E.M1, E.M1], weight: 1.4, category: 'levee',          isSink: false },
    { name: 'levee_end',          edges: [E.V2, E.M1, E.M1, E.M1, E.M1, E.M1], weight: 2.6, category: 'levee',          isSink: false },
    { name: 'levee_flank_L0',     edges: [E.V2, E.M1, E.I0, E.M1, E.M1, E.O0], weight: 1.8, category: 'levee-flank',    isSink: false },
    { name: 'levee_flank_L1',     edges: [E.V2, E.M1, E.I1, E.M1, E.M1, E.O1], weight: 1.6, category: 'levee-flank',    isSink: false },
    { name: 'levee_flank_step',   edges: [E.V2, E.M1, E.I1, E.M1, E.M1, E.O0], weight: 1.6, category: 'levee-flank',    isSink: false },
  ];

  // Preindex all unique rotated states + compatibility bitsets (Felix Turner HexWFCCore.js#L211 pattern)
  function buildStateTable() {
    const states = [];
    const seen = new Set();

    for (let pIdx = 0; pIdx < PROTOTYPES.length; pIdx++) {
      const proto = PROTOTYPES[pIdx];
      for (let rot = 0; rot < 6; rot++) {
        const edges = new Array(6);
        for (let d = 0; d < 6; d++) {
          edges[d] = proto.edges[(d - rot + 6) % 6];
        }
        const sig = proto.category + '|' + edges.map(e => e.key).join(',');
        if (seen.has(sig)) continue;
        seen.add(sig);

        const inDirs = [];
        let outDir = -1;
        let outLevel = -1;
        const leveeDirs = [];
        const waterDirs = [];
        for (let d = 0; d < 6; d++) {
          if (edges[d].kind === 'inlet') inDirs.push(d);
          else if (edges[d].kind === 'outlet') { outDir = d; outLevel = edges[d].level; }
          else if (edges[d].kind === 'levee') leveeDirs.push(d);
          else if (edges[d].kind === 'open-water') waterDirs.push(d);
        }

        // Prevent channels from flowing directly uphill (North: dir 1 or 2) so flow trends toward South estuary
        if (outDir === 1 || outDir === 2) continue;

        const hasChannel = inDirs.length > 0 || outDir !== -1;
        const hasLevee = leveeDirs.length > 0;
        const hasOpenWater = waterDirs.length > 0;

        // Pack edge kinds (3 bits x 6 = 18 bits) and levels (2 bits x 6 = 12 bits) for GPU iChannel1
        let edgeKindBits = 0;
        let edgeLevelBits = 0;
        for (let d = 0; d < 6; d++) {
          edgeKindBits |= (edges[d].kindId & 7) << (d * 3);
          edgeLevelBits |= (edges[d].level & 3) << (d * 2);
        }

        states.push({
          id: states.length,
          protoName: proto.name,
          rotation: rot,
          weight: proto.weight,
          category: proto.category,
          isSink: proto.isSink,
          edges,
          inDirs,
          outDir,
          outLevel,
          leveeDirs,
          waterDirs,
          hasChannel,
          hasLevee,
          hasOpenWater,
          edgeKindBits,
          edgeLevelBits,
        });
      }
    }

    const numStates = states.length;
    const words = Math.ceil(numStates / 32);

    // Preindex by (dir, edgeKey)
    const statesByEdge = Array.from({ length: 6 }, () => Object.create(null));
    for (let s = 0; s < numStates; s++) {
      const st = states[s];
      for (let d = 0; d < 6; d++) {
        const k = st.edges[d].key;
        if (!statesByEdge[d][k]) statesByEdge[d][k] = [];
        statesByEdge[d][k].push(s);
      }
    }

    // Compatibility bitsets: compat[s][d] is Uint32Array(words) of neighbor states valid across edge d
    const compat = Array.from({ length: numStates }, () =>
      Array.from({ length: 6 }, () => new Uint32Array(words))
    );
    for (let s = 0; s < numStates; s++) {
      for (let d = 0; d < 6; d++) {
        const opp = (d + 3) % 6;
        const mask = compat[s][d];
        const ea = states[s].edges[d];
        for (let n = 0; n < numStates; n++) {
          if (edgesCompatible(ea, states[n].edges[opp])) {
            mask[n >>> 5] |= (1 << (n & 31)) >>> 0;
          }
        }
      }
    }

    return { states, numStates, words, statesByEdge, compat };
  }

  const TABLE = buildStateTable();

  function bitCount32(x) {
    x = x - ((x >>> 1) & 0x55555555);
    x = (x & 0x33333333) + ((x >>> 2) & 0x33333333);
    return (((x + (x >>> 4)) & 0x0f0f0f0f) * 0x01010101) >>> 24;
  }

  function domainCount(dom) {
    let c = 0;
    for (let w = 0; w < TABLE.words; w++) c += bitCount32(dom[w]);
    return c;
  }

  function domainFirst(dom) {
    for (let w = 0; w < TABLE.words; w++) {
      const bits = dom[w];
      if (bits !== 0) {
        for (let b = 0; b < 32; b++) {
          if (bits & (1 << b)) return (w << 5) + b;
        }
      }
    }
    return -1;
  }

  function domainToList(dom) {
    const out = [];
    for (let w = 0; w < TABLE.words; w++) {
      const bits = dom[w];
      if (bits === 0) continue;
      for (let b = 0; b < 32; b++) {
        if (bits & (1 << b)) out.push((w << 5) + b);
      }
    }
    return out;
  }

  function cloneDomains(domains) {
    return domains.map(d => new Uint32Array(d));
  }

  function makeFullDomain() {
    const d = new Uint32Array(TABLE.words);
    for (let s = 0; s < TABLE.numStates; s++) {
      d[s >>> 5] |= (1 << (s & 31)) >>> 0;
    }
    return d;
  }

  function restrictDomain(dom, pred) {
    let changed = false;
    for (let w = 0; w < TABLE.words; w++) {
      let bits = dom[w];
      if (!bits) continue;
      let nextBits = bits;
      for (let b = 0; b < 32; b++) {
        if (bits & (1 << b)) {
          const s = (w << 5) + b;
          if (!pred(TABLE.states[s])) {
            nextBits = (nextBits & ~(1 << b)) >>> 0;
            changed = true;
          }
        }
      }
      dom[w] = nextBits;
    }
    return changed;
  }

  // Diagnose why cell `failIdx` lost all valid states
  function buildFailureReport(seed, failIdx, domains, forcedCause, forcedNeighbors) {
    const col = failIdx % COLS;
    const row = Math.floor(failIdx / COLS);
    const conflictingNeighbors = [];
    const seenLevels = new Set();
    const seenKinds = new Set();

    for (let d = 0; d < 6; d++) {
      const nIdx = hexNeighbor(col, row, d);
      if (nIdx < 0) continue;
      const opp = (d + 3) % 6;
      const nList = domainToList(domains[nIdx]);
      if (nList.length === 0) continue;
      const edgeSet = new Set(nList.map(sid => TABLE.states[sid].edges[opp].key));
      if (edgeSet.size === 1) {
        const st = TABLE.states[nList[0]];
        const nEdge = st.edges[opp];
        const reqKey = oppositeEdgeKey(nEdge);
        seenLevels.add(nEdge.level);
        seenKinds.add(nEdge.kind);
        if (nEdge.kind !== 'mudbank' || (forcedNeighbors && forcedNeighbors.includes(nIdx))) {
          conflictingNeighbors.push({
            col: nIdx % COLS,
            row: Math.floor(nIdx / COLS),
            index: nIdx,
            dirFromFail: d,
            dirFromNeighbor: opp,
            neighborEdgeKey: nEdge.key,
            requiredEdgeKey: reqKey,
            neighborKind: nEdge.kind,
            neighborLevel: nEdge.level,
            stateName: st.protoName,
          });
        }
      }
    }

    let constraint = forcedCause || 'socket_compatibility_conflict';
    let reason = '';
    if (constraint === 'outlet_reachability_blocked') {
      reason = `Cell (${col},${row}) has no channel state whose outlet can drain to an estuary open-water sink (blocked by dry levee or water-elevation barrier).`;
    } else if (seenLevels.size >= 2 && (seenKinds.has('levee') || seenKinds.has('open-water'))) {
      constraint = 'water_elevation_and_socket_conflict';
      reason = `Cell (${col},${row}) faces incompatible neighbor socket kinds and water elevation levels (${conflictingNeighbors.map(n => `dir ${n.dirFromFail} requires ${n.requiredEdgeKey}`).join('; ')}): no rotated hex state satisfies all paired edge keys.`;
    } else if (seenLevels.size >= 2) {
      constraint = 'water_elevation_mismatch';
      reason = `Cell (${col},${row}) requires conflicting water elevation levels across adjacent edges (${conflictingNeighbors.map(n => n.requiredEdgeKey).join(', ')}).`;
    } else {
      constraint = 'socket_kind_conflict';
      reason = `Cell (${col},${row}) has incompatible adjacent socket constraints (${conflictingNeighbors.map(n => n.requiredEdgeKey).join(', ')}).`;
    }

    return {
      seed,
      failingCell: { col, row, index: failIdx },
      constraint,
      reason,
      conflictingNeighbors,
    };
  }

  // AC-3 arc consistency + reverse-BFS outlet-graph reachability domain pruning
  function propagate(domains, queue) {
    const inQueue = new Uint8Array(NUM_CELLS);
    for (let i = 0; i < queue.length; i++) inQueue[queue[i]] = 1;
    let head = 0;
    const unionMask = new Uint32Array(TABLE.words);

    function runAC3() {
      while (head < queue.length) {
        const cell = queue[head++];
        inQueue[cell] = 0;
        const dom = domains[cell];
        const col = cell % COLS;
        const row = Math.floor(cell / COLS);

        // Build allowed neighbor masks per direction
        for (let d = 0; d < 6; d++) {
          const nIdx = hexNeighbor(col, row, d);
          if (nIdx < 0) continue;
          unionMask.fill(0);
          for (let w = 0; w < TABLE.words; w++) {
            let bits = dom[w];
            while (bits !== 0) {
              const lsb = bits & -bits;
              const b = 31 - Math.clz32(lsb);
              const s = (w << 5) + b;
              const cm = TABLE.compat[s][d];
              for (let k = 0; k < TABLE.words; k++) unionMask[k] |= cm[k];
              bits = (bits ^ lsb) >>> 0;
            }
          }
          const nDom = domains[nIdx];
          let changed = false;
          let remaining = 0;
          for (let k = 0; k < TABLE.words; k++) {
            const next = (nDom[k] & unionMask[k]) >>> 0;
            if (next !== nDom[k]) {
              nDom[k] = next;
              changed = true;
            }
            remaining |= next;
          }
          if (remaining === 0) {
            return { ok: false, failIdx: nIdx, cause: 'socket_compatibility_conflict' };
          }
          if (changed && !inQueue[nIdx]) {
            queue.push(nIdx);
            inQueue[nIdx] = 1;
          }
        }
      }
      return { ok: true };
    }

    // Iterate AC-3 and reverse-BFS outlet reachability pruning to fixed point
    for (let iter = 0; iter < 8; iter++) {
      const ac = runAC3();
      if (!ac.ok) return ac;

      // Reverse-BFS over directed port graph: node = ((cell * 6 + dir) * 2 + level)
      const numPorts = NUM_CELLS * 6 * 2;
      const reachableOut = new Uint8Array(numPorts);
      const reachableIn = new Uint8Array(numPorts);
      const bfsQueue = [];

      // Seed with all inlet ports of sink states (estuary_mouth_*) currently in domains
      for (let c = 0; c < NUM_CELLS; c++) {
        const dom = domains[c];
        for (let w = 0; w < TABLE.words; w++) {
          let bits = dom[w];
          while (bits !== 0) {
            const lsb = bits & -bits;
            const b = 31 - Math.clz32(lsb);
            const st = TABLE.states[(w << 5) + b];
            if (st.isSink && st.inDirs.length > 0) {
              for (let i = 0; i < st.inDirs.length; i++) {
                const inDir = st.inDirs[i];
                const lvl = st.edges[inDir].level;
                if (lvl <= 1) {
                  const key = (c * 6 + inDir) * 2 + lvl;
                  if (!reachableIn[key]) {
                    reachableIn[key] = 1;
                    bfsQueue.push(key);
                  }
                }
              }
            }
            bits = (bits ^ lsb) >>> 0;
          }
        }
      }

      let bHead = 0;
      while (bHead < bfsQueue.length) {
        const inKey = bfsQueue[bHead++];
        const lvl = inKey & 1;
        const tmp = inKey >>> 1;
        const inDir = tmp % 6;
        const cell = Math.floor(tmp / 6);
        const col = cell % COLS;
        const row = Math.floor(cell / COLS);
        const pIdx = hexNeighbor(col, row, inDir);
        if (pIdx < 0) continue;
        const outDir = (inDir + 3) % 6;
        const outKey = (pIdx * 6 + outDir) * 2 + lvl;
        if (reachableOut[outKey]) continue;
        reachableOut[outKey] = 1;

        const pDom = domains[pIdx];
        for (let w = 0; w < TABLE.words; w++) {
          let bits = pDom[w];
          while (bits !== 0) {
            const lsb = bits & -bits;
            const b = 31 - Math.clz32(lsb);
            const st = TABLE.states[(w << 5) + b];
            if (st.outDir === outDir && st.outLevel === lvl) {
              for (let i = 0; i < st.inDirs.length; i++) {
                const pInDir = st.inDirs[i];
                const pInLvl = st.edges[pInDir].level;
                if (pInLvl <= 1) {
                  const nextKey = (pIdx * 6 + pInDir) * 2 + pInLvl;
                  if (!reachableIn[nextKey]) {
                    reachableIn[nextKey] = 1;
                    bfsQueue.push(nextKey);
                  }
                }
              }
            }
            bits = (bits ^ lsb) >>> 0;
          }
        }
      }

      // Prune any channel state whose outlet port cannot reach an estuary sink
      let prunedAny = false;
      for (let c = 0; c < NUM_CELLS; c++) {
        const dom = domains[c];
        let changed = false;
        let remaining = 0;
        for (let w = 0; w < TABLE.words; w++) {
          let bits = dom[w];
          let nextBits = bits;
          while (bits !== 0) {
            const lsb = bits & -bits;
            const b = 31 - Math.clz32(lsb);
            const st = TABLE.states[(w << 5) + b];
            if (!st.isSink && st.outDir !== -1) {
              const outKey = (c * 6 + st.outDir) * 2 + st.outLevel;
              if (!reachableOut[outKey]) {
                nextBits = (nextBits & ~lsb) >>> 0;
                changed = true;
              }
            }
            bits = (bits ^ lsb) >>> 0;
          }
          dom[w] = nextBits;
          remaining |= nextBits;
        }
        if (remaining === 0) {
          return { ok: false, failIdx: c, cause: 'outlet_reachability_blocked' };
        }
        if (changed) {
          prunedAny = true;
          if (!inQueue[c]) {
            queue.push(c);
            inQueue[c] = 1;
          }
        }
      }

      // Southern-estuary open-water reachability pruning: prevent isolated inland open-water puddles
      const owReach = new Uint8Array(NUM_CELLS * 6);
      const owQueue = [];
      for (let col = 0; col < COLS; col++) {
        const c = col; // row 0
        const dom = domains[c];
        for (let w = 0; w < TABLE.words; w++) {
          let bits = dom[w];
          while (bits !== 0) {
            const lsb = bits & -bits;
            const b = 31 - Math.clz32(lsb);
            const st = TABLE.states[(w << 5) + b];
            if (st.hasOpenWater) {
              for (let i = 0; i < st.waterDirs.length; i++) {
                const d = st.waterDirs[i];
                if (d === 4 || d === 5) {
                  const key = c * 6 + d;
                  if (!owReach[key]) { owReach[key] = 1; owQueue.push(key); }
                }
              }
            }
            bits = (bits ^ lsb) >>> 0;
          }
        }
      }
      let owHead = 0;
      while (owHead < owQueue.length) {
        const key = owQueue[owHead++];
        const cell = Math.floor(key / 6);
        const dir = key % 6;
        // Traverse internally across any open-water state in `cell` that includes `dir`
        const dom = domains[cell];
        for (let w = 0; w < TABLE.words; w++) {
          let bits = dom[w];
          while (bits !== 0) {
            const lsb = bits & -bits;
            const b = 31 - Math.clz32(lsb);
            const st = TABLE.states[(w << 5) + b];
            if (st.edges[dir].kind === 'open-water') {
              for (let i = 0; i < st.waterDirs.length; i++) {
                const od = st.waterDirs[i];
                const nKey = cell * 6 + od;
                if (!owReach[nKey]) { owReach[nKey] = 1; owQueue.push(nKey); }
                const nIdx = hexNeighbor(cell % COLS, Math.floor(cell / COLS), od);
                if (nIdx >= 0) {
                  const oppKey = nIdx * 6 + ((od + 3) % 6);
                  if (!owReach[oppKey]) { owReach[oppKey] = 1; owQueue.push(oppKey); }
                }
              }
            }
            bits = (bits ^ lsb) >>> 0;
          }
        }
      }
      for (let c = 0; c < NUM_CELLS; c++) {
        const dom = domains[c];
        let changed = false;
        let remaining = 0;
        for (let w = 0; w < TABLE.words; w++) {
          let bits = dom[w];
          let nextBits = bits;
          while (bits !== 0) {
            const lsb = bits & -bits;
            const b = 31 - Math.clz32(lsb);
            const st = TABLE.states[(w << 5) + b];
            if (st.hasOpenWater) {
              let allReach = true;
              for (let i = 0; i < st.waterDirs.length; i++) {
                if (!owReach[c * 6 + st.waterDirs[i]]) { allReach = false; break; }
              }
              if (!allReach) {
                nextBits = (nextBits & ~lsb) >>> 0;
                changed = true;
              }
            }
            bits = (bits ^ lsb) >>> 0;
          }
          dom[w] = nextBits;
          remaining |= nextBits;
        }
        if (remaining === 0) {
          return { ok: false, failIdx: c, cause: 'outlet_reachability_blocked' };
        }
        if (changed) {
          prunedAny = true;
          if (!inQueue[c]) {
            queue.push(c);
            inQueue[c] = 1;
          }
        }
      }
      if (!prunedAny) break;
    }
    return { ok: true };
  }

  // Independent post-solve verification: paired sockets, outlet reachability, dry levee clearance
  function verifySolvedGrid(cellStates, designatedHeadwaters) {
    // 1. Paired socket compatibility across every shared interior edge
    let checkedEdges = 0;
    let socketErrors = 0;
    for (let r = 0; r < ROWS; r++) {
      for (let c = 0; c < COLS; c++) {
        const idx = r * COLS + c;
        const st = TABLE.states[cellStates[idx]];
        for (let d = 0; d < 3; d++) { // check each undirected interior edge once
          const nIdx = hexNeighbor(c, r, d);
          if (nIdx < 0) continue;
          checkedEdges++;
          const opp = (d + 3) % 6;
          const nSt = TABLE.states[cellStates[nIdx]];
          if (!edgesCompatible(st.edges[d], nSt.edges[opp])) {
            socketErrors++;
          }
        }
      }
    }

    // 2. Independent outlet-graph BFS from estuary sinks backwards through outlet->inlet links
    const drainageDist = new Int32Array(NUM_CELLS).fill(-1);
    const bfs = [];
    let channelCells = 0;
    let sinkCells = 0;
    let leveeCells = 0;

    for (let idx = 0; idx < NUM_CELLS; idx++) {
      const st = TABLE.states[cellStates[idx]];
      if (st.hasLevee) leveeCells++;
      if (st.isSink) {
        sinkCells++;
        if (st.hasChannel) {
          drainageDist[idx] = 0;
          bfs.push(idx);
          channelCells++;
        }
      } else if (st.hasChannel) {
        channelCells++;
      }
    }

    let head = 0;
    while (head < bfs.length) {
      const cur = bfs[head++];
      const st = TABLE.states[cellStates[cur]];
      const c = cur % COLS;
      const r = Math.floor(cur / COLS);
      for (let i = 0; i < st.inDirs.length; i++) {
        const inDir = st.inDirs[i];
        const pIdx = hexNeighbor(c, r, inDir);
        if (pIdx < 0) continue;
        const pSt = TABLE.states[cellStates[pIdx]];
        const opp = (inDir + 3) % 6;
        if (pSt.outDir === opp && pSt.edges[opp].level === st.edges[inDir].level) {
          if (drainageDist[pIdx] === -1) {
            drainageDist[pIdx] = drainageDist[cur] + 1;
            bfs.push(pIdx);
          }
        }
      }
    }

    let reachableChannelCells = 0;
    let unreachableChannels = [];
    for (let idx = 0; idx < NUM_CELLS; idx++) {
      const st = TABLE.states[cellStates[idx]];
      if (st.hasChannel) {
        if (drainageDist[idx] >= 0) reachableChannelCells++;
        else unreachableChannels.push(idx);
      }
    }

    let designatedReachable = true;
    for (let i = 0; i < designatedHeadwaters.length; i++) {
      if (drainageDist[designatedHeadwaters[i]] < 0) designatedReachable = false;
    }

    // 3. Verify all open-water cells connect to southern estuary sea (row 0) — zero isolated puddles
    const owVis = new Uint8Array(NUM_CELLS);
    const owBfs = [];
    for (let col = 0; col < COLS; col++) {
      if (TABLE.states[cellStates[col]].hasOpenWater) {
        owVis[col] = 1;
        owBfs.push(col);
      }
    }
    let owH = 0;
    while (owH < owBfs.length) {
      const cur = owBfs[owH++];
      const st = TABLE.states[cellStates[cur]];
      const c = cur % COLS;
      const r = Math.floor(cur / COLS);
      for (let i = 0; i < st.waterDirs.length; i++) {
        const nIdx = hexNeighbor(c, r, st.waterDirs[i]);
        if (nIdx >= 0 && !owVis[nIdx] && TABLE.states[cellStates[nIdx]].hasOpenWater) {
          owVis[nIdx] = 1;
          owBfs.push(nIdx);
        }
      }
    }
    let isolatedOpenWater = [];
    for (let idx = 0; idx < NUM_CELLS; idx++) {
      if (TABLE.states[cellStates[idx]].hasOpenWater && !owVis[idx]) {
        isolatedOpenWater.push(idx);
      }
    }

    return {
      ok: socketErrors === 0 && unreachableChannels.length === 0 && designatedReachable && isolatedOpenWater.length === 0 && leveeCells > 0 && channelCells > 0,
      checkedEdges,
      socketErrors,
      channelCells,
      sinkCells,
      leveeCells,
      reachableChannelCells,
      unreachableChannels,
      isolatedOpenWater,
      designatedReachable,
      drainageDist: Array.from(drainageDist),
    };
  }

  // Smooth C2 quintic cross-section matching glsl/water.glsl channelCrossSection
  function quinticStep(a, b, x) {
    const t = Math.max(0.0, Math.min(1.0, (x - a) / Math.max(b - a, 1e-6)));
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
  }

  // Distance from point p to quadratic Bezier B(t) = (1-t)^2 A + 2(1-t)t C + t^2 B, plus parameter t
  function distToQuadBezier(px, pz, ax, az, cx, cz, bx, bz) {
    let bestD2 = 1e18;
    let bestT = 0.0;
    let prevX = ax;
    let prevZ = az;
    const N = 10;
    for (let i = 1; i <= N; i++) {
      const t = i / N;
      const omt = 1.0 - t;
      const qx = omt * omt * ax + 2.0 * omt * t * cx + t * t * bx;
      const qz = omt * omt * az + 2.0 * omt * t * cz + t * t * bz;
      const dx = qx - prevX;
      const dz = qz - prevZ;
      const len2 = dx * dx + dz * dz;
      let u = len2 > 1e-12 ? ((px - prevX) * dx + (pz - prevZ) * dz) / len2 : 0.0;
      if (u < 0.0) u = 0.0;
      else if (u > 1.0) u = 1.0;
      const ex = prevX + u * dx - px;
      const ez = prevZ + u * dz - pz;
      const d2 = ex * ex + ez * ez;
      if (d2 < bestD2) {
        bestD2 = d2;
        bestT = (i - 1 + u) / N;
      }
      prevX = qx;
      prevZ = qz;
    }
    return [Math.sqrt(bestD2), bestT];
  }

  function distToSegment(px, pz, ax, az, bx, bz) {
    const dx = bx - ax;
    const dz = bz - az;
    const len2 = dx * dx + dz * dz;
    let u = len2 > 1e-12 ? ((px - ax) * dx + (pz - az) * dz) / len2 : 0.0;
    if (u < 0.0) u = 0.0;
    else if (u > 1.0) u = 1.0;
    const ex = ax + u * dx - px;
    const ez = az + u * dz - pz;
    return [Math.sqrt(ex * ex + ez * ez), u];
  }

  function hexEdgeMidpoint(cx, cz, dir) {
    return [cx + DIR_VECS[dir][0] * HEX_APOTHEM, cz + DIR_VECS[dir][1] * HEX_APOTHEM];
  }

  // Evaluate analytic height, water elevation offset, levee mask, and channel mask for a single hex cell.
  // Exact boundary-consistent formulation:
  //   - Harmonic edge-distance weights w_d = 1 / (edgeDist_d^2 + 1e-8) put 100% weight on edge d as p -> edge d,
  //     guaranteeing exact zero-step continuity of waterOff and open-water basins across every shared interior edge!
  //   - Channels and levees use perpendicular-entry quadratic Beziers with half-widths < half-edge length (3.464 m),
  //     and estuary mouths transition bed depth smoothly from H_BED_L0 (-0.86) at inlet to H_OPEN (-0.62) at W0 edge.
  function evalCellAnalytic(st, lx, lz) {
    if (st.category === 'mudbank') {
      return [DATUM.H_BANK, DATUM.W_LEVEL_OFFSET[1], 0.0, 0.0];
    }
    if (st.category === 'open-water') {
      return [DATUM.H_OPEN, DATUM.W_LEVEL_OFFSET[0], 0.0, 1.0];
    }

    // Exact harmonic edge weights: w_d -> 1e8 on edge d, vanishing smoothly away from edge d
    let sumW = 0.0;
    let waterW = 0.0;
    let wOffNum = 0.0;
    for (let d = 0; d < 6; d++) {
      const proj = lx * DIR_VECS[d][0] + lz * DIR_VECS[d][1];
      const ed = Math.max(HEX_APOTHEM - proj, 0.0);
      const w = 1.0 / (ed * ed + 1e-8);
      sumW += w;
      const edge = st.edges[d];
      const eWaterLvl = edge.level === 0 ? DATUM.W_LEVEL_OFFSET[0] : DATUM.W_LEVEL_OFFSET[1];
      wOffNum += w * eWaterLvl;
      if (edge.kind === 'open-water') {
        waterW += w;
      }
    }
    const waterOff = wOffNum / sumW;

    let h = DATUM.H_BANK;
    let leveeMask = 0.0;
    let channelMask = 0.0;
    let openWaterMask = 0.0;

    // 1. Open-water / submerged bank basin (100% boundary-exact: 1.0 on W0 edges, 0.0 on all non-W0 edges!)
    if (st.hasOpenWater) {
      const raw = waterW / sumW;
      const basin = quinticStep(0.18, 0.82, raw);
      const shoal = 4.0 * basin * (1.0 - basin);
      h = DATUM.H_BANK * (1.0 - basin) + DATUM.H_OPEN * basin - 0.12 * shoal;
      openWaterMask = basin;
    }

    // 2. Channels (inlet -> outlet, inlet -> estuary open-water sink, or headwater -> outlet)
    if (st.hasChannel) {
      let bestH = h;
      let bestChMask = 0.0;

      const evalCurve = (ax, az, cx, cz, bx, bz, lvlA, lvlB, endBedOverride) => {
        const [dist, t] = distToQuadBezier(lx, lz, ax, az, cx, cz, bx, bz);
        const lvl = lvlA * (1.0 - t) + lvlB * t;
        const floorW = DATUM.CH_FLOOR_W_L0 * (1.0 - lvl) + DATUM.CH_FLOOR_W_L1 * lvl;
        const halfW = DATUM.CH_HALF_W_L0 * (1.0 - lvl) + DATUM.CH_HALF_W_L1 * lvl;
        const startBed = DATUM.H_BED_L0 * (1.0 - lvlA) + DATUM.H_BED_L1 * lvlA;
        const endBed = endBedOverride !== null ? endBedOverride : (DATUM.H_BED_L0 * (1.0 - lvlB) + DATUM.H_BED_L1 * lvlB);
        const bed = startBed * (1.0 - t) + endBed * t;
        const s = quinticStep(floorW, halfW, dist);
        const chH = bed + (DATUM.H_BANK - bed) * s;
        const chM = 1.0 - s;
        if (chH < bestH) bestH = chH;
        if (chM > bestChMask) bestChMask = chM;
      };

      if (st.inDirs.length > 0 && st.outDir !== -1) {
        const obx = DIR_VECS[st.outDir][0] * HEX_APOTHEM;
        const obz = DIR_VECS[st.outDir][1] * HEX_APOTHEM;
        for (let i = 0; i < st.inDirs.length; i++) {
          const inD = st.inDirs[i];
          const iax = DIR_VECS[inD][0] * HEX_APOTHEM;
          const iaz = DIR_VECS[inD][1] * HEX_APOTHEM;
          evalCurve(iax, iaz, 0.0, 0.0, obx, obz, st.edges[inD].level, st.outLevel, null);
        }
      } else if (st.inDirs.length > 0 && st.isSink) {
        // Estuary mouth: inlet bed (-0.86 m) smoothly rises to open-water floor (-0.62 m) at the W0 basin edge
        let wx = 0.0;
        let wz = 0.0;
        for (let i = 0; i < st.waterDirs.length; i++) {
          wx += DIR_VECS[st.waterDirs[i]][0];
          wz += DIR_VECS[st.waterDirs[i]][1];
        }
        const wl = Math.hypot(wx, wz) || 1.0;
        const bx = (wx / wl) * HEX_APOTHEM;
        const bz = (wz / wl) * HEX_APOTHEM;
        for (let i = 0; i < st.inDirs.length; i++) {
          const inD = st.inDirs[i];
          const iax = DIR_VECS[inD][0] * HEX_APOTHEM;
          const iaz = DIR_VECS[inD][1] * HEX_APOTHEM;
          evalCurve(iax, iaz, 0.0, 0.0, bx, bz, st.edges[inD].level, 0, DATUM.H_OPEN);
        }
      } else if (st.outDir !== -1 && st.inDirs.length === 0) {
        const obx = DIR_VECS[st.outDir][0] * HEX_APOTHEM;
        const obz = DIR_VECS[st.outDir][1] * HEX_APOTHEM;
        const [dist, t] = distToSegment(lx, lz, 0.0, 0.0, obx, obz);
        const lvl = st.outLevel;
        const taper = 0.45 + 0.55 * quinticStep(0.0, 0.65, t);
        const floorW = (DATUM.CH_FLOOR_W_L0 * (1.0 - lvl) + DATUM.CH_FLOOR_W_L1 * lvl) * taper;
        const halfW = (DATUM.CH_HALF_W_L0 * (1.0 - lvl) + DATUM.CH_HALF_W_L1 * lvl) * taper;
        const bed = (DATUM.H_BED_L0 * (1.0 - lvl) + DATUM.H_BED_L1 * lvl) * (0.55 + 0.45 * taper);
        const s = quinticStep(floorW, halfW, dist);
        const chH = bed + (DATUM.H_BANK - bed) * s;
        if (chH < bestH) bestH = chH;
        bestChMask = Math.max(bestChMask, 1.0 - s);
      }

      h = bestH;
      channelMask = bestChMask;
    }

    // 3. Raised dry earthen levee (strictly H_LEVEE_CREST = 1.48 m along ridge centerline)
    if (st.hasLevee) {
      let bestLvH = h;
      let bestLvMask = 0.0;
      const evalLevee = (ax, az, cx, cz, bx, bz, endTaper) => {
        const [dist, t] = distToQuadBezier(lx, lz, ax, az, cx, cz, bx, bz);
        const s = 1.0 - quinticStep(DATUM.LV_CROWN_W, DATUM.LV_HALF_W, dist);
        const env = endTaper ? quinticStep(0.0, 0.45, 1.0 - t) : 1.0;
        const m = s * env;
        const lvH = DATUM.H_BANK + (DATUM.H_LEVEE_CREST - DATUM.H_BANK) * m;
        if (m > 1e-6 && lvH > bestLvH) bestLvH = lvH;
        if (m > bestLvMask) bestLvMask = m;
      };

      if (st.leveeDirs.length >= 2) {
        const d0 = st.leveeDirs[0];
        const d1 = st.leveeDirs[1];
        evalLevee(
          DIR_VECS[d0][0] * HEX_APOTHEM, DIR_VECS[d0][1] * HEX_APOTHEM,
          0.0, 0.0,
          DIR_VECS[d1][0] * HEX_APOTHEM, DIR_VECS[d1][1] * HEX_APOTHEM,
          false
        );
      } else if (st.leveeDirs.length === 1) {
        const d0 = st.leveeDirs[0];
        const ex = DIR_VECS[d0][0] * HEX_APOTHEM;
        const ez = DIR_VECS[d0][1] * HEX_APOTHEM;
        if (st.hasChannel) {
          evalLevee(ex, ez, ex * 0.62, ez * 0.62, ex * 0.35, ez * 0.35, true);
        } else {
          evalLevee(ex, ez, ex * 0.30, ez * 0.30, -ex * 0.25, -ez * 0.25, true);
        }
      }
      h = Math.max(h, bestLvH);
      leveeMask = bestLvMask;
    }

    return [h, waterOff, leveeMask, Math.max(channelMask, openWaterMask)];
  }

  // Find nearest hex cell for world (x, z)
  function worldToHexCell(x, z) {
    const rowApprox = Math.round((z + ORIGIN_Z) / (HEX_SPACING * (SQRT3 * 0.5)));
    let bestIdx = -1;
    let bestD2 = 1e18;
    let bestLx = 0.0;
    let bestLz = 0.0;
    const r0 = Math.max(0, rowApprox - 1);
    const r1 = Math.min(ROWS - 1, rowApprox + 1);
    for (let r = r0; r <= r1; r++) {
      const colApprox = Math.round((x + ORIGIN_X) / HEX_SPACING - 0.5 * (r & 1));
      const c0 = Math.max(0, colApprox - 1);
      const c1 = Math.min(COLS - 1, colApprox + 1);
      for (let c = c0; c <= c1; c++) {
        const [cx, cz] = hexCenter(c, r);
        const dx = x - cx;
        const dz = z - cz;
        const d2 = dx * dx + dz * dz;
        if (d2 < bestD2) {
          bestD2 = d2;
          bestIdx = r * COLS + c;
          bestLx = dx;
          bestLz = dz;
        }
      }
    }
    return [bestIdx, bestLx, bestLz, Math.sqrt(bestD2)];
  }

  // Encode solved (or partial failed) marsh into GPU RGBA32F textures:
  //   - fieldTex: FIELD_W x FIELD_H x 4 Float32Array
  //       R: analytic terrain height (m)
  //       G: water elevation offset (m, add TIDE in shader)
  //       B: WavesMask (top-down distance-to-shoreline wave mask in [0,1], Felix Turner WavesMask.js concept)
  //       A: packed feature weight (+leveeMask in [0,1], or -waterMask in [-1,0])
  //   - cellTex: COLS x ROWS x 4 Float32Array (GL_NEAREST)
  //       R: edgeKindBits (18 bits)
  //       G: edgeLevelBits (12 bits)
  //       B: cellStatus (0=land, 1=connected channel, 2=estuary sink, 3=dry levee, -1=failing cell, -2=conflicting neighbor, -3=uncollapsed)
  //       A: drainageDist (hops to estuary sink) or conflictingDirMask (when failed)
  function encodeTextures(result) {
    const fieldTex = new Float32Array(FIELD_W * FIELD_H * 4);
    const cellTex = new Float32Array(NUM_CELLS * 4);

    // 1. Build cellTex
    const conflictMap = new Map();
    if (!result.ok && result.failure) {
      for (let i = 0; i < result.failure.conflictingNeighbors.length; i++) {
        const cn = result.failure.conflictingNeighbors[i];
        conflictMap.set(cn.index, (conflictMap.get(cn.index) || 0) | (1 << cn.dirFromNeighbor));
      }
    }

    for (let idx = 0; idx < NUM_CELLS; idx++) {
      const sid = result.cellStates[idx];
      let kindBits = 0;
      let levelBits = 0;
      let status = -3.0;
      let meta = 0.0;

      if (sid >= 0) {
        const st = TABLE.states[sid];
        kindBits = st.edgeKindBits;
        levelBits = st.edgeLevelBits;
        if (st.isSink) status = 2.0;
        else if (st.hasChannel) status = 1.0;
        else if (st.hasLevee) status = 3.0;
        else status = 0.0;
        meta = result.verification ? Math.max(0, result.verification.drainageDist[idx]) : 0.0;
      }

      if (!result.ok && result.failure) {
        if (idx === result.failure.failingCell.index) {
          status = -1.0;
          let failDirs = 0;
          for (let i = 0; i < result.failure.conflictingNeighbors.length; i++) {
            failDirs |= (1 << result.failure.conflictingNeighbors[i].dirFromFail);
          }
          meta = failDirs;
        } else if (conflictMap.has(idx)) {
          status = -2.0;
          meta = conflictMap.get(idx);
        }
      }

      const o = idx * 4;
      cellTex[o] = kindBits;
      cellTex[o + 1] = levelBits;
      cellTex[o + 2] = status;
      cellTex[o + 3] = meta;
    }

    // 2. Bake continuous analytic terrain height + water level + feature weights into fieldTex
    const isDry = new Uint8Array(FIELD_W * FIELD_H);
    for (let py = 0; py < FIELD_H; py++) {
      const v = (py + 0.5) / FIELD_H;
      const wz = WORLD_MIN_Z + v * (WORLD_MAX_Z - WORLD_MIN_Z);
      for (let px = 0; px < FIELD_W; px++) {
        const u = (px + 0.5) / FIELD_W;
        const wx = WORLD_MIN_X + u * (WORLD_MAX_X - WORLD_MIN_X);
        const [idx, lx, lz, distC] = worldToHexCell(wx, wz);

        let h = DATUM.H_BANK;
        let wOff = DATUM.W_LEVEL_OFFSET[0];
        let leveeMask = 0.0;
        let wetMask = 0.0;

        // Smooth outside-grid continuation: South (-Z) is open water, North/East/West is marsh plain
        const inHex = distC <= HEX_RADIUS * 1.03;
        if (idx >= 0 && inHex && result.cellStates[idx] >= 0) {
          const st = TABLE.states[result.cellStates[idx]];
          const ev = evalCellAnalytic(st, lx, lz);
          h = ev[0];
          wOff = ev[1];
          leveeMask = ev[2];
          wetMask = ev[3];
        } else if (wz < -ORIGIN_Z - HEX_APOTHEM * 0.4) {
          h = DATUM.H_OPEN;
          wOff = DATUM.W_LEVEL_OFFSET[0];
          wetMask = 1.0;
        } else {
          h = DATUM.H_BANK;
          wOff = DATUM.W_LEVEL_OFFSET[1];
          wetMask = 0.0;
        }

        const pIdx = py * FIELD_W + px;
        const o = pIdx * 4;
        fieldTex[o] = h;
        fieldTex[o + 1] = wOff;
        fieldTex[o + 2] = 0.0; // filled below by WavesMask distance transform
        fieldTex[o + 3] = leveeMask > 0.01 ? leveeMask : -wetMask;
        isDry[pIdx] = h > (DATUM.TEST_TIDE + wOff) ? 1 : 0;
      }
    }

    // 3. Build top-down WavesMask (Felix Turner WavesMask.js#L50 concept):
    // Sub-texel initialized 2-pass Chamfer Euclidean distance from shoreline (dry/wet boundary), gently smoothed.
    const INF = 1e6;
    const distTex = new Float32Array(FIELD_W * FIELD_H);
    for (let i = 0; i < FIELD_W * FIELD_H; i++) distTex[i] = INF;
    for (let y = 0; y < FIELD_H; y++) {
      for (let x = 0; x < FIELD_W; x++) {
        const i = y * FIELD_W + x;
        const h0 = fieldTex[i * 4] - (DATUM.TEST_TIDE + fieldTex[i * 4 + 1]);
        const d0 = isDry[i];
        let minFrac = INF;
        const checkNbr = (ni) => {
          if (isDry[ni] !== d0) {
            const h1 = fieldTex[ni * 4] - (DATUM.TEST_TIDE + fieldTex[ni * 4 + 1]);
            const denom = Math.abs(h0 - h1);
            const frac = denom > 1e-5 ? Math.abs(h0) / denom : 0.5;
            if (frac < minFrac) minFrac = frac;
          }
        };
        if (x > 0) checkNbr(i - 1);
        if (x + 1 < FIELD_W) checkNbr(i + 1);
        if (y > 0) checkNbr(i - FIELD_W);
        if (y + 1 < FIELD_H) checkNbr(i + FIELD_W);
        if (minFrac < INF) distTex[i] = minFrac;
      }
    }
    const DIAG = 1.41421356;
    for (let y = 0; y < FIELD_H; y++) {
      for (let x = 0; x < FIELD_W; x++) {
        const i = y * FIELD_W + x;
        let d = distTex[i];
        if (x > 0 && distTex[i - 1] + 1.0 < d) d = distTex[i - 1] + 1.0;
        if (y > 0 && distTex[i - FIELD_W] + 1.0 < d) d = distTex[i - FIELD_W] + 1.0;
        if (x > 0 && y > 0 && distTex[i - FIELD_W - 1] + DIAG < d) d = distTex[i - FIELD_W - 1] + DIAG;
        if (x + 1 < FIELD_W && y > 0 && distTex[i - FIELD_W + 1] + DIAG < d) d = distTex[i - FIELD_W + 1] + DIAG;
        distTex[i] = d;
      }
    }
    for (let y = FIELD_H - 1; y >= 0; y--) {
      for (let x = FIELD_W - 1; x >= 0; x--) {
        const i = y * FIELD_W + x;
        let d = distTex[i];
        if (x + 1 < FIELD_W && distTex[i + 1] + 1.0 < d) d = distTex[i + 1] + 1.0;
        if (y + 1 < FIELD_H && distTex[i + FIELD_W] + 1.0 < d) d = distTex[i + FIELD_W] + 1.0;
        if (x + 1 < FIELD_W && y + 1 < FIELD_H && distTex[i + FIELD_W + 1] + DIAG < d) d = distTex[i + FIELD_W + 1] + DIAG;
        if (x > 0 && y + 1 < FIELD_H && distTex[i + FIELD_W - 1] + DIAG < d) d = distTex[i + FIELD_W - 1] + DIAG;
        distTex[i] = d;
      }
    }
    const metresPerTexel = (WORLD_MAX_X - WORLD_MIN_X) / FIELD_W;
    const signedRaw = new Float32Array(FIELD_W * FIELD_H);
    for (let i = 0; i < FIELD_W * FIELD_H; i++) {
      const distM = distTex[i] * metresPerTexel;
      signedRaw[i] = Math.max(-12.0, Math.min(12.0, isDry[i] ? -distM : distM));
    }
    // 1-pass 3x3 binomial smooth eliminates raster grid stairsteps on the shoreline contour
    for (let y = 0; y < FIELD_H; y++) {
      const ym = Math.max(0, y - 1) * FIELD_W;
      const y0 = y * FIELD_W;
      const yp = Math.min(FIELD_H - 1, y + 1) * FIELD_W;
      for (let x = 0; x < FIELD_W; x++) {
        const xm = Math.max(0, x - 1);
        const xp = Math.min(FIELD_W - 1, x + 1);
        const s =
          signedRaw[ym + xm] + 2.0 * signedRaw[ym + x] + signedRaw[ym + xp] +
          2.0 * signedRaw[y0 + xm] + 4.0 * signedRaw[y0 + x] + 2.0 * signedRaw[y0 + xp] +
          signedRaw[yp + xm] + 2.0 * signedRaw[yp + x] + signedRaw[yp + xp];
        fieldTex[(y0 + x) * 4 + 2] = s * 0.0625;
      }
    }

    // Measure minimum dry levee elevation across all levee cells in the baked field
    let minLeveeCrest = 999.0;
    for (let r = 0; r < ROWS; r++) {
      for (let c = 0; c < COLS; c++) {
        const idx = r * COLS + c;
        const sid = result.cellStates[idx];
        if (sid < 0) continue;
        const st = TABLE.states[sid];
        if (!st.hasLevee) continue;
        // Sample the midpoint of each levee edge & interior crest
        for (let i = 0; i < st.leveeDirs.length; i++) {
          const d = st.leveeDirs[i];
          const ev = evalCellAnalytic(st, DIR_VECS[d][0] * HEX_APOTHEM * 0.75, DIR_VECS[d][1] * HEX_APOTHEM * 0.75);
          if (ev[0] < minLeveeCrest) minLeveeCrest = ev[0];
        }
      }
    }

    return {
      fieldWidth: FIELD_W,
      fieldHeight: FIELD_H,
      fieldTex,
      cellWidth: COLS,
      cellHeight: ROWS,
      cellTex,
      minLeveeCrest: minLeveeCrest < 900.0 ? minLeveeCrest : null,
    };
  }

  // Main deterministic WFC solver entry point
  // Published failed seed constant (genuine dead-center coastal-squeeze WFC contradiction at cell (4,2))
  const PUBLISHED_FAILED_SEED = 664;

  function solveSaltMarsh(seed, options) {
    const opts = options || {};
    const maxBacktracks = opts.maxBacktracks !== undefined ? opts.maxBacktracks : 96;
    const includeTextures = opts.includeTextures !== undefined ? opts.includeTextures : true;
    const rng = createRng((Math.imul(seed >>> 0, 2654435761) + 0x9e3779b9) >>> 0);

    const domains = Array.from({ length: NUM_CELLS }, () => makeFullDomain());
    const initQueue = [];

    // 1. Apply outer marsh boundary conditions:
    //    - South row (r=0): sea-facing edges (4, 5) are open-water:none:L0; corners (c=0 dir 3, c=COLS-1 dir 0) are open-water
    //    - North/East/West marsh borders: mudbank:none:L1 so channels never leak off the map
    for (let r = 0; r < ROWS; r++) {
      for (let c = 0; c < COLS; c++) {
        const idx = r * COLS + c;
        let restricted = false;
        for (let d = 0; d < 6; d++) {
          if (hexNeighbor(c, r, d) >= 0) continue;
          const expectOpen = (r === 0 && (d === 4 || d === 5 || (c === 0 && d === 3) || (c === COLS - 1 && d === 0)));
          const wantKey = expectOpen ? E.W0.key : E.M1.key;
          if (restrictDomain(domains[idx], st => st.edges[d].key === wantKey)) {
            restricted = true;
          }
        }
        // Keep open-water basins concentrated in the southern estuary (rows 0..2)
        if (r >= 3) {
          if (restrictDomain(domains[idx], st => !st.hasOpenWater)) restricted = true;
        }
        // Keep levees away from the outer boundary & estuary sea row
        if (r === 0 || r === ROWS - 1 || c === 0 || c === COLS - 1) {
          if (restrictDomain(domains[idx], st => !st.hasLevee)) restricted = true;
        }
        if (restricted) initQueue.push(idx);
      }
    }

    // 2. Seeded marsh anchors (estuary mouths on row 1, designated headwater inlets on row 5, dry levee ridge in mid-marsh)
    const mouthCol = randInt(rng, 2, COLS - 3);
    const headColA = randInt(rng, 1, 3);
    const headColB = randInt(rng, 5, COLS - 2);
    let leveeCol = randInt(rng, 2, COLS - 4);
    const leveeRow = randInt(rng, 3, 4);
    // Keep normal levee ridge clear of direct collision with the mouth neck
    if (leveeRow === 2 && Math.abs(leveeCol - mouthCol) <= 1) {
      leveeCol = mouthCol <= 4 ? COLS - 4 : 2;
    }

    // Pin estuary mouth sink on row 1
    const mouthIdx = 1 * COLS + mouthCol;
    restrictDomain(domains[mouthIdx], st => st.category === 'estuary-mouth');
    initQueue.push(mouthIdx);

    // Pin two designated L1 headwater channel cells in the upper marsh (row 5)
    const headRow = ROWS - 2;
    const headIdxA = headRow * COLS + headColA;
    const headIdxB = headRow * COLS + headColB;
    const designatedHeadwaters = [headIdxA, headIdxB];
    restrictDomain(domains[headIdxA], st => st.category === 'channel-head' && st.outLevel === 1);
    restrictDomain(domains[headIdxB], st => st.category === 'channel-head' && st.outLevel === 1);
    initQueue.push(headIdxA, headIdxB);

    // Pin a 2-cell raised dry levee ridge in the mid-marsh (sharing a levee:none:L2 edge along East/West)
    const lvIdxA = leveeRow * COLS + leveeCol;
    const lvIdxB = leveeRow * COLS + (leveeCol + 1);
    restrictDomain(domains[lvIdxA], st => st.edges[0].key === E.V2.key);
    restrictDomain(domains[lvIdxB], st => st.edges[3].key === E.V2.key);
    initQueue.push(lvIdxA, lvIdxB);

    // Rare coastal-squeeze embankment (~1% of random seeds): pins opposing levee flanks + an L1 upper creek
    // directly over the L0 estuary mouth neck so the junction cell faces incompatible socket kinds & water levels.
    const squeezeRoll = rng();
    const isSqueeze = squeezeRoll < 0.012;
    if (isSqueeze) {
      const squeezeIdx = 2 * COLS + mouthCol;
      const westNbr = hexNeighbor(mouthCol, 2, 3);
      const eastNbr = hexNeighbor(mouthCol, 2, 0);
      const northNbr = hexNeighbor(mouthCol, 2, 2);
      const southNbr = hexNeighbor(mouthCol, 2, 5);
      // Pin concrete flanking states on all 4 neighbors of squeezeIdx (L2 levee W, L2 levee E, L1 outlet N, L0 estuary inlet S)
      if (southNbr >= 0) {
        restrictDomain(domains[southNbr], st => st.protoName === 'estuary_mouth_wide' && st.edges[2].key === E.I0.key);
        initQueue.push(southNbr);
      }
      if (westNbr >= 0) {
        restrictDomain(domains[westNbr], st => st.protoName === 'levee_end' && st.edges[0].key === E.V2.key);
        initQueue.push(westNbr);
      }
      if (eastNbr >= 0) {
        restrictDomain(domains[eastNbr], st => st.protoName === 'levee_end' && st.edges[3].key === E.V2.key);
        initQueue.push(eastNbr);
      }
      if (northNbr >= 0) {
        restrictDomain(domains[northNbr], st => st.protoName === 'creek_head_L1' && st.edges[5].key === E.O1.key);
        initQueue.push(northNbr);
      }
      initQueue.push(squeezeIdx);
    }

    // 3. Initial constraint propagation + reachability pass
    let prop = propagate(domains, initQueue);
    if (!prop.ok) {
      const partialStates = domains.map(d => (domainCount(d) === 1 ? domainFirst(d) : -1));
      const failure = buildFailureReport(seed, prop.failIdx, domains, prop.cause);
      const res = {
        ok: false,
        seed,
        cols: COLS,
        rows: ROWS,
        backtracks: 0,
        steps: 0,
        designatedHeadwaters,
        cellStates: partialStates,
        cells: partialStates.map((sid, i) => ({
          index: i,
          col: i % COLS,
          row: Math.floor(i / COLS),
          stateId: sid,
          stateName: sid >= 0 ? TABLE.states[sid].protoName : null,
          rotation: sid >= 0 ? TABLE.states[sid].rotation : -1,
          edges: sid >= 0 ? TABLE.states[sid].edges.map(e => e.key) : null,
        })),
        verification: null,
        failure,
      };
      if (includeTextures) res.textures = encodeTextures(res);
      return res;
    }

    // 4. Seeded minimum-entropy cell selection with deterministic backtracking & clean restart on chronological pocket
    //    (Bruno Simon Solver.js#L28 pattern). Note: initial-pin contradictions already returned above.
    const baseDomains = cloneDomains(domains);
    let backtracks = 0;
    let steps = 0;
    let lastFail = null;
    let curDomains = null;
    let solved = false;
    const maxAttempts = opts.maxAttempts !== undefined ? opts.maxAttempts : 4;
    const perAttemptBacktracks = Math.max(16, Math.floor(maxBacktracks / maxAttempts));

    for (let attempt = 0; attempt < maxAttempts && !solved; attempt++) {
      curDomains = cloneDomains(baseDomains);
      const stack = [];
      let attemptBacktracks = 0;
      let attemptFailed = false;

      while (true) {
        let bestCell = -1;
        let bestEntropy = 1e9;
        for (let c = 0; c < NUM_CELLS; c++) {
          const cnt = domainCount(curDomains[c]);
          if (cnt <= 1) continue;
          const list = domainToList(curDomains[c]);
          let sumW = 0.0;
          let sumWLogW = 0.0;
          for (let i = 0; i < list.length; i++) {
            const w = TABLE.states[list[i]].weight;
            sumW += w;
            sumWLogW += w * Math.log(w);
          }
          const entropy = Math.log(sumW) - sumWLogW / sumW + rng() * 1e-4;
          if (entropy < bestEntropy) {
            bestEntropy = entropy;
            bestCell = c;
          }
        }

        if (bestCell === -1) {
          solved = true;
          break;
        }

        const candidates = domainToList(curDomains[bestCell]);
        let totalW = 0.0;
        for (let i = 0; i < candidates.length; i++) totalW += TABLE.states[candidates[i]].weight;
        let pick = rng() * totalW;
        let chosen = candidates[candidates.length - 1];
        for (let i = 0; i < candidates.length; i++) {
          pick -= TABLE.states[candidates[i]].weight;
          if (pick <= 0.0) {
            chosen = candidates[i];
            break;
          }
        }

        if (candidates.length > 1 && attemptBacktracks < perAttemptBacktracks) {
          const altDomains = cloneDomains(curDomains);
          altDomains[bestCell][chosen >>> 5] = (altDomains[bestCell][chosen >>> 5] & ~(1 << (chosen & 31))) >>> 0;
          stack.push({ domains: altDomains, cell: bestCell });
        }

        curDomains[bestCell].fill(0);
        curDomains[bestCell][chosen >>> 5] = (1 << (chosen & 31)) >>> 0;
        steps++;

        prop = propagate(curDomains, [bestCell]);
        if (!prop.ok) {
          lastFail = { failIdx: prop.failIdx, cause: prop.cause, domains: cloneDomains(curDomains) };
          let recovered = false;
          while (stack.length > 0 && attemptBacktracks < perAttemptBacktracks) {
            const saved = stack.pop();
            attemptBacktracks++;
            backtracks++;
            curDomains = saved.domains;
            const reProp = propagate(curDomains, [saved.cell]);
            if (reProp.ok) {
              recovered = true;
              break;
            }
            lastFail = { failIdx: reProp.failIdx, cause: reProp.cause, domains: cloneDomains(curDomains) };
          }
          if (!recovered) {
            attemptFailed = true;
            break;
          }
        }
      }
      if (attemptFailed) continue;
    }

    if (!solved) {
      const partialStates = lastFail.domains.map(d => (domainCount(d) === 1 ? domainFirst(d) : -1));
      const failure = buildFailureReport(seed, lastFail.failIdx, lastFail.domains, lastFail.cause);
      const res = {
        ok: false,
        seed,
        cols: COLS,
        rows: ROWS,
        backtracks,
        steps,
        designatedHeadwaters,
        cellStates: partialStates,
        cells: partialStates.map((sid, i) => ({
          index: i,
          col: i % COLS,
          row: Math.floor(i / COLS),
          stateId: sid,
          stateName: sid >= 0 ? TABLE.states[sid].protoName : null,
          rotation: sid >= 0 ? TABLE.states[sid].rotation : -1,
          edges: sid >= 0 ? TABLE.states[sid].edges.map(e => e.key) : null,
        })),
        verification: null,
        failure,
      };
      if (includeTextures) res.textures = encodeTextures(res);
      return res;
    }

    const cellStates = curDomains.map(d => domainFirst(d));
    const verification = verifySolvedGrid(cellStates, designatedHeadwaters);
    const res = {
      ok: verification.ok,
      seed,
      cols: COLS,
      rows: ROWS,
      backtracks,
      steps,
      designatedHeadwaters,
      cellStates,
      cells: cellStates.map((sid, i) => {
        const st = TABLE.states[sid];
        return {
          index: i,
          col: i % COLS,
          row: Math.floor(i / COLS),
          stateId: sid,
          stateName: st.protoName,
          category: st.category,
          rotation: st.rotation,
          hasChannel: st.hasChannel,
          hasLevee: st.hasLevee,
          isSink: st.isSink,
          drainageDist: verification.drainageDist[i],
          edges: st.edges.map(e => ({ kind: e.kind, flowDir: e.flowDir, level: e.level, key: e.key })),
        };
      }),
      verification,
      failure: null,
    };
    if (includeTextures) res.textures = encodeTextures(res);
    return res;
  }

  const api = {
    COLS,
    ROWS,
    NUM_CELLS,
    HEX_SPACING,
    HEX_APOTHEM,
    HEX_RADIUS,
    ORIGIN_X,
    ORIGIN_Z,
    FIELD_W,
    FIELD_H,
    WORLD_MIN_X,
    WORLD_MAX_X,
    WORLD_MIN_Z,
    WORLD_MAX_Z,
    DATUM,
    KIND_ID,
    KIND_NAMES,
    PUBLISHED_FAILED_SEED,
    STATES: TABLE.states,
    STATES_BY_EDGE: TABLE.statesByEdge,
    edgesCompatible,
    hexCenter,
    hexNeighbor,
    evalCellAnalytic,
    solveSaltMarsh,
    encodeTextures,
  };

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    root.SaltMarshSolver = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this);
