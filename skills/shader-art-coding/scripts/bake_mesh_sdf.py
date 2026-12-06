#!/usr/bin/env python3
"""Procedural closed triangle meshes, BVH-accelerated 3D SDF baking, and independent inside/outside checks.

Generates watertight outward-oriented triangle meshes in code (closed torus, hollow thin-walled seed capsule,
and sub-voxel thin-wall fixtures), bakes 3D signed distance fields with world-space AABB bounds and voxel
spacing using a triangle BVH + hierarchical box-vs-BVH pruning + angle-weighted pseudonormals, and
independently cross-checks signs with 3-axis ray parity and the generalized winding number (van Oosterom &
Strackee solid angle).

Original MIT implementation. Techniques informed by:
  - Garrett Johnson, three-mesh-bvh (GenerateSDFMaterial.js, RayMarchSDFMaterial.js)
  - Baerentzen & Aanaes (2005), signed distance computation using angle-weighted pseudonormals
  - Jacobson et al. (2013) / van Oosterom & Strackee (1983), generalized winding number
  - Ericson (2004), Voronoi-region closest point on a triangle
"""

from __future__ import annotations

import math
import time
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from typing import Literal

import numpy as np


# -------------------------------------------------------------------------------------- procedural meshes


def verify_closed_oriented_mesh(verts: np.ndarray, faces: np.ndarray) -> dict[str, float | int | bool]:
    """Verify watertightness (every directed edge has an exact reverse), consistent orientation, and volume > 0."""
    v = np.asarray(verts, dtype=np.float64)
    f = np.asarray(faces, dtype=np.int64)
    edges = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]], axis=0)
    n_verts = len(v)
    fwd = edges[:, 0] * n_verts + edges[:, 1]
    rev = edges[:, 1] * n_verts + edges[:, 0]
    fwd_sorted = np.sort(fwd)
    rev_sorted = np.sort(rev)
    unique_fwd = len(np.unique(fwd_sorted)) == len(fwd_sorted)
    matched = bool(np.array_equal(fwd_sorted, rev_sorted))

    v0 = v[f[:, 0]]
    v1 = v[f[:, 1]]
    v2 = v[f[:, 2]]
    signed_volume = float(np.sum(np.einsum("ij,ij->i", v0, np.cross(v1, v2))) / 6.0)
    euler = int(n_verts - (len(edges) // 2) + len(f))
    return {
        "watertight": bool(unique_fwd and matched),
        "outward_oriented": bool(signed_volume > 0.0),
        "signed_volume": signed_volume,
        "vertices": int(n_verts),
        "triangles": int(len(f)),
        "euler": euler,
    }


def generate_torus_mesh(
    major_r: float = 0.58,
    minor_r: float = 0.22,
    n_major: int = 72,
    n_minor: int = 36,
) -> tuple[np.ndarray, np.ndarray]:
    """Generate a closed outward-oriented torus mesh in the XZ plane matching sdTorus(p, vec2(major_r, minor_r))."""
    u = np.linspace(0.0, 2.0 * math.pi, n_major, endpoint=False)
    v = np.linspace(0.0, 2.0 * math.pi, n_minor, endpoint=False)
    uu, vv = np.meshgrid(u, v, indexing="ij")
    rr = major_r + minor_r * np.cos(vv)
    x = rr * np.cos(uu)
    y = minor_r * np.sin(vv)
    z = rr * np.sin(uu)
    verts = np.stack([x, y, z], axis=-1).reshape(-1, 3).astype(np.float64)

    ii, jj = np.meshgrid(np.arange(n_major), np.arange(n_minor), indexing="ij")
    i1 = (ii + 1) % n_major
    j1 = (jj + 1) % n_minor
    v00 = (ii * n_minor + jj).ravel()
    v01 = (ii * n_minor + j1).ravel()
    v11 = (i1 * n_minor + j1).ravel()
    v10 = (i1 * n_minor + jj).ravel()
    t1 = np.stack([v00, v01, v11], axis=-1)
    t2 = np.stack([v00, v11, v10], axis=-1)
    faces = np.concatenate([t1, t2], axis=0).astype(np.int32)
    return verts, faces


def analytic_torus_sdf(pts: np.ndarray, major_r: float = 0.58, minor_r: float = 0.22) -> np.ndarray:
    """Exact analytic sdTorus in the XZ plane."""
    p = np.asarray(pts, dtype=np.float64)
    qx = np.hypot(p[..., 0], p[..., 2]) - major_r
    qy = p[..., 1]
    return np.hypot(qx, qy) - minor_r


def generate_hollow_capsule_mesh(
    half_h: float = 0.24,
    mid_r: float = 0.40,
    cut_y: float = 0.20,
    wall_thickness: float = 0.072,
    n_phi: int = 72,
    n_arc: int = 16,
    n_side: int = 12,
    n_rim: int = 12,
) -> tuple[np.ndarray, np.ndarray]:
    """Generate a closed genus-0 hollow seed-capsule cup mesh with exact wall thickness = wall_thickness.

    The revolved meridian sweeps from the outer bottom pole along the outer hemisphere and wall, over a
    semicircular lip of radius t = wall_thickness / 2 centered at (mid_r, cut_y), and back down the inner
    cavity wall to the inner bottom pole. Matches analytic_hollow_capsule_sdf().
    """
    t = 0.5 * wall_thickness
    if t <= 0.0 or t >= mid_r:
        raise ValueError(f"wall_thickness ({wall_thickness}) must lie in (0, 2 * mid_r)")
    if cut_y < -half_h:
        raise ValueError("cut_y must be >= -half_h")

    r_out = mid_r + t
    r_in = mid_r - t
    rings_r: list[float] = []
    rings_y: list[float] = []

    for k in range(1, n_arc + 1):
        th = 0.5 * math.pi * k / n_arc
        rings_r.append(r_out * math.sin(th))
        rings_y.append(-half_h - r_out * math.cos(th))

    if cut_y > -half_h:
        for k in range(1, n_side + 1):
            s = k / n_side
            rings_r.append(r_out)
            rings_y.append(-half_h + (cut_y + half_h) * s)

    for k in range(1, n_rim + 1):
        th = math.pi * k / n_rim
        rings_r.append(mid_r + t * math.cos(th))
        rings_y.append(cut_y + t * math.sin(th))

    if cut_y > -half_h:
        for k in range(1, n_side + 1):
            s = k / n_side
            rings_r.append(r_in)
            rings_y.append(cut_y - (cut_y + half_h) * s)

    for k in range(1, n_arc):
        th = 0.5 * math.pi * (1.0 - k / n_arc)
        rings_r.append(r_in * math.sin(th))
        rings_y.append(-half_h - r_in * math.cos(th))

    n_rings = len(rings_r)
    phi = np.linspace(0.0, 2.0 * math.pi, n_phi, endpoint=False)
    cos_p = np.cos(phi)
    sin_p = np.sin(phi)

    verts_list = [np.array([[0.0, -half_h - r_out, 0.0]], dtype=np.float64)]
    for r_val, y_val in zip(rings_r, rings_y):
        ring = np.stack([r_val * cos_p, np.full(n_phi, y_val), r_val * sin_p], axis=-1)
        verts_list.append(ring)
    verts_list.append(np.array([[0.0, -half_h - r_in, 0.0]], dtype=np.float64))
    verts = np.concatenate(verts_list, axis=0)

    faces_list = []
    j = np.arange(n_phi)
    j1 = (j + 1) % n_phi

    r0 = 1 + j
    r0_n = 1 + j1
    faces_list.append(np.stack([np.zeros(n_phi, dtype=np.int32), r0, r0_n], axis=-1))

    for k in range(n_rings - 1):
        a0 = 1 + k * n_phi + j
        a1 = 1 + k * n_phi + j1
        b0 = 1 + (k + 1) * n_phi + j
        b1 = 1 + (k + 1) * n_phi + j1
        faces_list.append(np.stack([a0, b0, b1], axis=-1))
        faces_list.append(np.stack([a0, b1, a1], axis=-1))

    last_base = 1 + (n_rings - 1) * n_phi
    inner_pole = len(verts) - 1
    rl = last_base + j
    rl_n = last_base + j1
    faces_list.append(np.stack([rl, np.full(n_phi, inner_pole, dtype=np.int32), rl_n], axis=-1))

    faces = np.concatenate(faces_list, axis=0).astype(np.int32)
    return verts, faces


def analytic_hollow_capsule_sdf(
    pts: np.ndarray,
    half_h: float = 0.24,
    mid_r: float = 0.40,
    cut_y: float = 0.20,
    wall_thickness: float = 0.072,
) -> np.ndarray:
    """Exact analytic 3D SDF of the open-mouthed hollow seed capsule matching generate_hollow_capsule_mesh()."""
    p = np.asarray(pts, dtype=np.float64)
    qx = np.hypot(p[..., 0], p[..., 2])
    qy = p[..., 1]

    d_rim = np.hypot(qx - mid_r, qy - cut_y)
    d_side = np.abs(qx - mid_r)
    d_bot = np.abs(np.hypot(qx, qy + half_h) - mid_r)

    d_center = np.where(qy >= cut_y, d_rim, np.where(qy >= -half_h, d_side, d_bot))
    return d_center - 0.5 * wall_thickness


# -------------------------------------------------------------------------------------- BVH + pseudonormals


def _compute_pseudonormals(verts: np.ndarray, faces: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Precompute face normals, angle-weighted vertex pseudonormals, and edge pseudonormals."""
    v0 = verts[faces[:, 0]]
    v1 = verts[faces[:, 1]]
    v2 = verts[faces[:, 2]]
    e01 = v1 - v0
    e12 = v2 - v1
    e20 = v0 - v2

    raw_n = np.cross(e01, v2 - v0)
    n_len = np.linalg.norm(raw_n, axis=1, keepdims=True)
    face_n = raw_n / np.maximum(n_len, 1e-15)

    def _corner_angles(a: np.ndarray, b: np.ndarray) -> np.ndarray:
        na = a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-15)
        nb = b / np.maximum(np.linalg.norm(b, axis=1, keepdims=True), 1e-15)
        return np.arccos(np.clip(np.einsum("ij,ij->i", na, nb), -1.0, 1.0))

    ang0 = _corner_angles(e01, -e20)
    ang1 = _corner_angles(e12, -e01)
    ang2 = _corner_angles(e20, -e12)

    vert_n = np.zeros_like(verts)
    np.add.at(vert_n, faces[:, 0], face_n * ang0[:, None])
    np.add.at(vert_n, faces[:, 1], face_n * ang1[:, None])
    np.add.at(vert_n, faces[:, 2], face_n * ang2[:, None])
    vert_n /= np.maximum(np.linalg.norm(vert_n, axis=1, keepdims=True), 1e-15)

    n_verts = len(verts)
    edge_map: dict[int, int] = {}
    f_pairs = [(0, 1), (1, 2), (2, 0)]
    for ia, ib in f_pairs:
        keys = faces[:, ia].astype(np.int64) * n_verts + faces[:, ib].astype(np.int64)
        for fi, key in enumerate(keys):
            edge_map[int(key)] = fi

    edge_n = np.empty((len(faces), 3, 3), dtype=np.float64)
    for e_idx, (ia, ib) in enumerate(f_pairs):
        rev_keys = faces[:, ib].astype(np.int64) * n_verts + faces[:, ia].astype(np.int64)
        opp = np.fromiter((edge_map.get(int(k), -1) for k in rev_keys), dtype=np.int64, count=len(faces))
        valid = opp >= 0
        en = face_n.copy()
        en[valid] = face_n[valid] + face_n[opp[valid]]
        en /= np.maximum(np.linalg.norm(en, axis=1, keepdims=True), 1e-15)
        edge_n[:, e_idx, :] = en

    return face_n.astype(np.float32), vert_n.astype(np.float32), edge_n.astype(np.float32)


def _closest_point_pairs_f32(
    pts: np.ndarray,
    a: np.ndarray,
    b: np.ndarray,
    c: np.ndarray,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Vectorized float32 Voronoi-region closest point for N aligned (point, triangle) pairs."""
    ab = b - a
    ac = c - a
    bc = c - b
    ap = pts - a
    bp = pts - b
    cp = pts - c

    d1 = (ab * ap).sum(axis=1)
    d2 = (ac * ap).sum(axis=1)
    d3 = (ab * bp).sum(axis=1)
    d4 = (ac * bp).sum(axis=1)
    d5 = (ab * cp).sum(axis=1)
    d6 = (ac * cp).sum(axis=1)

    vc = d1 * d4 - d3 * d2
    vb = d5 * d2 - d1 * d6
    va = d3 * d6 - d5 * d4

    denom = np.maximum(va + vb + vc, np.float32(1e-12))
    v_face = vb / denom
    w_face = vc / denom
    closest = a + ab * v_face[:, None] + ac * w_face[:, None]
    feature = np.full(len(pts), 6, dtype=np.int8)

    m_bc = (va <= 0.0) & ((d4 - d3) >= 0.0) & ((d5 - d6) >= 0.0)
    if np.any(m_bc):
        t_bc = (d4[m_bc] - d3[m_bc]) / np.maximum((d4[m_bc] - d3[m_bc]) + (d5[m_bc] - d6[m_bc]), np.float32(1e-12))
        closest[m_bc] = b[m_bc] + bc[m_bc] * t_bc[:, None]
        feature[m_bc] = 4

    m_ac = (vb <= 0.0) & (d2 >= 0.0) & (d6 <= 0.0)
    if np.any(m_ac):
        t_ac = d2[m_ac] / np.maximum(d2[m_ac] - d6[m_ac], np.float32(1e-12))
        closest[m_ac] = a[m_ac] + ac[m_ac] * t_ac[:, None]
        feature[m_ac] = 5

    m_ab = (vc <= 0.0) & (d1 >= 0.0) & (d3 <= 0.0)
    if np.any(m_ab):
        t_ab = d1[m_ab] / np.maximum(d1[m_ab] - d3[m_ab], np.float32(1e-12))
        closest[m_ab] = a[m_ab] + ab[m_ab] * t_ab[:, None]
        feature[m_ab] = 3

    m_c = (d6 >= 0.0) & (d5 <= d6)
    if np.any(m_c):
        closest[m_c] = c[m_c]
        feature[m_c] = 2

    m_b = (d3 >= 0.0) & (d4 <= d3)
    if np.any(m_b):
        closest[m_b] = b[m_b]
        feature[m_b] = 1

    m_a = (d1 <= 0.0) & (d2 <= 0.0)
    if np.any(m_a):
        closest[m_a] = a[m_a]
        feature[m_a] = 0

    diff = pts - closest
    dist2 = (diff * diff).sum(axis=1)
    return dist2, closest, feature


class TriangleBVH:
    """Median-split AABB BVH with hierarchical box-vs-BVH pruning and BLAS centroid-sphere triangle filtering."""

    def __init__(self, verts: np.ndarray, faces: np.ndarray, leaf_size: int = 8):
        self.verts = np.asarray(verts, dtype=np.float64)
        self.faces = np.asarray(faces, dtype=np.int32)
        self.leaf_size = max(1, int(leaf_size))
        self.face_n, self.vert_n, self.edge_n = _compute_pseudonormals(self.verts, self.faces)

        v0 = self.verts[self.faces[:, 0]]
        v1 = self.verts[self.faces[:, 1]]
        v2 = self.verts[self.faces[:, 2]]
        tri_min = np.minimum(np.minimum(v0, v1), v2)
        tri_max = np.maximum(np.maximum(v0, v1), v2)
        tri_cen = (v0 + v1 + v2) / 3.0

        self.order = np.arange(len(self.faces), dtype=np.int32)
        self.node_min: list[np.ndarray] = []
        self.node_max: list[np.ndarray] = []
        self.node_rep: list[np.ndarray] = []
        self.node_left: list[int] = []
        self.node_right: list[int] = []
        self.node_start: list[int] = []
        self.node_count: list[int] = []

        self._build(0, len(self.faces), tri_min, tri_max, tri_cen)
        self.a = self.verts[self.faces[self.order, 0]].astype(np.float32)
        self.b = self.verts[self.faces[self.order, 1]].astype(np.float32)
        self.c = self.verts[self.faces[self.order, 2]].astype(np.float32)
        self.tri_cen_f64 = ((self.verts[self.faces[self.order, 0]] + self.verts[self.faces[self.order, 1]] + self.verts[self.faces[self.order, 2]]) / 3.0)
        self.tri_cen_norm2_f64 = (self.tri_cen_f64 * self.tri_cen_f64).sum(axis=1)
        r0 = np.linalg.norm(self.verts[self.faces[self.order, 0]] - self.tri_cen_f64, axis=1)
        r1 = np.linalg.norm(self.verts[self.faces[self.order, 1]] - self.tri_cen_f64, axis=1)
        r2 = np.linalg.norm(self.verts[self.faces[self.order, 2]] - self.tri_cen_f64, axis=1)
        self.tri_rad_f64 = np.maximum(np.maximum(r0, r1), r2)
        self.tri_min_ord = np.minimum(np.minimum(self.a, self.b), self.c)
        self.tri_max_ord = np.maximum(np.maximum(self.a, self.b), self.c)
        self.ord_faces = self.faces[self.order]
        self.ord_face_n = self.face_n[self.order]
        self.ord_edge_n = self.edge_n[self.order]

        self.bmin_arr = np.asarray(self.node_min, dtype=np.float32)
        self.bmax_arr = np.asarray(self.node_max, dtype=np.float32)
        self.rep_arr = np.asarray(self.node_rep, dtype=np.float32)
        self.left_arr = np.asarray(self.node_left, dtype=np.int32)
        self.right_arr = np.asarray(self.node_right, dtype=np.int32)
        self.start_arr = np.asarray(self.node_start, dtype=np.int32)
        self.count_arr = np.asarray(self.node_count, dtype=np.int32)

    def _build(self, start: int, end: int, tri_min: np.ndarray, tri_max: np.ndarray, tri_cen: np.ndarray) -> int:
        idx = len(self.node_min)
        sub = self.order[start:end]
        bmin = tri_min[sub].min(axis=0)
        bmax = tri_max[sub].max(axis=0)
        self.node_min.append(bmin)
        self.node_max.append(bmax)
        self.node_rep.append(tri_cen[sub[0]])
        self.node_left.append(-1)
        self.node_right.append(-1)
        self.node_start.append(start)
        self.node_count.append(end - start)

        count = end - start
        if count <= self.leaf_size:
            return idx

        cen = tri_cen[sub]
        ext = cen.max(axis=0) - cen.min(axis=0)
        axis = int(np.argmax(ext))
        if ext[axis] < 1e-12:
            return idx

        mid = count // 2
        part = np.argpartition(cen[:, axis], mid)
        self.order[start:end] = sub[part]

        left = self._build(start, start + mid, tri_min, tri_max, tri_cen)
        right = self._build(start + mid, end, tri_min, tri_max, tri_cen)
        self.node_left[idx] = left
        self.node_right[idx] = right
        self.node_count[idx] = 0
        return idx

    def _prune_and_expand(
        self,
        box_min: np.ndarray,
        box_max: np.ndarray,
        nodes: np.ndarray,
        expand_all_to_leaves: bool = False,
    ) -> tuple[np.ndarray, float]:
        box_diag2 = float(np.sum((box_max - box_min) ** 2))
        cur = nodes
        upper2 = float("inf")

        for _ in range(32):
            reps = self.rep_arr[cur]
            far_d = np.maximum(np.abs(reps - box_min), np.abs(box_max - reps))
            rep_upper2 = float(np.min((far_d * far_d).sum(axis=1)))
            if rep_upper2 < upper2:
                upper2 = rep_upper2

            nmin = self.bmin_arr[cur]
            nmax = self.bmax_arr[cur]
            gap = np.maximum(np.maximum(nmin - box_max, box_min - nmax), np.float32(0.0))
            min_d2 = (gap * gap).sum(axis=1)
            keep = min_d2 <= upper2 * 1.0001 + 1e-7
            cur = cur[keep]
            if len(cur) == 0:
                return cur, upper2

            is_internal = self.count_arr[cur] == 0
            if not np.any(is_internal):
                break
            if not expand_all_to_leaves:
                n_ext2 = ((self.bmax_arr[cur] - self.bmin_arr[cur]) ** 2).sum(axis=1)
                to_expand = is_internal & ((n_ext2 > box_diag2 * 0.5) | (len(cur) <= 16))
            else:
                to_expand = is_internal
            if not np.any(to_expand):
                break
            stay = cur[~to_expand]
            exp_nodes = cur[to_expand]
            cur = np.concatenate([stay, self.left_arr[exp_nodes], self.right_arr[exp_nodes]])

        return cur, upper2

    def eval_grid(
        self,
        xs: np.ndarray,
        ys: np.ndarray,
        zs: np.ndarray,
        leaf_brick: int = 8,
    ) -> tuple[np.ndarray, np.ndarray]:
        """Evaluate exact unsigned distance and angle-weighted pseudonormal sign on the entire (nx, ny, nz) grid."""
        nx, ny, nz = len(xs), len(ys), len(zs)
        xs32 = xs.astype(np.float32)
        ys32 = ys.astype(np.float32)
        zs32 = zs.astype(np.float32)
        unsigned = np.empty((nx, ny, nz), dtype=np.float32)
        sign_pseudo = np.empty((nx, ny, nz), dtype=np.float32)

        def _recurse(x0: int, x1: int, y0: int, y1: int, z0: int, z1: int, parent_nodes: np.ndarray) -> None:
            bmin = np.array([xs32[x0], ys32[y0], zs32[z0]], dtype=np.float32)
            bmax = np.array([xs32[x1 - 1], ys32[y1 - 1], zs32[z1 - 1]], dtype=np.float32)
            dx, dy, dz = x1 - x0, y1 - y0, z1 - z0
            is_leaf_box = max(dx, dy, dz) <= leaf_brick
            nodes, upper2 = self._prune_and_expand(bmin, bmax, parent_nodes, expand_all_to_leaves=is_leaf_box)

            if not is_leaf_box:
                if dx >= dy and dx >= dz:
                    xm = (x0 + x1) // 2
                    _recurse(x0, xm, y0, y1, z0, z1, nodes)
                    _recurse(xm, x1, y0, y1, z0, z1, nodes)
                elif dy >= dz:
                    ym = (y0 + y1) // 2
                    _recurse(x0, x1, y0, ym, z0, z1, nodes)
                    _recurse(x0, x1, ym, y1, z0, z1, nodes)
                else:
                    zm = (z0 + z1) // 2
                    _recurse(x0, x1, y0, y1, z0, zm, nodes)
                    _recurse(x0, x1, y0, y1, zm, z1, nodes)
                return

            starts = self.start_arr[nodes]
            counts = self.count_arr[nodes]
            cand_parts = [np.arange(int(s), int(s + c), dtype=np.int32) for s, c in zip(starts, counts) if c > 0]
            if cand_parts:
                cand = np.concatenate(cand_parts)
                gap = np.maximum(
                    np.maximum(self.tri_min_ord[cand] - bmax, bmin - self.tri_max_ord[cand]),
                    np.float32(0.0),
                )
                cand = cand[(gap * gap).sum(axis=1) <= upper2 * 1.0002 + 1e-6]
            else:
                cand = np.empty(0, dtype=np.int32)
            if len(cand) == 0:
                cand = np.arange(len(self.order), dtype=np.int32)

            gx, gy, gz = np.meshgrid(xs32[x0:x1], ys32[y0:y1], zs32[z0:z1], indexing="ij")
            pts = np.stack([gx.ravel(), gy.ravel(), gz.ravel()], axis=-1)
            pts64 = pts.astype(np.float64)

            # Float64 BLAS DGEMM squared distance to triangle centroids gives a rigorous per-point upper bound
            # d_ub[i] = min_k |p_i - cen_k|, pruning every triangle with |p_i - cen_k| > d_ub[i] + R_k.
            p_norm2 = (pts64 * pts64).sum(axis=1, keepdims=True)
            c_pts = self.tri_cen_f64[cand]
            c_norm2 = self.tri_cen_norm2_f64[cand][None, :]
            c_rad = self.tri_rad_f64[cand][None, :]
            with np.errstate(all="ignore"):
                cdist2 = np.maximum(p_norm2 + c_norm2 - 2.0 * (pts64 @ c_pts.T), 0.0)
            cdist = np.sqrt(cdist2)
            d_ub = cdist.min(axis=1, keepdims=True)
            keep_mask = cdist <= (d_ub + c_rad + 1e-5)
            pi, ti_local = np.nonzero(keep_mask)
            ti = cand[ti_local]

            d2_pairs, q_pairs, feat_pairs = _closest_point_pairs_f32(pts[pi], self.a[ti], self.b[ti], self.c[ti])

            # Reduce pairs per point to find the exact minimum triangle for each point in the brick.
            order_p = np.lexsort((d2_pairs, pi))
            pi_s = pi[order_p]
            first = np.empty(len(pi_s), dtype=bool)
            first[0] = True
            first[1:] = pi_s[1:] != pi_s[:-1]
            win = order_p[first]

            best_d2 = d2_pairs[win]
            best_q = q_pairs[win]
            best_feat = feat_pairs[win]
            best_tri = ti[win]

            n_pseudo = self.ord_face_n[best_tri].copy()
            f_idx = self.ord_faces[best_tri]
            for vi in range(3):
                m = best_feat == vi
                if np.any(m):
                    n_pseudo[m] = self.vert_n[f_idx[m, vi]]
            for ei in range(3):
                m = best_feat == (3 + ei)
                if np.any(m):
                    n_pseudo[m] = self.ord_edge_n[best_tri[m], ei]

            dots = ((pts - best_q) * n_pseudo).sum(axis=1)
            signs = np.where(dots >= 0.0, np.float32(1.0), np.float32(-1.0))
            shape = (dx, dy, dz)
            unsigned[x0:x1, y0:y1, z0:z1] = np.sqrt(np.maximum(best_d2, np.float32(0.0))).reshape(shape)
            sign_pseudo[x0:x1, y0:y1, z0:z1] = signs.reshape(shape)

        root = np.array([0], dtype=np.int32)
        if min(nx, ny, nz) >= leaf_brick * 2:
            xm, ym, zm = nx // 2, ny // 2, nz // 2
            octants = [
                (x0, x1, y0, y1, z0, z1)
                for (x0, x1) in ((0, xm), (xm, nx))
                for (y0, y1) in ((0, ym), (ym, ny))
                for (z0, z1) in ((0, zm), (zm, nz))
            ]
            with ThreadPoolExecutor(max_workers=8) as pool:
                list(pool.map(lambda o: _recurse(*o, root), octants))
        else:
            _recurse(0, nx, 0, ny, 0, nz, root)
        return unsigned, sign_pseudo


# -------------------------------------------------------------------------------------- independent sign tests


def ray_parity_grid_3axis(
    verts: np.ndarray,
    faces: np.ndarray,
    xs: np.ndarray,
    ys: np.ndarray,
    zs: np.ndarray,
) -> np.ndarray:
    """Independent 3-axis ray-parity inside/outside test (+1 outside, -1 inside) via majority vote."""
    v0 = verts[faces[:, 0]]
    v1 = verts[faces[:, 1]]
    v2 = verts[faces[:, 2]]

    def _axis_parity(ax_u: int, ax_v: int, ax_w: int, us: np.ndarray, vs: np.ndarray, ws: np.ndarray) -> np.ndarray:
        du = 1.37291e-7 * max(float(us[-1] - us[0]), 1.0)
        dv = 2.71828e-7 * max(float(vs[-1] - vs[0]), 1.0)
        u_grid = us + du
        v_grid = vs + dv

        u0, v0c, w0 = v0[:, ax_u], v0[:, ax_v], v0[:, ax_w]
        u1, v1c, w1 = v1[:, ax_u], v1[:, ax_v], v1[:, ax_w]
        u2, v2c, w2 = v2[:, ax_u], v2[:, ax_v], v2[:, ax_w]

        umin = np.minimum(np.minimum(u0, u1), u2)
        umax = np.maximum(np.maximum(u0, u1), u2)
        vmin = np.minimum(np.minimum(v0c, v1c), v2c)
        vmax = np.maximum(np.maximum(v0c, v1c), v2c)

        i0 = np.searchsorted(u_grid, umin, side="left")
        i1 = np.searchsorted(u_grid, umax, side="right")
        j0 = np.searchsorted(v_grid, vmin, side="left")
        j1 = np.searchsorted(v_grid, vmax, side="right")

        nu, nv, nw = len(us), len(vs), len(ws)
        parity_diff = np.zeros((nu, nv, nw + 1), dtype=np.uint8)

        e1u, e1v = u1 - u0, v1c - v0c
        e2u, e2v = u2 - u0, v2c - v0c
        det = e1u * e2v - e1v * e2u
        valid_tris = np.nonzero((np.abs(det) > 1e-15) & (i0 < i1) & (j0 < j1))[0]

        for ti in valid_tris:
            ui = u_grid[i0[ti] : i1[ti]]
            vj = v_grid[j0[ti] : j1[ti]]
            pu = ui[:, None] - u0[ti]
            pv = vj[None, :] - v0c[ti]
            inv_d = 1.0 / det[ti]
            b1 = (pu * e2v[ti] - pv * e2u[ti]) * inv_d
            b2 = (e1u[ti] * pv - e1v[ti] * pu) * inv_d
            hit = (b1 >= 0.0) & (b2 >= 0.0) & ((b1 + b2) <= 1.0)
            if not np.any(hit):
                continue
            hi, hj = np.nonzero(hit)
            w_hit = w0[ti] + b1[hi, hj] * (w1[ti] - w0[ti]) + b2[hi, hj] * (w2[ti] - w0[ti])
            k_idx = np.searchsorted(ws, w_hit, side="left")
            keep = k_idx > 0
            if np.any(keep):
                np.bitwise_xor.at(parity_diff, (i0[ti] + hi[keep], j0[ti] + hj[keep], k_idx[keep] - 1), 1)

        odd = np.bitwise_xor.accumulate(parity_diff[:, :, :nw][:, :, ::-1], axis=2)[:, :, ::-1]
        return odd.astype(np.int8)

    odd_z = _axis_parity(0, 1, 2, xs, ys, zs)
    odd_x = _axis_parity(1, 2, 0, ys, zs, xs).transpose(2, 0, 1)
    odd_y = _axis_parity(2, 0, 1, zs, xs, ys).transpose(1, 2, 0)

    votes = odd_x + odd_y + odd_z
    return np.where(votes >= 2, np.float32(-1.0), np.float32(1.0))


def generalized_winding_number(pts: np.ndarray, verts: np.ndarray, faces: np.ndarray, chunk: int = 256) -> np.ndarray:
    """Exact generalized winding number via van Oosterom & Strackee signed solid angle formula."""
    p = np.asarray(pts, dtype=np.float64)
    v0 = verts[faces[:, 0]]
    v1 = verts[faces[:, 1]]
    v2 = verts[faces[:, 2]]
    out = np.zeros(len(p), dtype=np.float64)
    for s in range(0, len(p), chunk):
        ps = p[s : s + chunk]
        acc = np.zeros(len(ps), dtype=np.float64)
        for ts in range(0, len(faces), 1024):
            a = v0[ts : ts + 1024][None, :, :] - ps[:, None, :]
            b = v1[ts : ts + 1024][None, :, :] - ps[:, None, :]
            c = v2[ts : ts + 1024][None, :, :] - ps[:, None, :]
            la = np.linalg.norm(a, axis=2)
            lb = np.linalg.norm(b, axis=2)
            lc = np.linalg.norm(c, axis=2)
            num = np.einsum("ijk,ijk->ij", a, np.cross(b, c))
            den = (
                la * lb * lc
                + np.einsum("ijk,ijk->ij", a, b) * lc
                + np.einsum("ijk,ijk->ij", b, c) * la
                + np.einsum("ijk,ijk->ij", c, a) * lb
            )
            acc += np.sum(2.0 * np.arctan2(num, den), axis=1)
        out[s : s + chunk] = acc / (4.0 * math.pi)
    return out


# -------------------------------------------------------------------------------------- 3D SDF baker + metadata


@dataclass
class BakedSDF:
    values: np.ndarray
    grid_dims: tuple[int, int, int]
    bmin: np.ndarray
    bmax: np.ndarray
    voxel_spacing: np.ndarray
    bytes_f32: int
    bytes_f16: int
    bake_ms: float
    tri_count: int
    bvh_nodes: int
    pseudo_parity_disagreements: int
    gwn_audit_count: int
    gwn_audit_disagreements: int
    mesh_check: dict[str, float | int | bool]


def bake_mesh_sdf(
    verts: np.ndarray,
    faces: np.ndarray,
    grid_dims: tuple[int, int, int] = (64, 64, 64),
    padding: float = 0.20,
    bmin: np.ndarray | None = None,
    bmax: np.ndarray | None = None,
    subvoxel_offset: tuple[float, float, float] = (0.0, 0.0, 0.0),
    leaf_brick: int = 8,
    gwn_audit_samples: int = 512,
    rng_seed: int = 42,
) -> BakedSDF:
    """Bake a 3D signed distance field from a closed oriented triangle mesh using BVH + dual sign checks."""
    t0 = time.perf_counter()
    mesh_check = verify_closed_oriented_mesh(verts, faces)
    if not mesh_check["watertight"] or not mesh_check["outward_oriented"]:
        raise ValueError(f"Mesh is not closed & outward-oriented: {mesh_check}")

    nx, ny, nz = grid_dims
    if bmin is None or bmax is None:
        lo = verts.min(axis=0)
        hi = verts.max(axis=0)
        span = np.max(hi - lo)
        center = 0.5 * (lo + hi)
        half = 0.5 * span + padding
        bmin = center - half
        bmax = center + half
    else:
        bmin = np.asarray(bmin, dtype=np.float64).copy()
        bmax = np.asarray(bmax, dtype=np.float64).copy()

    spacing = (bmax - bmin) / np.array([max(nx - 1, 1), max(ny - 1, 1), max(nz - 1, 1)], dtype=np.float64)
    offset_world = np.asarray(subvoxel_offset, dtype=np.float64) * spacing
    bmin = bmin + offset_world
    bmax = bmax + offset_world

    xs = np.linspace(bmin[0], bmax[0], nx)
    ys = np.linspace(bmin[1], bmax[1], ny)
    zs = np.linspace(bmin[2], bmax[2], nz)

    bvh = TriangleBVH(verts, faces)
    unsigned, sign_pseudo = bvh.eval_grid(xs, ys, zs, leaf_brick=leaf_brick)

    # Independent inside/outside sign check: 3-axis ray parity over every voxel.
    sign_parity = ray_parity_grid_3axis(verts, faces, xs, ys, zs)
    disagree_mask = sign_pseudo != sign_parity
    pseudo_parity_disagreements = int(np.sum(disagree_mask))

    final_sign = sign_pseudo.copy()
    if pseudo_parity_disagreements > 0:
        di, dj, dk = np.nonzero(disagree_mask)
        dpts = np.stack([xs[di], ys[dj], zs[dk]], axis=-1)
        gwn = generalized_winding_number(dpts, verts, faces)
        final_sign[di, dj, dk] = np.where(gwn >= 0.5, np.float32(-1.0), np.float32(1.0))

    # Independent GWN audit away from the surface (> 0.25 voxel).
    rng = np.random.default_rng(rng_seed)
    min_h = float(np.min(spacing))
    away_i, away_j, away_k = np.nonzero(unsigned > 0.25 * min_h)
    audit_count = min(gwn_audit_samples, len(away_i))
    gwn_audit_disagreements = 0
    if audit_count > 0:
        sel = rng.choice(len(away_i), size=audit_count, replace=False)
        ai, aj, ak = away_i[sel], away_j[sel], away_k[sel]
        apts = np.stack([xs[ai], ys[aj], zs[ak]], axis=-1)
        gwn_s = np.where(generalized_winding_number(apts, verts, faces) >= 0.5, np.float32(-1.0), np.float32(1.0))
        gwn_audit_disagreements = int(np.sum(gwn_s != final_sign[ai, aj, ak]))

    values = (unsigned * final_sign).astype(np.float32)
    bake_ms = (time.perf_counter() - t0) * 1000.0
    n_vox = nx * ny * nz
    return BakedSDF(
        values=values,
        grid_dims=grid_dims,
        bmin=bmin,
        bmax=bmax,
        voxel_spacing=spacing,
        bytes_f32=n_vox * 4,
        bytes_f16=n_vox * 2,
        bake_ms=bake_ms,
        tri_count=len(faces),
        bvh_nodes=len(bvh.node_min),
        pseudo_parity_disagreements=pseudo_parity_disagreements,
        gwn_audit_count=audit_count,
        gwn_audit_disagreements=gwn_audit_disagreements,
        mesh_check=mesh_check,
    )


# -------------------------------------------------------------------------------------- sampling & raymarching


def sample_trilinear(baked: BakedSDF, pts: np.ndarray) -> np.ndarray:
    """Trilinearly sample a baked 3D SDF matching GLSL sampleSdfAtlas() including exterior AABB lower bound."""
    p = np.asarray(pts, dtype=np.float64)
    clamped = np.clip(p, baked.bmin, baked.bmax)
    out_dist = np.linalg.norm(p - clamped, axis=-1)

    dims = np.array(baked.grid_dims, dtype=np.float64)
    vc = ((clamped - baked.bmin) / np.maximum(baked.bmax - baked.bmin, 1e-12)) * np.maximum(dims - 1.0, 0.0)
    i0 = np.floor(vc).astype(np.int64)
    i1 = np.minimum(i0 + 1, np.array(baked.grid_dims, dtype=np.int64) - 1)
    f = vc - i0

    v = baked.values
    c000 = v[i0[..., 0], i0[..., 1], i0[..., 2]]
    c100 = v[i1[..., 0], i0[..., 1], i0[..., 2]]
    c010 = v[i0[..., 0], i1[..., 1], i0[..., 2]]
    c110 = v[i1[..., 0], i1[..., 1], i0[..., 2]]
    c001 = v[i0[..., 0], i0[..., 1], i1[..., 2]]
    c101 = v[i1[..., 0], i0[..., 1], i1[..., 2]]
    c011 = v[i0[..., 0], i1[..., 1], i1[..., 2]]
    c111 = v[i1[..., 0], i1[..., 1], i1[..., 2]]

    fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
    c00 = c000 * (1.0 - fx) + c100 * fx
    c10 = c010 * (1.0 - fx) + c110 * fx
    c01 = c001 * (1.0 - fx) + c101 * fx
    c11 = c011 * (1.0 - fx) + c111 * fx
    c0 = c00 * (1.0 - fy) + c10 * fy
    c1 = c01 * (1.0 - fy) + c11 * fy
    d_box = c0 * (1.0 - fz) + c1 * fz
    return np.where(out_dist > 0.0, np.hypot(out_dist, np.maximum(d_box, 0.0)), d_box)


def raymarch_sdf_batch(
    eval_fn,
    ro: np.ndarray,
    rd: np.ndarray,
    tmin: float = 0.02,
    tmax: float = 6.0,
    max_steps: int = 256,
    mode: Literal["naive", "refined"] = "refined",
    step_scale: float = 0.75,
    voxel_size: float = 0.03,
    refine_steps: int = 6,
) -> tuple[np.ndarray, np.ndarray]:
    """Vectorized raymarcher matching GLSL raymarch() (naive) and raymarchRefined() (conservative + bisection)."""
    n_rays = len(ro)
    t = np.full(n_rays, tmin, dtype=np.float64)
    t_prev = t.copy()
    d_prev = np.full(n_rays, 1e9, dtype=np.float64)
    t_hit = np.full(n_rays, -1.0, dtype=np.float64)
    steps = np.full(n_rays, max_steps, dtype=np.int32)
    active = np.ones(n_rays, dtype=bool)

    for step_i in range(max_steps):
        idx = np.nonzero(active)[0]
        if len(idx) == 0:
            break
        pts = ro[idx] + rd[idx] * t[idx, None]
        d = eval_fn(pts)
        eps = np.maximum(0.0002 * t[idx], 1e-5)

        if mode == "naive":
            # Naive forward unrefined sampled-SDF stepper: no narrow-band sub-voxel cap and no zero-crossing bisection.
            hit = d <= eps
            if np.any(hit):
                h_idx = idx[hit]
                t_hit[h_idx] = t[h_idx]
                steps[h_idx] = step_i
                active[h_idx] = False
            rem = ~hit
            if np.any(rem):
                r_idx = idx[rem]
                min_step = max(0.95 * voxel_size, 1e-5) if voxel_size > 0.0 else eps[rem]
                t_next = t[r_idx] + np.maximum(d[rem], min_step)
                t[r_idx] = t_next
                active[r_idx] = t_next <= tmax
        else:
            crossed = (d <= 0.0) & (d_prev[idx] > 0.0) & (step_i > 0)
            direct = (~crossed) & ((np.abs(d) <= eps) | (d <= 0.0))
            if np.any(direct):
                d_idx = idx[direct]
                t_hit[d_idx] = t[d_idx]
                steps[d_idx] = step_i
                active[d_idx] = False
            if np.any(crossed):
                c_idx = idx[crossed]
                t_lo = t_prev[c_idx].copy()
                t_hi = t[c_idx].copy()
                for _ in range(refine_steps):
                    t_mid = 0.5 * (t_lo + t_hi)
                    dm = eval_fn(ro[c_idx] + rd[c_idx] * t_mid[:, None])
                    pos = dm > 0.0
                    t_lo = np.where(pos, t_mid, t_lo)
                    t_hi = np.where(pos, t_hi, t_mid)
                t_hit[c_idx] = 0.5 * (t_lo + t_hi)
                steps[c_idx] = step_i + refine_steps
                active[c_idx] = False

            rem = (~crossed) & (~direct)
            if np.any(rem):
                r_idx = idx[rem]
                dr = d[rem]
                er = eps[rem]
                t_prev[r_idx] = t[r_idx]
                d_prev[r_idx] = dr
                base = dr * step_scale
                if voxel_size > 0.0:
                    in_band = dr < 1.5 * voxel_size
                    band_step = np.maximum(
                        np.minimum(base, 0.35 * voxel_size),
                        np.minimum(0.15 * voxel_size, np.maximum(0.5 * dr, er)),
                    )
                    dt = np.where(in_band, band_step, np.maximum(base, er))
                else:
                    dt = np.maximum(base, er)
                t_next = t[r_idx] + dt
                t[r_idx] = t_next
                active[r_idx] = t_next <= tmax

    return t_hit, steps


def pack_3d_to_2d_atlas(values: np.ndarray) -> tuple[np.ndarray, int]:
    """Pack an (nx, ny, nz) volume into a 2D Z-slice tile atlas matching GLSL sampleSdfAtlas()."""
    nx, ny, nz = values.shape
    tiles_per_row = int(math.ceil(math.sqrt(nz)))
    tiles_per_col = int(math.ceil(nz / tiles_per_row))
    atlas = np.zeros((tiles_per_col * ny, tiles_per_row * nx), dtype=np.float32)
    for z in range(nz):
        tx = z % tiles_per_row
        ty = z // tiles_per_row
        atlas[ty * ny : (ty + 1) * ny, tx * nx : (tx + 1) * nx] = values[:, :, z].T
    return atlas, tiles_per_row


# -------------------------------------------------------------------------------------- 2D JFA reference


def run_jfa_2d(
    exact_slice: np.ndarray,
    pixel_world_size: float,
    plus_one: bool = False,
) -> tuple[np.ndarray, np.ndarray]:
    """Run 2D Jump Flooding Algorithm (XorDev/GM_JFA style) on a 2D slice SDF and return (d_jfa, seed_xy)."""
    h, w = exact_slice.shape
    sign_grid = np.where(exact_slice < 0.0, -1.0, 1.0)

    sx = np.zeros((h, w), dtype=bool)
    sx[:, :-1] |= sign_grid[:, :-1] != sign_grid[:, 1:]
    sx[:, 1:] |= sign_grid[:, :-1] != sign_grid[:, 1:]
    sx[:-1, :] |= sign_grid[:-1, :] != sign_grid[1:, :]
    sx[1:, :] |= sign_grid[:-1, :] != sign_grid[1:, :]

    yy, xx = np.meshgrid(np.arange(h, dtype=np.float64) + 0.5, np.arange(w, dtype=np.float64) + 0.5, indexing="ij")
    seed_x = np.where(sx, xx, -1e9)
    seed_y = np.where(sx, yy, -1e9)
    valid = sx.copy()

    max_dim = max(h, w)
    step = 1
    while step * 2 < max_dim:
        step *= 2
    jumps = []
    cur = step
    while cur >= 1:
        jumps.append(cur)
        cur //= 2
    if plus_one:
        jumps.append(1)

    for jump in jumps:
        best_d2 = np.where(valid, (xx - seed_x) ** 2 + (yy - seed_y) ** 2, 1e30)
        best_x = seed_x.copy()
        best_y = seed_y.copy()
        best_v = valid.copy()
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dy == 0:
                    continue
                oy = dy * jump
                ox = dx * jump
                y0_dst = max(0, -oy)
                y1_dst = min(h, h - oy)
                x0_dst = max(0, -ox)
                x1_dst = min(w, w - ox)
                if y0_dst >= y1_dst or x0_dst >= x1_dst:
                    continue
                y0_src = y0_dst + oy
                y1_src = y1_dst + oy
                x0_src = x0_dst + ox
                x1_src = x1_dst + ox

                cv = valid[y0_src:y1_src, x0_src:x1_src]
                cx = seed_x[y0_src:y1_src, x0_src:x1_src]
                cy = seed_y[y0_src:y1_src, x0_src:x1_src]
                d2 = (xx[y0_dst:y1_dst, x0_dst:x1_dst] - cx) ** 2 + (yy[y0_dst:y1_dst, x0_dst:x1_dst] - cy) ** 2
                better = cv & (d2 < best_d2[y0_dst:y1_dst, x0_dst:x1_dst])
                if np.any(better):
                    sub_d2 = best_d2[y0_dst:y1_dst, x0_dst:x1_dst]
                    sub_x = best_x[y0_dst:y1_dst, x0_dst:x1_dst]
                    sub_y = best_y[y0_dst:y1_dst, x0_dst:x1_dst]
                    sub_v = best_v[y0_dst:y1_dst, x0_dst:x1_dst]
                    sub_d2[better] = d2[better]
                    sub_x[better] = cx[better]
                    sub_y[better] = cy[better]
                    sub_v[better] = True
        seed_x, seed_y, valid = best_x, best_y, best_v

    dist = np.where(valid, sign_grid * np.hypot(xx - seed_x, yy - seed_y) * pixel_world_size, 1e6)
    return dist, np.stack([seed_x, seed_y], axis=-1)


if __name__ == "__main__":
    verts, faces = generate_torus_mesh()
    baked = bake_mesh_sdf(verts, faces, grid_dims=(32, 32, 32))
    xs = np.linspace(baked.bmin[0], baked.bmax[0], 32)
    ys = np.linspace(baked.bmin[1], baked.bmax[1], 32)
    zs = np.linspace(baked.bmin[2], baked.bmax[2], 32)
    gx, gy, gz = np.meshgrid(xs, ys, zs, indexing="ij")
    ref = analytic_torus_sdf(np.stack([gx, gy, gz], axis=-1))
    err = np.abs(baked.values - ref)
    print(
        f"Torus 32^3: bake={baked.bake_ms:.1f}ms, max_err={err.max():.6f}, rms={math.sqrt(float(np.mean(err**2))):.6f}, "
        f"pseudo_parity_diff={baked.pseudo_parity_disagreements}, gwn_diff={baked.gwn_audit_disagreements}/{baked.gwn_audit_count}"
    )
