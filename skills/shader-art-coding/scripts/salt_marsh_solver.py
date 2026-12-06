#!/usr/bin/env python3
"""Salt-marsh connected-topology WFC solver, outlet-graph drainage pass, failure diagnostics,
and GPU texture encoder (stdlib Python only, bit-identical to salt_marsh_solver.js).

Original implementation inspired by:
  - Felix Turner, hex-map-wfc (HexWFCCore.js rotated state preindexing by edge kind/direction/level, WavesMask.js)
  - Bruno Simon, wave-function-collapse-2d-tiles (Solver.js explicit seeded minimum-entropy cell selection)
  - glsl-studies terrain/lib/08_tidal_marsh.glsl (salt-marsh datum & intertidal cross-sections)
"""

from __future__ import annotations

import array
import math
from dataclasses import dataclass

SQRT3 = math.sqrt(3.0)
COLS = 9
ROWS = 7
NUM_CELLS = COLS * ROWS
HEX_SPACING = 12.0
HEX_APOTHEM = 6.0
HEX_RADIUS = HEX_SPACING / SQRT3
ORIGIN_X = 51.0
ORIGIN_Z = (ROWS - 1) * 0.5 * HEX_SPACING * (SQRT3 * 0.5)

FIELD_W = 384
FIELD_H = 384
WORLD_MIN_X = -60.0
WORLD_MAX_X = 60.0
WORLD_MIN_Z = -42.0
WORLD_MAX_Z = 42.0

PUBLISHED_FAILED_SEED = 664

DATUM = {
    "H_BED_L0": -0.86,
    "H_BED_L1": -0.68,
    "H_OPEN": -0.62,
    "H_SHOAL": -0.10,
    "H_BANK": 0.86,
    "H_LEVEE_CREST": 1.48,
    "W_LEVEL_OFFSET": [0.00, 0.14, 0.28],
    "TEST_TIDE": 0.18,
    "DEFAULT_TIDE": 0.10,
    "FLOOD_TIDE": 0.60,
    "CH_FLOOR_W_L0": 0.55,
    "CH_HALF_W_L0": 2.85,
    "CH_FLOOR_W_L1": 0.42,
    "CH_HALF_W_L1": 2.35,
    "LV_CROWN_W": 0.65,
    "LV_HALF_W": 2.85,
}

KIND_ID = {
    "mudbank": 0,
    "inlet": 1,
    "outlet": 2,
    "levee": 3,
    "open-water": 4,
}
KIND_NAMES = ["mudbank", "inlet", "outlet", "levee", "open-water"]
DIR_ANGLES = [d * math.pi / 3.0 for d in range(6)]
DIR_VECS = [(math.cos(a), math.sin(a)) for a in DIR_ANGLES]


@dataclass(frozen=True)
class EdgeDef:
    kind: str
    kind_id: int
    flow_dir: str
    level: int
    key: str


def _edge(kind: str, flow_dir: str, level: int) -> EdgeDef:
    return EdgeDef(kind, KIND_ID[kind], flow_dir, level, f"{kind}:{flow_dir}:L{level}")


E_M1 = _edge("mudbank", "none", 1)
E_I0 = _edge("inlet", "in", 0)
E_O0 = _edge("outlet", "out", 0)
E_I1 = _edge("inlet", "in", 1)
E_O1 = _edge("outlet", "out", 1)
E_V2 = _edge("levee", "none", 2)
E_W0 = _edge("open-water", "none", 0)


def edges_compatible(a: EdgeDef, b: EdgeDef) -> bool:
    if a.level != b.level:
        return False
    if a.kind == "inlet":
        return b.kind == "outlet" and a.flow_dir == "in" and b.flow_dir == "out"
    if a.kind == "outlet":
        return b.kind == "inlet" and a.flow_dir == "out" and b.flow_dir == "in"
    return a.kind == b.kind and a.flow_dir == "none" and b.flow_dir == "none"


def opposite_edge_key(e: EdgeDef) -> str:
    if e.kind == "inlet":
        return f"outlet:out:L{e.level}"
    if e.kind == "outlet":
        return f"inlet:in:L{e.level}"
    return e.key


def _imul(a: int, b: int) -> int:
    """Exact 32-bit signed/unsigned wrap matching JS Math.imul."""
    return ((a & 0xFFFFFFFF) * (b & 0xFFFFFFFF)) & 0xFFFFFFFF


class Mulberry32:
    def __init__(self, seed: int) -> None:
        self.state = (seed & 0xFFFFFFFF) or 1

    def next(self) -> float:
        self.state = (self.state + 0x6D2B79F5) & 0xFFFFFFFF
        t = _imul(self.state ^ (self.state >> 15), 1 | self.state)
        t = ((t + _imul(t ^ (t >> 7), 61 | t)) ^ t) & 0xFFFFFFFF
        t = (t ^ (t >> 14)) & 0xFFFFFFFF
        return t / 4294967296.0

    def rand_int(self, lo: int, hi_inclusive: int) -> int:
        return lo + int(math.floor(self.next() * (hi_inclusive - lo + 1)))


def hex_center(col: int, row: int) -> tuple[float, float]:
    x = (col + 0.5 * (row & 1)) * HEX_SPACING - ORIGIN_X
    z = row * HEX_SPACING * (SQRT3 * 0.5) - ORIGIN_Z
    return (x, z)


def hex_neighbor(col: int, row: int, direction: int) -> int:
    odd = row & 1
    if direction == 0:
        nc, nr = col + 1, row
    elif direction == 1:
        nc, nr = col + odd, row + 1
    elif direction == 2:
        nc, nr = col - 1 + odd, row + 1
    elif direction == 3:
        nc, nr = col - 1, row
    elif direction == 4:
        nc, nr = col - 1 + odd, row - 1
    else:
        nc, nr = col + odd, row - 1
    if nc < 0 or nc >= COLS or nr < 0 or nr >= ROWS:
        return -1
    return nr * COLS + nc


PROTOTYPES = [
    ("open_water",         [E_W0, E_W0, E_W0, E_W0, E_W0, E_W0], 1.6,  "open-water",     True),
    ("shore_straight",     [E_W0, E_M1, E_M1, E_M1, E_W0, E_W0], 2.2,  "submerged-bank", False),
    ("shore_cove",         [E_M1, E_M1, E_M1, E_M1, E_W0, E_W0], 2.0,  "submerged-bank", False),
    ("shore_point",        [E_W0, E_M1, E_M1, E_W0, E_W0, E_W0], 1.8,  "submerged-bank", False),
    ("shore_bay",          [E_W0, E_M1, E_W0, E_W0, E_W0, E_W0], 1.2,  "submerged-bank", False),

    ("estuary_mouth_wide", [E_W0, E_M1, E_I0, E_M1, E_W0, E_W0], 3.4,  "estuary-mouth",  True),
    ("estuary_mouth_cove", [E_M1, E_M1, E_I0, E_M1, E_W0, E_W0], 3.0,  "estuary-mouth",  True),
    ("estuary_mouth_side", [E_W0, E_I0, E_M1, E_M1, E_W0, E_W0], 2.8,  "estuary-mouth",  True),
    ("estuary_mouth_fork", [E_W0, E_I0, E_M1, E_I0, E_W0, E_W0], 2.2,  "estuary-mouth",  True),
    ("estuary_mouth_ptL",  [E_W0, E_M1, E_I0, E_W0, E_W0, E_W0], 2.0,  "estuary-mouth",  True),
    ("estuary_mouth_ptR",  [E_W0, E_I0, E_M1, E_W0, E_W0, E_W0], 2.0,  "estuary-mouth",  True),
    ("estuary_mouth_open", [E_W0, E_W0, E_I0, E_W0, E_W0, E_W0], 1.5,  "estuary-mouth",  True),

    ("creek_straight_L0",  [E_M1, E_M1, E_I0, E_M1, E_M1, E_O0], 3.2,  "channel",        False),
    ("creek_bend120_L0_L", [E_M1, E_I0, E_M1, E_M1, E_M1, E_O0], 3.0,  "channel",        False),
    ("creek_bend120_L0_R", [E_M1, E_M1, E_M1, E_I0, E_M1, E_O0], 3.0,  "channel",        False),
    ("creek_bend60_L0_L",  [E_I0, E_M1, E_M1, E_M1, E_M1, E_O0], 1.5,  "channel",        False),
    ("creek_bend60_L0_R",  [E_M1, E_M1, E_M1, E_M1, E_I0, E_O0], 1.5,  "channel",        False),
    ("creek_fork_L0",      [E_M1, E_I0, E_M1, E_I0, E_M1, E_O0], 2.4,  "channel-fork",   False),
    ("creek_fork_adjL_L0", [E_M1, E_I0, E_I0, E_M1, E_M1, E_O0], 1.8,  "channel-fork",   False),
    ("creek_fork_adjR_L0", [E_M1, E_M1, E_I0, E_I0, E_M1, E_O0], 1.8,  "channel-fork",   False),
    ("creek_head_L0",      [E_M1, E_M1, E_M1, E_M1, E_M1, E_O0], 0.4,  "channel-head",   False),

    ("creek_step_straight",[E_M1, E_M1, E_I1, E_M1, E_M1, E_O0], 3.4,  "channel-step",   False),
    ("creek_step_bendL",   [E_M1, E_I1, E_M1, E_M1, E_M1, E_O0], 3.2,  "channel-step",   False),
    ("creek_step_bendR",   [E_M1, E_M1, E_M1, E_I1, E_M1, E_O0], 3.2,  "channel-step",   False),
    ("creek_step_fork",    [E_M1, E_I1, E_M1, E_I1, E_M1, E_O0], 2.6,  "channel-step",   False),
    ("creek_step_mixL",    [E_M1, E_I1, E_M1, E_I0, E_M1, E_O0], 2.4,  "channel-step",   False),
    ("creek_step_mixR",    [E_M1, E_I0, E_M1, E_I1, E_M1, E_O0], 2.4,  "channel-step",   False),

    ("creek_straight_L1",  [E_M1, E_M1, E_I1, E_M1, E_M1, E_O1], 2.8,  "channel",        False),
    ("creek_bend120_L1_L", [E_M1, E_I1, E_M1, E_M1, E_M1, E_O1], 2.6,  "channel",        False),
    ("creek_bend120_L1_R", [E_M1, E_M1, E_M1, E_I1, E_M1, E_O1], 2.6,  "channel",        False),
    ("creek_bend60_L1_L",  [E_I1, E_M1, E_M1, E_M1, E_M1, E_O1], 1.2,  "channel",        False),
    ("creek_bend60_L1_R",  [E_M1, E_M1, E_M1, E_M1, E_I1, E_O1], 1.2,  "channel",        False),
    ("creek_fork_L1",      [E_M1, E_I1, E_M1, E_I1, E_M1, E_O1], 2.0,  "channel-fork",   False),
    ("creek_head_L1",      [E_M1, E_M1, E_M1, E_M1, E_M1, E_O1], 0.7,  "channel-head",   False),

    ("mudbank_plain",      [E_M1, E_M1, E_M1, E_M1, E_M1, E_M1], 15.0, "mudbank",        False),

    ("levee_straight",     [E_V2, E_M1, E_M1, E_V2, E_M1, E_M1], 1.6,  "levee",          False),
    ("levee_bend120",      [E_V2, E_M1, E_V2, E_M1, E_M1, E_M1], 1.4,  "levee",          False),
    ("levee_end",          [E_V2, E_M1, E_M1, E_M1, E_M1, E_M1], 2.6,  "levee",          False),
    ("levee_flank_L0",     [E_V2, E_M1, E_I0, E_M1, E_M1, E_O0], 1.8,  "levee-flank",    False),
    ("levee_flank_L1",     [E_V2, E_M1, E_I1, E_M1, E_M1, E_O1], 1.6,  "levee-flank",    False),
    ("levee_flank_step",   [E_V2, E_M1, E_I1, E_M1, E_M1, E_O0], 1.6,  "levee-flank",    False),
]


@dataclass
class HexState:
    id: int
    proto_name: str
    rotation: int
    weight: float
    category: str
    is_sink: bool
    edges: tuple[EdgeDef, ...]
    in_dirs: tuple[int, ...]
    out_dir: int
    out_level: int
    levee_dirs: tuple[int, ...]
    water_dirs: tuple[int, ...]
    has_channel: bool
    has_levee: bool
    has_open_water: bool
    edge_kind_bits: int
    edge_level_bits: int


def _build_state_table():
    states: list[HexState] = []
    seen: set[str] = set()
    for name, proto_edges, weight, category, is_sink in PROTOTYPES:
        for rot in range(6):
            edges = tuple(proto_edges[(d - rot) % 6] for d in range(6))
            sig = category + "|" + ",".join(e.key for e in edges)
            if sig in seen:
                continue
            seen.add(sig)

            in_dirs = []
            out_dir = -1
            out_level = -1
            levee_dirs = []
            water_dirs = []
            for d in range(6):
                ek = edges[d].kind
                if ek == "inlet":
                    in_dirs.append(d)
                elif ek == "outlet":
                    out_dir = d
                    out_level = edges[d].level
                elif ek == "levee":
                    levee_dirs.append(d)
                elif ek == "open-water":
                    water_dirs.append(d)

            if out_dir in (1, 2):
                continue

            kind_bits = 0
            level_bits = 0
            for d in range(6):
                kind_bits |= (edges[d].kind_id & 7) << (d * 3)
                level_bits |= (edges[d].level & 3) << (d * 2)

            states.append(HexState(
                id=len(states),
                proto_name=name,
                rotation=rot,
                weight=weight,
                category=category,
                is_sink=is_sink,
                edges=edges,
                in_dirs=tuple(in_dirs),
                out_dir=out_dir,
                out_level=out_level,
                levee_dirs=tuple(levee_dirs),
                water_dirs=tuple(water_dirs),
                has_channel=bool(in_dirs) or out_dir != -1,
                has_levee=bool(levee_dirs),
                has_open_water=bool(water_dirs),
                edge_kind_bits=kind_bits,
                edge_level_bits=level_bits,
            ))

    num_states = len(states)
    states_by_edge: list[dict[str, list[int]]] = [{} for _ in range(6)]
    for s, st in enumerate(states):
        for d in range(6):
            states_by_edge[d].setdefault(st.edges[d].key, []).append(s)

    compat: list[list[int]] = [[0] * 6 for _ in range(num_states)]
    for s, st in enumerate(states):
        for d in range(6):
            opp = (d + 3) % 6
            ea = st.edges[d]
            mask = 0
            for n, nst in enumerate(states):
                if edges_compatible(ea, nst.edges[opp]):
                    mask |= 1 << n
            compat[s][d] = mask

    full_mask = (1 << num_states) - 1

    # Fast precomputed bitmasks for O(1) bitwise propagation & reachability in Python
    # Mask of all states having each (dir, edge_key) and matching compat mask per edge_key
    edge_key_state_masks: list[list[tuple[int, int]]] = [[] for _ in range(6)]
    for d in range(6):
        opp = (d + 3) % 6
        for key, sids in states_by_edge[d].items():
            smask = 0
            for s in sids:
                smask |= 1 << s
            cmask = compat[sids[0]][d]
            edge_key_state_masks[d].append((smask, cmask))

    # Sink inlet masks: list of (in_dir, level, state_mask)
    sink_in_masks: list[tuple[int, int, int]] = []
    # Channel transitions: out_to_in_masks[(out_dir, out_lvl)] -> list of (in_dir, in_lvl, state_mask)
    out_to_in_masks: dict[tuple[int, int], list[tuple[int, int, int]]] = {}
    # Non-sink channel states grouped by (out_dir, out_lvl) -> state_mask
    out_state_masks: list[tuple[int, int, int]] = []

    tmp_sink: dict[tuple[int, int], int] = {}
    tmp_o2i: dict[tuple[int, int], dict[tuple[int, int], int]] = {}
    tmp_out: dict[tuple[int, int], int] = {}
    for s, st in enumerate(states):
        bit = 1 << s
        if st.is_sink and st.in_dirs:
            for in_d in st.in_dirs:
                lvl = st.edges[in_d].level
                if lvl <= 1:
                    tmp_sink[(in_d, lvl)] = tmp_sink.get((in_d, lvl), 0) | bit
        elif not st.is_sink and st.out_dir != -1:
            ok = (st.out_dir, st.out_level)
            tmp_out[ok] = tmp_out.get(ok, 0) | bit
            sub = tmp_o2i.setdefault(ok, {})
            for in_d in st.in_dirs:
                lvl = st.edges[in_d].level
                if lvl <= 1:
                    sub[(in_d, lvl)] = sub.get((in_d, lvl), 0) | bit

    for (in_d, lvl), m in tmp_sink.items():
        sink_in_masks.append((in_d, lvl, m))
    for ok, sub in tmp_o2i.items():
        out_to_in_masks[ok] = [(in_d, lvl, m) for (in_d, lvl), m in sub.items()]
    for (out_d, out_lvl), m in tmp_out.items():
        out_state_masks.append((out_d, out_lvl, m))

    # Open-water reachability bitmasks:
    #   ow_dir_mask[d] = bitmask of states having open-water on edge d
    #   ow_dir_to_dirs[d] = list of (other_d, bitmask of states having open-water on both d and other_d)
    ow_dir_mask = [0] * 6
    ow_dir_to_dirs: list[list[tuple[int, int]]] = [[] for _ in range(6)]
    for d in range(6):
        sub_ow: dict[int, int] = {}
        for s, st in enumerate(states):
            if st.edges[d].kind == "open-water":
                bit = 1 << s
                ow_dir_mask[d] |= bit
                for od in st.water_dirs:
                    sub_ow[od] = sub_ow.get(od, 0) | bit
        ow_dir_to_dirs[d] = list(sub_ow.items())

    neighbors_table = [[hex_neighbor(idx % COLS, idx // COLS, d) for d in range(6)] for idx in range(NUM_CELLS)]

    return (
        states, states_by_edge, compat, full_mask,
        edge_key_state_masks, sink_in_masks, out_to_in_masks, out_state_masks,
        ow_dir_mask, ow_dir_to_dirs, neighbors_table
    )


(
    STATES, STATES_BY_EDGE, COMPAT, FULL_MASK,
    EDGE_KEY_MASKS, SINK_IN_MASKS, OUT_TO_IN_MASKS, OUT_STATE_MASKS,
    OW_DIR_MASK, OW_DIR_TO_DIRS, NEIGHBORS
) = _build_state_table()
NUM_STATES = len(STATES)


def _bit_iter(mask: int):
    while mask:
        lsb = mask & -mask
        yield lsb.bit_length() - 1
        mask ^= lsb


def _bit_count(mask: int) -> int:
    return bin(mask).count("1")


def _restrict(mask: int, pred) -> tuple[int, bool]:
    nxt = mask
    for s in _bit_iter(mask):
        if not pred(STATES[s]):
            nxt &= ~(1 << s)
    return nxt, (nxt != mask)


def _build_failure_report(seed: int, fail_idx: int, domains: list[int], forced_cause: str) -> dict:
    col = fail_idx % COLS
    row = fail_idx // COLS
    conflicting = []
    seen_levels = set()
    seen_kinds = set()

    for d in range(6):
        n_idx = hex_neighbor(col, row, d)
        if n_idx < 0:
            continue
        opp = (d + 3) % 6
        n_list = list(_bit_iter(domains[n_idx]))
        if not n_list:
            continue
        edge_set = {STATES[sid].edges[opp].key for sid in n_list}
        if len(edge_set) == 1:
            st = STATES[n_list[0]]
            n_edge = st.edges[opp]
            req_key = opposite_edge_key(n_edge)
            seen_levels.add(n_edge.level)
            seen_kinds.add(n_edge.kind)
            if n_edge.kind != "mudbank":
                conflicting.append({
                    "col": n_idx % COLS,
                    "row": n_idx // COLS,
                    "index": n_idx,
                    "dirFromFail": d,
                    "dirFromNeighbor": opp,
                    "neighborEdgeKey": n_edge.key,
                    "requiredEdgeKey": req_key,
                    "neighborKind": n_edge.kind,
                    "neighborLevel": n_edge.level,
                    "stateName": st.proto_name,
                })

    constraint = forced_cause or "socket_compatibility_conflict"
    if constraint == "outlet_reachability_blocked":
        reason = (
            f"Cell ({col},{row}) has no channel state whose outlet can drain to an estuary "
            "open-water sink (blocked by dry levee or water-elevation barrier)."
        )
    elif len(seen_levels) >= 2 and ("levee" in seen_kinds or "open-water" in seen_kinds):
        constraint = "water_elevation_and_socket_conflict"
        parts = "; ".join(f"dir {n['dirFromFail']} requires {n['requiredEdgeKey']}" for n in conflicting)
        reason = (
            f"Cell ({col},{row}) faces incompatible neighbor socket kinds and water elevation levels "
            f"({parts}): no rotated hex state satisfies all paired edge keys."
        )
    elif len(seen_levels) >= 2:
        constraint = "water_elevation_mismatch"
        parts = ", ".join(n["requiredEdgeKey"] for n in conflicting)
        reason = f"Cell ({col},{row}) requires conflicting water elevation levels across adjacent edges ({parts})."
    else:
        constraint = "socket_kind_conflict"
        parts = ", ".join(n["requiredEdgeKey"] for n in conflicting)
        reason = f"Cell ({col},{row}) has incompatible adjacent socket constraints ({parts})."

    return {
        "seed": seed,
        "failingCell": {"col": col, "row": row, "index": fail_idx},
        "constraint": constraint,
        "reason": reason,
        "conflictingNeighbors": conflicting,
    }


def _propagate(domains: list[int], queue: list[int]) -> tuple[bool, int, str]:
    in_queue = bytearray(NUM_CELLS)
    for c in queue:
        in_queue[c] = 1
    head = 0

    def run_ac3() -> tuple[bool, int, str]:
        nonlocal head
        while head < len(queue):
            cell = queue[head]
            head += 1
            in_queue[cell] = 0
            dom = domains[cell]
            nbrs = NEIGHBORS[cell]
            for d in range(6):
                n_idx = nbrs[d]
                if n_idx < 0:
                    continue
                union_mask = 0
                for smask, cmask in EDGE_KEY_MASKS[d]:
                    if dom & smask:
                        union_mask |= cmask
                nxt = domains[n_idx] & union_mask
                if nxt == 0:
                    domains[n_idx] = 0
                    return (False, n_idx, "socket_compatibility_conflict")
                if nxt != domains[n_idx]:
                    domains[n_idx] = nxt
                    if not in_queue[n_idx]:
                        queue.append(n_idx)
                        in_queue[n_idx] = 1
        return (True, -1, "")

    for _ in range(8):
        ok, fail_idx, cause = run_ac3()
        if not ok:
            return (False, fail_idx, cause)

        num_ports = NUM_CELLS * 6 * 2
        reachable_out = bytearray(num_ports)
        reachable_in = bytearray(num_ports)
        bfs_queue: list[int] = []

        for c in range(NUM_CELLS):
            dom = domains[c]
            for in_dir, lvl, smask in SINK_IN_MASKS:
                if dom & smask:
                    key = (c * 6 + in_dir) * 2 + lvl
                    if not reachable_in[key]:
                        reachable_in[key] = 1
                        bfs_queue.append(key)

        b_head = 0
        while b_head < len(bfs_queue):
            in_key = bfs_queue[b_head]
            b_head += 1
            lvl = in_key & 1
            tmp = in_key >> 1
            in_dir = tmp % 6
            cell = tmp // 6
            p_idx = NEIGHBORS[cell][in_dir]
            if p_idx < 0:
                continue
            out_dir = (in_dir + 3) % 6
            out_key = (p_idx * 6 + out_dir) * 2 + lvl
            if reachable_out[out_key]:
                continue
            reachable_out[out_key] = 1

            p_dom = domains[p_idx]
            transitions = OUT_TO_IN_MASKS.get((out_dir, lvl))
            if transitions:
                for p_in_dir, p_in_lvl, smask in transitions:
                    if p_dom & smask:
                        next_key = (p_idx * 6 + p_in_dir) * 2 + p_in_lvl
                        if not reachable_in[next_key]:
                            reachable_in[next_key] = 1
                            bfs_queue.append(next_key)

        pruned_any = False
        for c in range(NUM_CELLS):
            dom = domains[c]
            nxt = dom
            base = c * 6
            for out_dir, out_lvl, smask in OUT_STATE_MASKS:
                if (nxt & smask) and not reachable_out[(base + out_dir) * 2 + out_lvl]:
                    nxt &= ~smask
            if nxt == 0:
                domains[c] = 0
                return (False, c, "outlet_reachability_blocked")
            if nxt != dom:
                domains[c] = nxt
                pruned_any = True
                if not in_queue[c]:
                    queue.append(c)
                    in_queue[c] = 1

        # Southern-estuary open-water reachability pruning (zero isolated inland puddles)
        ow_reach = bytearray(NUM_CELLS * 6)
        ow_queue: list[int] = []
        for col in range(COLS):
            dom = domains[col]
            for d in (4, 5):
                if dom & OW_DIR_MASK[d]:
                    k = col * 6 + d
                    if not ow_reach[k]:
                        ow_reach[k] = 1
                        ow_queue.append(k)
        ow_head = 0
        while ow_head < len(ow_queue):
            key = ow_queue[ow_head]
            ow_head += 1
            cell = key // 6
            d = key % 6
            dom = domains[cell]
            nbrs = NEIGHBORS[cell]
            for od, smask in OW_DIR_TO_DIRS[d]:
                if dom & smask:
                    nk = cell * 6 + od
                    if not ow_reach[nk]:
                        ow_reach[nk] = 1
                        ow_queue.append(nk)
                    n_idx = nbrs[od]
                    if n_idx >= 0:
                        ok2 = n_idx * 6 + ((od + 3) % 6)
                        if not ow_reach[ok2]:
                            ow_reach[ok2] = 1
                            ow_queue.append(ok2)

        for c in range(NUM_CELLS):
            dom = domains[c]
            nxt = dom
            base = c * 6
            for d in range(6):
                if (nxt & OW_DIR_MASK[d]) and not ow_reach[base + d]:
                    nxt &= ~OW_DIR_MASK[d]
            if nxt == 0:
                domains[c] = 0
                return (False, c, "outlet_reachability_blocked")
            if nxt != dom:
                domains[c] = nxt
                pruned_any = True
                if not in_queue[c]:
                    queue.append(c)
                    in_queue[c] = 1
        if not pruned_any:
            break

    return (True, -1, "")


def verify_solved_grid(cell_states: list[int], designated_headwaters: list[int]) -> dict:
    checked_edges = 0
    socket_errors = 0
    for r in range(ROWS):
        for c in range(COLS):
            idx = r * COLS + c
            st = STATES[cell_states[idx]]
            for d in range(3):
                n_idx = hex_neighbor(c, r, d)
                if n_idx < 0:
                    continue
                checked_edges += 1
                opp = (d + 3) % 6
                if not edges_compatible(st.edges[d], STATES[cell_states[n_idx]].edges[opp]):
                    socket_errors += 1

    drainage_dist = [-1] * NUM_CELLS
    bfs: list[int] = []
    channel_cells = 0
    sink_cells = 0
    levee_cells = 0

    for idx in range(NUM_CELLS):
        st = STATES[cell_states[idx]]
        if st.has_levee:
            levee_cells += 1
        if st.is_sink:
            sink_cells += 1
            if st.has_channel:
                drainage_dist[idx] = 0
                bfs.append(idx)
                channel_cells += 1
        elif st.has_channel:
            channel_cells += 1

    head = 0
    while head < len(bfs):
        cur = bfs[head]
        head += 1
        st = STATES[cell_states[cur]]
        c, r = cur % COLS, cur // COLS
        for in_dir in st.in_dirs:
            p_idx = hex_neighbor(c, r, in_dir)
            if p_idx < 0:
                continue
            p_st = STATES[cell_states[p_idx]]
            opp = (in_dir + 3) % 6
            if p_st.out_dir == opp and p_st.edges[opp].level == st.edges[in_dir].level:
                if drainage_dist[p_idx] == -1:
                    drainage_dist[p_idx] = drainage_dist[cur] + 1
                    bfs.append(p_idx)

    reachable = 0
    unreachable = []
    for idx in range(NUM_CELLS):
        if STATES[cell_states[idx]].has_channel:
            if drainage_dist[idx] >= 0:
                reachable += 1
            else:
                unreachable.append(idx)

    designated_ok = all(drainage_dist[h] >= 0 for h in designated_headwaters)

    # Verify all open-water cells connect to southern estuary (row 0)
    ow_vis = bytearray(NUM_CELLS)
    ow_bfs: list[int] = []
    for col in range(COLS):
        if STATES[cell_states[col]].has_open_water:
            ow_vis[col] = 1
            ow_bfs.append(col)
    ow_h = 0
    while ow_h < len(ow_bfs):
        cur = ow_bfs[ow_h]
        ow_h += 1
        st = STATES[cell_states[cur]]
        for wd in st.water_dirs:
            n_idx = NEIGHBORS[cur][wd]
            if n_idx >= 0 and not ow_vis[n_idx] and STATES[cell_states[n_idx]].has_open_water:
                ow_vis[n_idx] = 1
                ow_bfs.append(n_idx)
    isolated_ow = [idx for idx in range(NUM_CELLS) if STATES[cell_states[idx]].has_open_water and not ow_vis[idx]]

    return {
        "ok": socket_errors == 0 and not unreachable and designated_ok and not isolated_ow and levee_cells > 0 and channel_cells > 0,
        "checkedEdges": checked_edges,
        "socketErrors": socket_errors,
        "channelCells": channel_cells,
        "sinkCells": sink_cells,
        "leveeCells": levee_cells,
        "reachableChannelCells": reachable,
        "unreachableChannels": unreachable,
        "isolatedOpenWater": isolated_ow,
        "designatedReachable": designated_ok,
        "drainageDist": drainage_dist,
    }


def _quintic_step(a: float, b: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - a) / max(b - a, 1e-6)))
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


def _dist_quad_bezier(px: float, pz: float, ax: float, az: float, cx: float, cz: float, bx: float, bz: float) -> tuple[float, float]:
    best_d2 = 1e18
    best_t = 0.0
    prev_x, prev_z = ax, az
    n = 10
    for i in range(1, n + 1):
        t = i / n
        omt = 1.0 - t
        qx = omt * omt * ax + 2.0 * omt * t * cx + t * t * bx
        qz = omt * omt * az + 2.0 * omt * t * cz + t * t * bz
        dx = qx - prev_x
        dz = qz - prev_z
        len2 = dx * dx + dz * dz
        u = ((px - prev_x) * dx + (pz - prev_z) * dz) / len2 if len2 > 1e-12 else 0.0
        if u < 0.0:
            u = 0.0
        elif u > 1.0:
            u = 1.0
        ex = prev_x + u * dx - px
        ez = prev_z + u * dz - pz
        d2 = ex * ex + ez * ez
        if d2 < best_d2:
            best_d2 = d2
            best_t = (i - 1 + u) / n
        prev_x, prev_z = qx, qz
    return (math.sqrt(best_d2), best_t)


def _dist_segment(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> tuple[float, float]:
    dx = bx - ax
    dz = bz - az
    len2 = dx * dx + dz * dz
    u = ((px - ax) * dx + (pz - az) * dz) / len2 if len2 > 1e-12 else 0.0
    if u < 0.0:
        u = 0.0
    elif u > 1.0:
        u = 1.0
    ex = ax + u * dx - px
    ez = az + u * dz - pz
    return (math.sqrt(ex * ex + ez * ez), u)


def eval_cell_analytic(st: HexState, lx: float, lz: float) -> tuple[float, float, float, float]:
    if st.category == "mudbank":
        return (DATUM["H_BANK"], DATUM["W_LEVEL_OFFSET"][1], 0.0, 0.0)
    if st.category == "open-water":
        return (DATUM["H_OPEN"], DATUM["W_LEVEL_OFFSET"][0], 0.0, 1.0)

    sum_w = 0.0
    water_w = 0.0
    w_off_num = 0.0
    for d in range(6):
        proj = lx * DIR_VECS[d][0] + lz * DIR_VECS[d][1]
        ed = max(HEX_APOTHEM - proj, 0.0)
        w = 1.0 / (ed * ed + 1e-8)
        sum_w += w
        edge = st.edges[d]
        e_water_lvl = DATUM["W_LEVEL_OFFSET"][0] if edge.level == 0 else DATUM["W_LEVEL_OFFSET"][1]
        w_off_num += w * e_water_lvl
        if edge.kind == "open-water":
            water_w += w
    water_off = w_off_num / sum_w

    h = DATUM["H_BANK"]
    levee_mask = 0.0
    channel_mask = 0.0
    open_water_mask = 0.0

    if st.has_open_water:
        raw = water_w / sum_w
        basin = _quintic_step(0.18, 0.82, raw)
        shoal = 4.0 * basin * (1.0 - basin)
        h = DATUM["H_BANK"] * (1.0 - basin) + DATUM["H_OPEN"] * basin - 0.12 * shoal
        open_water_mask = basin

    if st.has_channel:
        best_h = h
        best_ch_mask = 0.0

        def eval_curve(ax, az, cx, cz, bx, bz, lvl_a, lvl_b, end_bed_override):
            nonlocal best_h, best_ch_mask
            dist, t = _dist_quad_bezier(lx, lz, ax, az, cx, cz, bx, bz)
            lvl = lvl_a * (1.0 - t) + lvl_b * t
            floor_w = DATUM["CH_FLOOR_W_L0"] * (1.0 - lvl) + DATUM["CH_FLOOR_W_L1"] * lvl
            half_w = DATUM["CH_HALF_W_L0"] * (1.0 - lvl) + DATUM["CH_HALF_W_L1"] * lvl
            start_bed = DATUM["H_BED_L0"] * (1.0 - lvl_a) + DATUM["H_BED_L1"] * lvl_a
            end_bed = end_bed_override if end_bed_override is not None else (
                DATUM["H_BED_L0"] * (1.0 - lvl_b) + DATUM["H_BED_L1"] * lvl_b
            )
            bed = start_bed * (1.0 - t) + end_bed * t
            s = _quintic_step(floor_w, half_w, dist)
            ch_h = bed + (DATUM["H_BANK"] - bed) * s
            ch_m = 1.0 - s
            if ch_h < best_h:
                best_h = ch_h
            if ch_m > best_ch_mask:
                best_ch_mask = ch_m

        if st.in_dirs and st.out_dir != -1:
            obx = DIR_VECS[st.out_dir][0] * HEX_APOTHEM
            obz = DIR_VECS[st.out_dir][1] * HEX_APOTHEM
            for in_d in st.in_dirs:
                iax = DIR_VECS[in_d][0] * HEX_APOTHEM
                iaz = DIR_VECS[in_d][1] * HEX_APOTHEM
                eval_curve(iax, iaz, 0.0, 0.0, obx, obz, st.edges[in_d].level, st.out_level, None)
        elif st.in_dirs and st.is_sink:
            wx = sum(DIR_VECS[d][0] for d in st.water_dirs)
            wz = sum(DIR_VECS[d][1] for d in st.water_dirs)
            wl = math.hypot(wx, wz) or 1.0
            bx = (wx / wl) * HEX_APOTHEM
            bz = (wz / wl) * HEX_APOTHEM
            for in_d in st.in_dirs:
                iax = DIR_VECS[in_d][0] * HEX_APOTHEM
                iaz = DIR_VECS[in_d][1] * HEX_APOTHEM
                eval_curve(iax, iaz, 0.0, 0.0, bx, bz, st.edges[in_d].level, 0, DATUM["H_OPEN"])
        elif st.out_dir != -1 and not st.in_dirs:
            obx = DIR_VECS[st.out_dir][0] * HEX_APOTHEM
            obz = DIR_VECS[st.out_dir][1] * HEX_APOTHEM
            dist, t = _dist_segment(lx, lz, 0.0, 0.0, obx, obz)
            lvl = st.out_level
            taper = 0.45 + 0.55 * _quintic_step(0.0, 0.65, t)
            floor_w = (DATUM["CH_FLOOR_W_L0"] * (1.0 - lvl) + DATUM["CH_FLOOR_W_L1"] * lvl) * taper
            half_w = (DATUM["CH_HALF_W_L0"] * (1.0 - lvl) + DATUM["CH_HALF_W_L1"] * lvl) * taper
            bed = (DATUM["H_BED_L0"] * (1.0 - lvl) + DATUM["H_BED_L1"] * lvl) * (0.55 + 0.45 * taper)
            s = _quintic_step(floor_w, half_w, dist)
            ch_h = bed + (DATUM["H_BANK"] - bed) * s
            if ch_h < best_h:
                best_h = ch_h
            best_ch_mask = max(best_ch_mask, 1.0 - s)

        h = best_h
        channel_mask = best_ch_mask

    if st.has_levee:
        best_lv_h = h
        best_lv_mask = 0.0

        def eval_levee(ax, az, cx, cz, bx, bz, end_taper):
            nonlocal best_lv_h, best_lv_mask
            dist, t = _dist_quad_bezier(lx, lz, ax, az, cx, cz, bx, bz)
            s = 1.0 - _quintic_step(DATUM["LV_CROWN_W"], DATUM["LV_HALF_W"], dist)
            env = _quintic_step(0.0, 0.45, 1.0 - t) if end_taper else 1.0
            m = s * env
            lv_h = DATUM["H_BANK"] + (DATUM["H_LEVEE_CREST"] - DATUM["H_BANK"]) * m
            if m > 1e-6 and lv_h > best_lv_h:
                best_lv_h = lv_h
            if m > best_lv_mask:
                best_lv_mask = m

        if len(st.levee_dirs) >= 2:
            d0, d1 = st.levee_dirs[0], st.levee_dirs[1]
            eval_levee(
                DIR_VECS[d0][0] * HEX_APOTHEM, DIR_VECS[d0][1] * HEX_APOTHEM,
                0.0, 0.0,
                DIR_VECS[d1][0] * HEX_APOTHEM, DIR_VECS[d1][1] * HEX_APOTHEM,
                False,
            )
        elif len(st.levee_dirs) == 1:
            d0 = st.levee_dirs[0]
            ex = DIR_VECS[d0][0] * HEX_APOTHEM
            ez = DIR_VECS[d0][1] * HEX_APOTHEM
            if st.has_channel:
                eval_levee(ex, ez, ex * 0.62, ez * 0.62, ex * 0.35, ez * 0.35, True)
            else:
                eval_levee(ex, ez, ex * 0.30, ez * 0.30, -ex * 0.25, -ez * 0.25, True)

        h = max(h, best_lv_h)
        levee_mask = best_lv_mask

    return (h, water_off, levee_mask, max(channel_mask, open_water_mask))


def _js_round(x: float) -> int:
    """JS Math.round semantics (round half toward +infinity)."""
    return int(math.floor(x + 0.5))


def world_to_hex_cell(x: float, z: float) -> tuple[int, float, float, float]:
    row_approx = _js_round((z + ORIGIN_Z) / (HEX_SPACING * (SQRT3 * 0.5)))
    best_idx = -1
    best_d2 = 1e18
    best_lx = 0.0
    best_lz = 0.0
    r0 = max(0, row_approx - 1)
    r1 = min(ROWS - 1, row_approx + 1)
    for r in range(r0, r1 + 1):
        col_approx = _js_round((x + ORIGIN_X) / HEX_SPACING - 0.5 * (r & 1))
        c0 = max(0, col_approx - 1)
        c1 = min(COLS - 1, col_approx + 1)
        for c in range(c0, c1 + 1):
            cx, cz = hex_center(c, r)
            dx = x - cx
            dz = z - cz
            d2 = dx * dx + dz * dz
            if d2 < best_d2:
                best_d2 = d2
                best_idx = r * COLS + c
                best_lx = dx
                best_lz = dz
    return (best_idx, best_lx, best_lz, math.sqrt(best_d2))


def encode_textures(result: dict) -> dict:
    field_tex = array.array("f", [0.0] * (FIELD_W * FIELD_H * 4))
    cell_tex = array.array("f", [0.0] * (NUM_CELLS * 4))

    conflict_map: dict[int, int] = {}
    if not result["ok"] and result["failure"]:
        for cn in result["failure"]["conflictingNeighbors"]:
            conflict_map[cn["index"]] = conflict_map.get(cn["index"], 0) | (1 << cn["dirFromNeighbor"])

    cell_states = result["cellStates"]
    for idx in range(NUM_CELLS):
        sid = cell_states[idx]
        kind_bits = 0
        level_bits = 0
        status = -3.0
        meta = 0.0
        if sid >= 0:
            st = STATES[sid]
            kind_bits = st.edge_kind_bits
            level_bits = st.edge_level_bits
            if st.is_sink:
                status = 2.0
            elif st.has_channel:
                status = 1.0
            elif st.has_levee:
                status = 3.0
            else:
                status = 0.0
            meta = float(max(0, result["verification"]["drainageDist"][idx])) if result["verification"] else 0.0

        if not result["ok"] and result["failure"]:
            if idx == result["failure"]["failingCell"]["index"]:
                status = -1.0
                fail_dirs = 0
                for cn in result["failure"]["conflictingNeighbors"]:
                    fail_dirs |= 1 << cn["dirFromFail"]
                meta = float(fail_dirs)
            elif idx in conflict_map:
                status = -2.0
                meta = float(conflict_map[idx])

        o = idx * 4
        cell_tex[o] = float(kind_bits)
        cell_tex[o + 1] = float(level_bits)
        cell_tex[o + 2] = status
        cell_tex[o + 3] = meta

    is_dry = bytearray(FIELD_W * FIELD_H)
    for py in range(FIELD_H):
        v = (py + 0.5) / FIELD_H
        wz = WORLD_MIN_Z + v * (WORLD_MAX_Z - WORLD_MIN_Z)
        for px in range(FIELD_W):
            u = (px + 0.5) / FIELD_W
            wx = WORLD_MIN_X + u * (WORLD_MAX_X - WORLD_MIN_X)
            idx, lx, lz, dist_c = world_to_hex_cell(wx, wz)

            in_hex = dist_c <= HEX_RADIUS * 1.03
            if idx >= 0 and in_hex and cell_states[idx] >= 0:
                h, w_off, lv_mask, wet_mask = eval_cell_analytic(STATES[cell_states[idx]], lx, lz)
            elif wz < -ORIGIN_Z - HEX_APOTHEM * 0.4:
                h, w_off, lv_mask, wet_mask = (DATUM["H_OPEN"], DATUM["W_LEVEL_OFFSET"][0], 0.0, 1.0)
            else:
                h, w_off, lv_mask, wet_mask = (DATUM["H_BANK"], DATUM["W_LEVEL_OFFSET"][1], 0.0, 0.0)

            p_idx = py * FIELD_W + px
            o = p_idx * 4
            field_tex[o] = h
            field_tex[o + 1] = w_off
            field_tex[o + 2] = 0.0
            field_tex[o + 3] = lv_mask if lv_mask > 0.01 else -wet_mask
            is_dry[p_idx] = 1 if h > (DATUM["TEST_TIDE"] + w_off) else 0

    inf = 1e6
    dist_tex = [inf] * (FIELD_W * FIELD_H)
    for y in range(FIELD_H):
        row_off = y * FIELD_W
        for x in range(FIELD_W):
            i = row_off + x
            h0 = field_tex[i * 4] - (DATUM["TEST_TIDE"] + field_tex[i * 4 + 1])
            d0 = is_dry[i]
            min_frac = inf
            for ni in (
                i - 1 if x > 0 else -1,
                i + 1 if x + 1 < FIELD_W else -1,
                i - FIELD_W if y > 0 else -1,
                i + FIELD_W if y + 1 < FIELD_H else -1,
            ):
                if ni >= 0 and is_dry[ni] != d0:
                    h1 = field_tex[ni * 4] - (DATUM["TEST_TIDE"] + field_tex[ni * 4 + 1])
                    denom = abs(h0 - h1)
                    frac = abs(h0) / denom if denom > 1e-5 else 0.5
                    if frac < min_frac:
                        min_frac = frac
            if min_frac < inf:
                dist_tex[i] = min_frac

    diag = 1.41421356
    for y in range(FIELD_H):
        row_off = y * FIELD_W
        for x in range(FIELD_W):
            i = row_off + x
            d = dist_tex[i]
            if x > 0 and dist_tex[i - 1] + 1.0 < d:
                d = dist_tex[i - 1] + 1.0
            if y > 0 and dist_tex[i - FIELD_W] + 1.0 < d:
                d = dist_tex[i - FIELD_W] + 1.0
            if x > 0 and y > 0 and dist_tex[i - FIELD_W - 1] + diag < d:
                d = dist_tex[i - FIELD_W - 1] + diag
            if x + 1 < FIELD_W and y > 0 and dist_tex[i - FIELD_W + 1] + diag < d:
                d = dist_tex[i - FIELD_W + 1] + diag
            dist_tex[i] = d

    for y in range(FIELD_H - 1, -1, -1):
        row_off = y * FIELD_W
        for x in range(FIELD_W - 1, -1, -1):
            i = row_off + x
            d = dist_tex[i]
            if x + 1 < FIELD_W and dist_tex[i + 1] + 1.0 < d:
                d = dist_tex[i + 1] + 1.0
            if y + 1 < FIELD_H and dist_tex[i + FIELD_W] + 1.0 < d:
                d = dist_tex[i + FIELD_W] + 1.0
            if x + 1 < FIELD_W and y + 1 < FIELD_H and dist_tex[i + FIELD_W + 1] + diag < d:
                d = dist_tex[i + FIELD_W + 1] + diag
            if x > 0 and y + 1 < FIELD_H and dist_tex[i + FIELD_W - 1] + diag < d:
                d = dist_tex[i + FIELD_W - 1] + diag
            dist_tex[i] = d

    metres_per_texel = (WORLD_MAX_X - WORLD_MIN_X) / FIELD_W
    signed_raw = [0.0] * (FIELD_W * FIELD_H)
    for i in range(FIELD_W * FIELD_H):
        dist_m = dist_tex[i] * metres_per_texel
        signed_m = -dist_m if is_dry[i] else dist_m
        signed_raw[i] = max(-12.0, min(12.0, signed_m))

    for y in range(FIELD_H):
        ym = max(0, y - 1) * FIELD_W
        y0 = y * FIELD_W
        yp = min(FIELD_H - 1, y + 1) * FIELD_W
        for x in range(FIELD_W):
            xm = max(0, x - 1)
            xp = min(FIELD_W - 1, x + 1)
            s = (
                signed_raw[ym + xm] + 2.0 * signed_raw[ym + x] + signed_raw[ym + xp]
                + 2.0 * signed_raw[y0 + xm] + 4.0 * signed_raw[y0 + x] + 2.0 * signed_raw[y0 + xp]
                + signed_raw[yp + xm] + 2.0 * signed_raw[yp + x] + signed_raw[yp + xp]
            )
            field_tex[(y0 + x) * 4 + 2] = s * 0.0625

    min_levee = 999.0
    for idx in range(NUM_CELLS):
        sid = cell_states[idx]
        if sid < 0:
            continue
        st = STATES[sid]
        if not st.has_levee:
            continue
        for d in st.levee_dirs:
            ev = eval_cell_analytic(st, DIR_VECS[d][0] * HEX_APOTHEM * 0.75, DIR_VECS[d][1] * HEX_APOTHEM * 0.75)
            if ev[0] < min_levee:
                min_levee = ev[0]

    return {
        "fieldWidth": FIELD_W,
        "fieldHeight": FIELD_H,
        "fieldTex": field_tex,
        "cellWidth": COLS,
        "cellHeight": ROWS,
        "cellTex": cell_tex,
        "minLeveeCrest": min_levee if min_levee < 900.0 else None,
    }


def solve_salt_marsh(seed: int, max_backtracks: int = 96, include_textures: bool = True, max_attempts: int = 4) -> dict:
    rng = Mulberry32((_imul(seed, 2654435761) + 0x9E3779B9) & 0xFFFFFFFF)
    domains = [FULL_MASK] * NUM_CELLS
    init_queue: list[int] = []

    for r in range(ROWS):
        for c in range(COLS):
            idx = r * COLS + c
            restricted = False
            for d in range(6):
                if hex_neighbor(c, r, d) >= 0:
                    continue
                expect_open = r == 0 and (d in (4, 5) or (c == 0 and d == 3) or (c == COLS - 1 and d == 0))
                want_key = E_W0.key if expect_open else E_M1.key
                domains[idx], ch = _restrict(domains[idx], lambda st, dd=d, wk=want_key: st.edges[dd].key == wk)
                restricted = restricted or ch
            if r >= 3:
                domains[idx], ch = _restrict(domains[idx], lambda st: not st.has_open_water)
                restricted = restricted or ch
            if r == 0 or r == ROWS - 1 or c == 0 or c == COLS - 1:
                domains[idx], ch = _restrict(domains[idx], lambda st: not st.has_levee)
                restricted = restricted or ch
            if restricted:
                init_queue.append(idx)

    mouth_col = rng.rand_int(2, COLS - 3)
    head_col_a = rng.rand_int(1, 3)
    head_col_b = rng.rand_int(5, COLS - 2)
    levee_col = rng.rand_int(2, COLS - 4)
    levee_row = rng.rand_int(3, 4)
    if levee_row == 2 and abs(levee_col - mouth_col) <= 1:
        levee_col = COLS - 4 if mouth_col <= 4 else 2

    mouth_idx = 1 * COLS + mouth_col
    domains[mouth_idx], _ = _restrict(domains[mouth_idx], lambda st: st.category == "estuary-mouth")
    init_queue.append(mouth_idx)

    head_row = ROWS - 2
    head_idx_a = head_row * COLS + head_col_a
    head_idx_b = head_row * COLS + head_col_b
    designated_headwaters = [head_idx_a, head_idx_b]
    domains[head_idx_a], _ = _restrict(domains[head_idx_a], lambda st: st.category == "channel-head" and st.out_level == 1)
    domains[head_idx_b], _ = _restrict(domains[head_idx_b], lambda st: st.category == "channel-head" and st.out_level == 1)
    init_queue.extend([head_idx_a, head_idx_b])

    lv_idx_a = levee_row * COLS + levee_col
    lv_idx_b = levee_row * COLS + (levee_col + 1)
    domains[lv_idx_a], _ = _restrict(domains[lv_idx_a], lambda st: st.edges[0].key == E_V2.key)
    domains[lv_idx_b], _ = _restrict(domains[lv_idx_b], lambda st: st.edges[3].key == E_V2.key)
    init_queue.extend([lv_idx_a, lv_idx_b])

    squeeze_roll = rng.next()
    if squeeze_roll < 0.012:
        squeeze_idx = 2 * COLS + mouth_col
        west_nbr = hex_neighbor(mouth_col, 2, 3)
        east_nbr = hex_neighbor(mouth_col, 2, 0)
        north_nbr = hex_neighbor(mouth_col, 2, 2)
        south_nbr = hex_neighbor(mouth_col, 2, 5)
        if south_nbr >= 0:
            domains[south_nbr], _ = _restrict(
                domains[south_nbr], lambda st: st.proto_name == "estuary_mouth_wide" and st.edges[2].key == E_I0.key
            )
            init_queue.append(south_nbr)
        if west_nbr >= 0:
            domains[west_nbr], _ = _restrict(
                domains[west_nbr], lambda st: st.proto_name == "levee_end" and st.edges[0].key == E_V2.key
            )
            init_queue.append(west_nbr)
        if east_nbr >= 0:
            domains[east_nbr], _ = _restrict(
                domains[east_nbr], lambda st: st.proto_name == "levee_end" and st.edges[3].key == E_V2.key
            )
            init_queue.append(east_nbr)
        if north_nbr >= 0:
            domains[north_nbr], _ = _restrict(
                domains[north_nbr], lambda st: st.proto_name == "creek_head_L1" and st.edges[5].key == E_O1.key
            )
            init_queue.append(north_nbr)
        init_queue.append(squeeze_idx)

    ok, fail_idx, cause = _propagate(domains, init_queue)
    if not ok:
        partial_states = [(d.bit_length() - 1) if _bit_count(d) == 1 else -1 for d in domains]
        failure = _build_failure_report(seed, fail_idx, domains, cause)
        res = {
            "ok": False,
            "seed": seed,
            "cols": COLS,
            "rows": ROWS,
            "backtracks": 0,
            "steps": 0,
            "designatedHeadwaters": designated_headwaters,
            "cellStates": partial_states,
            "cells": [
                {
                    "index": i,
                    "col": i % COLS,
                    "row": i // COLS,
                    "stateId": sid,
                    "stateName": STATES[sid].proto_name if sid >= 0 else None,
                    "rotation": STATES[sid].rotation if sid >= 0 else -1,
                    "edges": [e.key for e in STATES[sid].edges] if sid >= 0 else None,
                }
                for i, sid in enumerate(partial_states)
            ],
            "verification": None,
            "failure": failure,
        }
        if include_textures:
            res["textures"] = encode_textures(res)
        return res

    base_domains = list(domains)
    backtracks = 0
    steps = 0
    last_fail = None
    cur_domains = base_domains
    solved = False
    per_attempt_backtracks = max(16, max_backtracks // max_attempts)

    for _ in range(max_attempts):
        if solved:
            break
        cur_domains = list(base_domains)
        stack: list[tuple[list[int], int]] = []
        attempt_backtracks = 0
        attempt_failed = False

        while True:
            best_cell = -1
            best_entropy = 1e9
            for c in range(NUM_CELLS):
                dom = cur_domains[c]
                cnt = _bit_count(dom)
                if cnt <= 1:
                    continue
                sum_w = 0.0
                sum_w_log_w = 0.0
                for s in _bit_iter(dom):
                    w = STATES[s].weight
                    sum_w += w
                    sum_w_log_w += w * math.log(w)
                entropy = math.log(sum_w) - sum_w_log_w / sum_w + rng.next() * 1e-4
                if entropy < best_entropy:
                    best_entropy = entropy
                    best_cell = c

            if best_cell == -1:
                solved = True
                break

            candidates = list(_bit_iter(cur_domains[best_cell]))
            total_w = sum(STATES[s].weight for s in candidates)
            pick = rng.next() * total_w
            chosen = candidates[-1]
            for s in candidates:
                pick -= STATES[s].weight
                if pick <= 0.0:
                    chosen = s
                    break

            if len(candidates) > 1 and attempt_backtracks < per_attempt_backtracks:
                alt = list(cur_domains)
                alt[best_cell] &= ~(1 << chosen)
                stack.append((alt, best_cell))

            cur_domains[best_cell] = 1 << chosen
            steps += 1

            ok, fail_idx, cause = _propagate(cur_domains, [best_cell])
            if not ok:
                last_fail = (fail_idx, cause, list(cur_domains))
                recovered = False
                while stack and attempt_backtracks < per_attempt_backtracks:
                    saved_dom, saved_cell = stack.pop()
                    attempt_backtracks += 1
                    backtracks += 1
                    cur_domains = saved_dom
                    ok2, f2, c2 = _propagate(cur_domains, [saved_cell])
                    if ok2:
                        recovered = True
                        break
                    last_fail = (f2, c2, list(cur_domains))
                if not recovered:
                    attempt_failed = True
                    break
        if attempt_failed:
            continue

    if not solved:
        f_idx, f_cause, f_doms = last_fail
        partial_states = [(d.bit_length() - 1) if _bit_count(d) == 1 else -1 for d in f_doms]
        failure = _build_failure_report(seed, f_idx, f_doms, f_cause)
        res = {
            "ok": False,
            "seed": seed,
            "cols": COLS,
            "rows": ROWS,
            "backtracks": backtracks,
            "steps": steps,
            "designatedHeadwaters": designated_headwaters,
            "cellStates": partial_states,
            "cells": [
                {
                    "index": i,
                    "col": i % COLS,
                    "row": i // COLS,
                    "stateId": sid,
                    "stateName": STATES[sid].proto_name if sid >= 0 else None,
                    "rotation": STATES[sid].rotation if sid >= 0 else -1,
                    "edges": [e.key for e in STATES[sid].edges] if sid >= 0 else None,
                }
                for i, sid in enumerate(partial_states)
            ],
            "verification": None,
            "failure": failure,
        }
        if include_textures:
            res["textures"] = encode_textures(res)
        return res

    cell_states = [d.bit_length() - 1 for d in cur_domains]
    verification = verify_solved_grid(cell_states, designated_headwaters)
    res = {
        "ok": verification["ok"],
        "seed": seed,
        "cols": COLS,
        "rows": ROWS,
        "backtracks": backtracks,
        "steps": steps,
        "designatedHeadwaters": designated_headwaters,
        "cellStates": cell_states,
        "cells": [
            {
                "index": i,
                "col": i % COLS,
                "row": i // COLS,
                "stateId": sid,
                "stateName": STATES[sid].proto_name,
                "category": STATES[sid].category,
                "rotation": STATES[sid].rotation,
                "hasChannel": STATES[sid].has_channel,
                "hasLevee": STATES[sid].has_levee,
                "isSink": STATES[sid].is_sink,
                "drainageDist": verification["drainageDist"][i],
                "edges": [
                    {"kind": e.kind, "flowDir": e.flow_dir, "level": e.level, "key": e.key}
                    for e in STATES[sid].edges
                ],
            }
            for i, sid in enumerate(cell_states)
        ],
        "verification": verification,
        "failure": None,
    }
    if include_textures:
        res["textures"] = encode_textures(res)
    return res
