#!/usr/bin/env python3
"""Procedural curled-leaf light transport baker and directional basis evaluator.

Implements the canonical curled-leaf surface, directly integrated physical light
transport (self-shadowing, multi-bounce chlorophyll green interreflection across
the crease, and thin-leaf front/back translucent transmission), and fits/compares:
  1. Coarse patch/vertex proxy bounce baseline (interpolated from a coarse grid)
  2. Real Spherical Harmonics order 2 (L=0..2, 9 coeffs/ch, front & back separate)
  3. Higher-order Real SH baselines: order 3 (16 coeffs/ch) and order 4 (25 coeffs/ch)
  4. Optional factorized lamp-direction x surface-response residual on top of SH-L2
     (trained strictly on training light directions from the fixed-budget reference)

Uses only Python stdlib + NumPy (+ PIL when saving diagnostic images).
"""

from __future__ import annotations

import argparse
import json
import math
import time
from dataclasses import dataclass
from pathlib import Path

import numpy as np

PI = math.pi
TAU = 2.0 * math.pi


# ---------------------------------------------------------------------------
# Canonical curled-leaf geometry & optical model (matches shared contract)
# ---------------------------------------------------------------------------

def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def leaf_x_mid(u: np.ndarray) -> np.ndarray:
    return 0.035 * np.sin(u * PI * 1.25 - 0.25)


def leaf_y_arch(u: np.ndarray) -> np.ndarray:
    return -0.20 * (u - 0.42) ** 2 + 0.045 * np.sin(u * PI * 1.4)


def leaf_half_width(u: np.ndarray) -> np.ndarray:
    u_c = np.clip(u, 0.0, 1.0)
    s = np.maximum(np.sin(np.power(np.maximum(u_c, 1e-7), 0.78) * PI), 0.0)
    return 0.48 * np.power(s, 0.80) * (1.0 + 0.03 * np.sin(u_c * 12.0))


def leaf_curl_factor(u: np.ndarray) -> np.ndarray:
    return 0.58 + 0.42 * np.sin(np.clip(u, 0.0, 1.0) * PI)


def leaf_y_fold(lx: np.ndarray, u: np.ndarray, v: np.ndarray) -> np.ndarray:
    rc = 0.048
    curl = leaf_curl_factor(u)
    ax = np.abs(lx)
    q = np.abs(v)
    roll = smoothstep(0.74, 1.0, q)
    crease = 0.98 * (np.sqrt(lx * lx + rc * rc) - rc)
    involute = 0.34 * np.power(np.maximum(ax / 0.48, 1e-6), 2.7)
    asym = 0.045 * (lx / 0.48) * smoothstep(0.0, 0.35, ax)
    rim_roll = 0.042 * roll * roll * (1.0 - 0.35 * roll)
    sgn = np.where(lx >= 0.0, 1.0, -1.0)
    wave = 0.018 * np.sin(u * 13.0 + 0.7 * sgn) * (v * v)
    return curl * (crease + involute + asym + rim_roll) + wave


def leaf_surface_height_xz(x: np.ndarray, z: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Evaluate exact sheet y = F(x, z), plus u, v, and in-blade mask."""
    u = np.clip((z + 0.80) / 1.60, 0.0, 1.0)
    w = leaf_half_width(u)
    lx = x - leaf_x_mid(u)
    v = np.clip(lx / np.maximum(w, 1e-4), -1.0, 1.0)
    y = leaf_y_arch(u) + leaf_y_fold(lx, u, v)
    inside = (z >= -0.80) & (z <= 0.80) & (np.abs(lx) <= w) & (w > 1e-4)
    return y, u, v, inside


def leaf_venation_and_optics(u: np.ndarray, v: np.ndarray) -> dict[str, np.ndarray]:
    """Compute 3-tier venation masks, rolled margin bead, front/back linear albedos and transmittance."""
    w = leaf_half_width(u)
    lx = v * w
    q = np.abs(v)
    u_c = np.clip(u, 0.0, 1.0)
    blade_env = smoothstep(0.02, 0.11, u_c) * (1.0 - smoothstep(0.89, 0.99, u_c))

    mid_w = 0.032 * (1.0 - np.power(u_c, 0.85)) + 0.0065 * np.power(u_c, 0.85)
    midrib = np.exp(-(lx * lx) / np.maximum(mid_w * mid_w, 1e-8))
    midrib *= smoothstep(-0.01, 0.04, u_c) * (1.0 - smoothstep(0.94, 1.01, u_c))

    sgn_v = np.where(v >= 0.0, 1.0, -1.0)
    arch_phase = u_c * 11.0 - 0.92 * np.power(np.maximum(q, 1e-6), 1.32) - 0.14 * sgn_v
    f_phase = arch_phase - np.floor(arch_phase)
    sec_dist = np.abs(f_phase - 0.5)
    sec_w = 0.056 * (1.0 - q) + 0.024 * q
    sec_env = blade_env * smoothstep(0.03, 0.12, q) * (1.0 - smoothstep(0.84, 0.97, q))
    sec_vein = np.exp(-(sec_dist * sec_dist) / np.maximum(sec_w * sec_w, 1e-8)) * sec_env
    loop_dist = np.abs(q - 0.86 - 0.018 * np.sin(arch_phase * TAU))
    loop_vein = np.exp(-(loop_dist * loop_dist) / 0.00075) * blade_env * 0.24
    rim_bead = np.exp(-np.power((1.0 - q) / 0.072, 2.0)) * smoothstep(0.01, 0.08, u_c) * (1.0 - smoothstep(0.94, 1.0, u_c))

    vein = np.clip(np.maximum(midrib, np.maximum(0.68 * sec_vein, loop_vein)), 0.0, 1.0)
    vein_opt = np.clip(midrib * 1.15 + sec_vein * 0.68 + loop_vein * 0.38 + rim_bead * 0.32, 0.0, 1.45)
    half_thick = 0.0055 + 0.013 * midrib * (1.0 - 0.75 * u_c) + 0.0028 * sec_vein + 0.004 * rim_bead

    margin_shade = 1.0 - 0.12 * smoothstep(0.62, 0.96, q)
    mottle = 0.965 + 0.035 * np.sin(u_c * 23.0 + v * 17.0) * np.cos(u_c * 13.0 - v * 19.0)
    tint = (margin_shade * mottle)[..., None]

    vein3 = vein[..., None]
    rim3 = rim_bead[..., None]
    rho_f = np.array([0.088, 0.39, 0.044], dtype=np.float64) * (1.0 - vein3) + np.array([0.22, 0.45, 0.082], dtype=np.float64) * vein3
    rho_f = (rho_f * (1.0 - 0.32 * rim3) + np.array([0.15, 0.41, 0.062], dtype=np.float64) * (0.32 * rim3)) * tint

    rho_b = np.array([0.15, 0.39, 0.105], dtype=np.float64) * (1.0 - vein3) + np.array([0.25, 0.46, 0.135], dtype=np.float64) * vein3
    rho_b = (rho_b * (1.0 - 0.28 * rim3) + np.array([0.19, 0.41, 0.095], dtype=np.float64) * (0.28 * rim3)) * tint

    tau_base = np.array([0.17, 0.44, 0.042], dtype=np.float64)
    tau_decay = np.array([2.1, 1.55, 2.7], dtype=np.float64)
    tau = tau_base * np.exp(-vein_opt[..., None] * tau_decay)

    return {
        "midrib": midrib,
        "sec_vein": sec_vein,
        "vein": vein,
        "half_thick": half_thick,
        "rho_front": rho_f,
        "rho_back": rho_b,
        "tau": tau,
    }


def leaf_point_and_normal(u: np.ndarray, v: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Evaluate 3D surface positions P(u, v) and unit adaxial (front/inner) normals."""
    u = np.asarray(u, dtype=np.float64)
    v = np.asarray(v, dtype=np.float64)

    def pos(uu: np.ndarray, vv: np.ndarray) -> np.ndarray:
        w = leaf_half_width(uu)
        lx = vv * w
        x = leaf_x_mid(uu) + lx
        y = leaf_y_arch(uu) + leaf_y_fold(lx, uu, vv)
        z = -0.80 + 1.60 * uu
        return np.stack([x, y, z], axis=-1)

    p = pos(u, v)
    eps = 1e-4
    du = pos(np.clip(u + eps, 0.0, 1.0), v) - pos(np.clip(u - eps, 0.0, 1.0), v)
    dv = pos(u, np.clip(v + eps, -1.0, 1.0)) - pos(u, np.clip(v - eps, -1.0, 1.0))
    # Cross product orientation: dP/dv is +x, dP/du is +z => cross(du, dv) has +y!
    n = np.cross(du, dv)
    n_len = np.linalg.norm(n, axis=-1, keepdims=True)
    n = n / np.maximum(n_len, 1e-12)
    return p, n


def lamp_dir_orbit(phi: float) -> np.ndarray:
    d = np.array([math.sin(phi) * 0.92, 0.52 * math.cos(phi) + 0.18, 0.38 * math.cos(phi - 0.85)], dtype=np.float64)
    return d / np.linalg.norm(d)


# ---------------------------------------------------------------------------
# Exact vectorized ray-leaf intersection against y = F(x, z) inside AABB
# ---------------------------------------------------------------------------

LEAF_BMIN = np.array([-0.56, -0.18, -0.81], dtype=np.float64)
LEAF_BMAX = np.array([0.59, 0.92, 0.81], dtype=np.float64)


def ray_aabb(ro: np.ndarray, rd: np.ndarray, bmin: np.ndarray, bmax: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    inv = np.where(np.abs(rd) > 1e-9, 1.0 / np.where(np.abs(rd) > 1e-9, rd, 1.0), np.copysign(1e9, rd))
    t0 = (bmin - ro) * inv
    t1 = (bmax - ro) * inv
    tsm = np.minimum(t0, t1)
    tbg = np.maximum(t0, t1)
    t_near = np.max(tsm, axis=-1)
    t_far = np.min(tbg, axis=-1)
    return t_near, t_far


def intersect_leaf_rays(
    ro: np.ndarray,
    rd: np.ndarray,
    t_min: float = 0.012,
    steps: int = 56,
    bisect_iters: int = 7,
) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Vectorized exact ray intersection against the curled leaf sheet y = F(x, z).

    Args:
        ro: (..., 3) ray origins
        rd: (..., 3) unit ray directions
    Returns:
        hit: (...,) bool
        t_hit: (...,) float64
        u_hit: (...,) float64 in [0, 1]
        v_hit: (...,) float64 in [-1, 1]
        hit_front: (...,) bool (True if ray hits the adaxial/front +n side)
    """
    orig_shape = ro.shape[:-1]
    ro_f = ro.reshape(-1, 3)
    rd_f = rd.reshape(-1, 3)
    n_rays = ro_f.shape[0]

    t_near, t_far = ray_aabb(ro_f, rd_f, LEAF_BMIN, LEAF_BMAX)
    t_start = np.maximum(t_near, t_min)
    active_mask = t_far > t_start + 1e-5

    hit = np.zeros(n_rays, dtype=bool)
    t_hit = np.full(n_rays, 1e9, dtype=np.float64)
    u_hit = np.zeros(n_rays, dtype=np.float64)
    v_hit = np.zeros(n_rays, dtype=np.float64)
    hit_front = np.ones(n_rays, dtype=bool)

    idx = np.nonzero(active_mask)[0]
    if idx.size == 0:
        return (
            hit.reshape(orig_shape),
            t_hit.reshape(orig_shape),
            u_hit.reshape(orig_shape),
            v_hit.reshape(orig_shape),
            hit_front.reshape(orig_shape),
        )

    ro_a = ro_f[idx]
    rd_a = rd_f[idx]
    ts = t_start[idx]
    te = t_far[idx]
    dt = (te - ts) / float(steps)

    # Evaluate initial point
    p0 = ro_a + rd_a * ts[:, None]
    y0, _, _, _ = leaf_surface_height_xz(p0[:, 0], p0[:, 2])
    g_prev = p0[:, 1] - y0
    t_prev = ts.copy()

    found = np.zeros(idx.size, dtype=bool)
    t_lo = np.zeros(idx.size, dtype=np.float64)
    t_hi = np.zeros(idx.size, dtype=np.float64)
    g_lo = np.zeros(idx.size, dtype=np.float64)

    for s in range(1, steps + 1):
        still = ~found
        if not np.any(still):
            break
        t_cur = ts + dt * float(s)
        p_cur = ro_a + rd_a * t_cur[:, None]
        y_cur, _, _, _ = leaf_surface_height_xz(p_cur[:, 0], p_cur[:, 2])
        g_cur = p_cur[:, 1] - y_cur

        # Sign change or exact landing on sheet
        crossed = still & ((g_prev * g_cur <= 0.0) | (np.abs(g_cur) < 1e-6))
        if np.any(crossed):
            # Quick bracket refinement to verify crossing is inside the blade silhouette
            ci = np.nonzero(crossed)[0]
            a_t = t_prev[ci].copy()
            b_t = t_cur[ci].copy()
            ga = g_prev[ci].copy()
            for _ in range(bisect_iters):
                mid = 0.5 * (a_t + b_t)
                pm = ro_a[ci] + rd_a[ci] * mid[:, None]
                ym, _, _, _ = leaf_surface_height_xz(pm[:, 0], pm[:, 2])
                gm = pm[:, 1] - ym
                left = (ga * gm) <= 0.0
                b_t = np.where(left, mid, b_t)
                a_t = np.where(left, a_t, mid)
                ga = np.where(left, ga, gm)
            tm = 0.5 * (a_t + b_t)
            pm = ro_a[ci] + rd_a[ci] * tm[:, None]
            _, um, vm, ins = leaf_surface_height_xz(pm[:, 0], pm[:, 2])
            valid = ci[ins]
            if valid.size > 0:
                found[valid] = True
                t_lo[valid] = tm[ins]
                t_hi[valid] = um[ins]
                g_lo[valid] = vm[ins]

        t_prev = t_cur
        g_prev = g_cur

    if np.any(found):
        f_sub = np.nonzero(found)[0]
        f_global = idx[f_sub]
        u_f = t_hi[f_sub]
        v_f = g_lo[f_sub]
        _, n_f = leaf_point_and_normal(u_f, v_f)
        # Ray coming from front has dot(rd, n_f) < 0
        is_front = np.sum(rd_a[f_sub] * n_f, axis=-1) < 0.0
        hit[f_global] = True
        t_hit[f_global] = t_lo[f_sub]
        u_hit[f_global] = u_f
        v_hit[f_global] = v_f
        hit_front[f_global] = is_front

    return (
        hit.reshape(orig_shape),
        t_hit.reshape(orig_shape),
        u_hit.reshape(orig_shape),
        v_hit.reshape(orig_shape),
        hit_front.reshape(orig_shape),
    )


def visibility_to_dir(points: np.ndarray, normals: np.ndarray, light_dir: np.ndarray, eps: float = 0.012) -> np.ndarray:
    """Return float visibility in {0, 1} from surface points along light_dir."""
    ro = points + normals * eps
    rd = np.broadcast_to(light_dir, ro.shape)
    hit, _, _, _, _ = intersect_leaf_rays(ro, rd, t_min=0.008, steps=48, bisect_iters=6)
    return (~hit).astype(np.float64)


# ---------------------------------------------------------------------------
# Real Spherical Harmonics basis (orthonormal, orders L=0..4)
# ---------------------------------------------------------------------------

def sh_basis(dirs: np.ndarray, max_order: int = 2) -> np.ndarray:
    """Evaluate real orthonormal Spherical Harmonics up to max_order (2, 3, or 4).

    Args:
        dirs: (..., 3) unit vectors (x, y, z)
        max_order: 2 (9 funcs), 3 (16 funcs), or 4 (25 funcs)
    Returns:
        Y: (..., (max_order + 1)^2)
    """
    d = np.asarray(dirs, dtype=np.float64)
    x, y, z = d[..., 0], d[..., 1], d[..., 2]
    xx, yy, zz = x * x, y * y, z * z

    cols = [
        # L = 0 (1)
        np.full_like(x, 0.28209479177387814),  # 1/2 * sqrt(1/pi)
        # L = 1 (3)
        0.4886025119029199 * y,                 # sqrt(3/(4pi)) y
        0.4886025119029199 * z,                 # sqrt(3/(4pi)) z
        0.4886025119029199 * x,                 # sqrt(3/(4pi)) x
        # L = 2 (5)
        1.0925484305920792 * x * y,             # 1/2 sqrt(15/pi) xy
        1.0925484305920792 * y * z,             # 1/2 sqrt(15/pi) yz
        0.31539156525252005 * (3.0 * zz - 1.0), # 1/4 sqrt(5/pi) (3z^2 - 1)
        1.0925484305920792 * x * z,             # 1/2 sqrt(15/pi) xz
        0.5462742152960396 * (xx - yy),         # 1/4 sqrt(15/pi) (x^2 - y^2)
    ]
    if max_order >= 3:
        cols.extend([
            # L = 3 (7)
            0.5900435899266435 * y * (3.0 * xx - yy),
            2.890611442640554 * x * y * z,
            0.4570457994644658 * y * (5.0 * zz - 1.0),
            0.3731763325901154 * z * (5.0 * zz - 3.0),
            0.4570457994644658 * x * (5.0 * zz - 1.0),
            1.445305721320277 * z * (xx - yy),
            0.5900435899266435 * x * (xx - 3.0 * yy),
        ])
    if max_order >= 4:
        cols.extend([
            # L = 4 (9)
            2.5033429417967046 * x * y * (xx - yy),
            1.7701307697799304 * y * z * (3.0 * xx - yy),
            0.9461746957575601 * x * y * (7.0 * zz - 1.0),
            0.6690465435572892 * y * z * (7.0 * zz - 3.0),
            0.10578554691520431 * (35.0 * zz * zz - 30.0 * zz + 3.0),
            0.6690465435572892 * x * z * (7.0 * zz - 3.0),
            0.47308734787878004 * (xx - yy) * (7.0 * zz - 1.0),
            1.7701307697799304 * x * z * (xx - 3.0 * yy),
            0.6258357354491761 * (xx * (xx - 3.0 * yy) - yy * (3.0 * xx - yy)),
        ])
    return np.stack(cols, axis=-1)


def fibonacci_sphere(n: int, offset: float = 0.5, rot_angle: float = 0.0) -> np.ndarray:
    """Deterministic quasi-uniform points on S^2."""
    i = np.arange(n, dtype=np.float64) + offset
    z = 1.0 - 2.0 * i / float(n)
    r = np.sqrt(np.maximum(1.0 - z * z, 0.0))
    golden = PI * (3.0 - math.sqrt(5.0))
    phi = golden * i + rot_angle
    return np.stack([r * np.cos(phi), z, r * np.sin(phi)], axis=-1)


def cosine_hemisphere_samples(n_samples: int, seed_offset: float = 0.0) -> np.ndarray:
    """Deterministic R2 low-discrepancy cosine-weighted hemisphere samples (+Z up)."""
    g = 1.32471795724474602596
    a1 = 1.0 / g
    a2 = 1.0 / (g * g)
    idx = np.arange(1, n_samples + 1, dtype=np.float64)
    u1 = (idx * a1 + seed_offset) % 1.0
    u2 = (idx * a2 + seed_offset * 1.6180339887) % 1.0
    r = np.sqrt(u1)
    phi = TAU * u2
    x = r * np.cos(phi)
    y = r * np.sin(phi)
    z = np.sqrt(np.maximum(1.0 - u1, 0.0))
    return np.stack([x, y, z], axis=-1)


def build_tangent_basis(normals: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Orthonormal tangents (T, B) for unit normals (..., 3)."""
    up = np.where(np.abs(normals[..., 1:2]) < 0.9, np.array([0.0, 1.0, 0.0]), np.array([1.0, 0.0, 0.0]))
    t = np.cross(up, normals)
    t = t / np.maximum(np.linalg.norm(t, axis=-1, keepdims=True), 1e-12)
    b = np.cross(normals, t)
    return t, b


# ---------------------------------------------------------------------------
# Directly integrated multi-bounce physical transport operator on the leaf
# ---------------------------------------------------------------------------

@dataclass
class LeafGrid:
    nu: int
    nv: int
    u: np.ndarray         # (P,)
    v: np.ndarray         # (P,)
    pos: np.ndarray       # (P, 3)
    n_front: np.ndarray   # (P, 3)
    n_back: np.ndarray    # (P, 3)
    rho_front: np.ndarray # (P, 3)
    rho_back: np.ndarray  # (P, 3)
    tau: np.ndarray       # (P, 3)
    vein: np.ndarray      # (P,)
    crease_mask: np.ndarray  # (P,) bool: interior crease region |v| < 0.45, 0.15 < u < 0.85

    @classmethod
    def create(cls, nu: int = 32, nv: int = 32) -> "LeafGrid":
        us = (np.arange(nu, dtype=np.float64) + 0.5) / nu
        vs = -1.0 + 2.0 * (np.arange(nv, dtype=np.float64) + 0.5) / nv
        uu, vv = np.meshgrid(us, vs, indexing="ij")
        u_flat = uu.ravel()
        v_flat = vv.ravel()
        pos, n_front = leaf_point_and_normal(u_flat, v_flat)
        opt = leaf_venation_and_optics(u_flat, v_flat)
        crease = (np.abs(v_flat) < 0.45) & (u_flat > 0.15) & (u_flat < 0.85)
        return cls(
            nu=nu,
            nv=nv,
            u=u_flat,
            v=v_flat,
            pos=pos,
            n_front=n_front,
            n_back=-n_front,
            rho_front=opt["rho_front"],
            rho_back=opt["rho_back"],
            tau=opt["tau"],
            vein=opt["vein"],
            crease_mask=crease,
        )


@dataclass
class GatherOperator:
    """Pre-traced hemisphere gather indices for multi-bounce transport at fixed sample budget."""
    n_samples: int
    # For each side (0=front, 1=back), arrays of shape (P, K) with hit texel index (-1 if miss) and hit side (0/1)
    hit_idx: np.ndarray   # (2, P, K) int32
    hit_side: np.ndarray  # (2, P, K) int8
    bake_sec: float


def build_gather_operator(grid: LeafGrid, n_samples: int = 128, seed_offset: float = 0.0) -> GatherOperator:
    """Trace n_samples cosine-weighted hemisphere rays per point per side."""
    t0 = time.perf_counter()
    p_count = grid.pos.shape[0]
    local_dirs = cosine_hemisphere_samples(n_samples, seed_offset=seed_offset)  # (K, 3)

    # Per-point deterministic azimuth rotation to prevent aliasing across texels
    cell_hash = ((np.arange(p_count) * 1664525 + 1013904223) % 65536) / 65536.0
    ang = TAU * cell_hash + seed_offset * 3.7
    ca, sa = np.cos(ang), np.sin(ang)

    hit_idx = np.full((2, p_count, n_samples), -1, dtype=np.int32)
    hit_side = np.zeros((2, p_count, n_samples), dtype=np.int8)

    for side in (0, 1):
        nrm = grid.n_front if side == 0 else grid.n_back
        t_vec, b_vec = build_tangent_basis(nrm)
        # Rotate tangent frame per texel
        tr = t_vec * ca[:, None] + b_vec * sa[:, None]
        br = -t_vec * sa[:, None] + b_vec * ca[:, None]

        # Batch over rays to keep memory small
        batch = 32
        for k0 in range(0, n_samples, batch):
            k1 = min(n_samples, k0 + batch)
            ld = local_dirs[k0:k1]  # (B, 3)
            rd = (
                tr[:, None, :] * ld[None, :, 0:1]
                + br[:, None, :] * ld[None, :, 1:2]
                + nrm[:, None, :] * ld[None, :, 2:3]
            )
            ro = np.broadcast_to((grid.pos + nrm * 0.010)[:, None, :], rd.shape)
            hit, _, uh, vh, is_front = intersect_leaf_rays(ro, rd, t_min=0.012, steps=44, bisect_iters=6)
            iu = np.clip((uh * grid.nu).astype(np.int32), 0, grid.nu - 1)
            iv = np.clip(((vh * 0.5 + 0.5) * grid.nv).astype(np.int32), 0, grid.nv - 1)
            flat_id = iu * grid.nv + iv
            hit_idx[side, :, k0:k1] = np.where(hit, flat_id, -1)
            hit_side[side, :, k0:k1] = np.where(is_front, 0, 1).astype(np.int8)

    return GatherOperator(
        n_samples=n_samples,
        hit_idx=hit_idx,
        hit_side=hit_side,
        bake_sec=time.perf_counter() - t0,
    )


def integrate_transport_for_lights(
    grid: LeafGrid,
    gather: GatherOperator,
    light_dirs: np.ndarray,
    bounces: int = 3,
) -> dict[str, np.ndarray]:
    """Compute directly integrated physical transport for a batch of directional lights.

    Returns arrays of shape (M, 2, P, 3) for side 0=front, 1=back:
      - direct: direct reflected radiosity (with self-shadowing)
      - indirect: thin-leaf transmission + multi-bounce diffuse interreflection
      - total: direct + indirect
    """
    m = light_dirs.shape[0]
    p_count = grid.pos.shape[0]
    direct = np.zeros((m, 2, p_count, 3), dtype=np.float64)
    indirect = np.zeros((m, 2, p_count, 3), dtype=np.float64)

    # Precompute sparse gather indices once
    h_idx = gather.hit_idx  # (2, P, K)
    h_side = gather.hit_side  # (2, P, K)
    valid = h_idx >= 0
    # Flat index into (2*P,) array: side * P + idx
    flat_target = np.where(valid, h_side.astype(np.int32) * p_count + h_idx, 0)
    inv_k = 1.0 / float(gather.n_samples)

    for li in range(m):
        ld = light_dirs[li]
        # Direct irradiance on front and back with exact self-shadowing
        ndl_f = np.maximum(grid.n_front @ ld, 0.0)
        ndl_b = np.maximum(grid.n_back @ ld, 0.0)
        vis_f = np.where(ndl_f > 1e-5, visibility_to_dir(grid.pos, grid.n_front, ld), 0.0)
        vis_b = np.where(ndl_b > 1e-5, visibility_to_dir(grid.pos, grid.n_back, ld), 0.0)
        e_f0 = (ndl_f * vis_f)[:, None]  # (P, 1)
        e_b0 = (ndl_b * vis_b)[:, None]  # (P, 1)

        # Direct reflection (0-bounce)
        b_dir_f = grid.rho_front * e_f0
        b_dir_b = grid.rho_back * e_b0
        # 0-bounce thin-leaf transmission
        b_trans_f = grid.tau * e_b0
        b_trans_b = grid.tau * e_f0

        direct[li, 0] = b_dir_f
        direct[li, 1] = b_dir_b

        # Bounce 0 exitance feeding bounce 1 interreflection
        b_curr = np.concatenate([b_dir_f + b_trans_f, b_dir_b + b_trans_b], axis=0)  # (2*P, 3)
        ind_acc_f = b_trans_f.copy()
        ind_acc_b = b_trans_b.copy()

        for _ in range(bounces):
            # Gather arriving irradiance on front (side=0) and back (side=1)
            gathered = b_curr[flat_target]  # (2, P, K, 3)
            gathered *= valid[..., None]
            e_in = np.sum(gathered, axis=2) * inv_k  # (2, P, 3)
            e_in_f, e_in_b = e_in[0], e_in[1]
            b_next_f = grid.rho_front * e_in_f + grid.tau * e_in_b
            b_next_b = grid.rho_back * e_in_b + grid.tau * e_in_f
            ind_acc_f += b_next_f
            ind_acc_b += b_next_b
            b_curr = np.concatenate([b_next_f, b_next_b], axis=0)

        indirect[li, 0] = ind_acc_f
        indirect[li, 1] = ind_acc_b

    return {
        "direct": direct,
        "indirect": indirect,
        "total": direct + indirect,
    }


# ---------------------------------------------------------------------------
# Fitting and evaluating directional transport representations
# ---------------------------------------------------------------------------

def fit_sh(Y_train: np.ndarray, values_train: np.ndarray, ridge: float = 1e-4) -> np.ndarray:
    """Fit real SH coefficients via ridge least squares.

    Args:
        Y_train: (M, C_sh) SH basis evaluated on training light directions
        values_train: (M, 2, P, 3) linear RGB responses
    Returns:
        coeffs: (C_sh, 2, P, 3)
    """
    m, c = Y_train.shape
    rhs = values_train.reshape(m, -1)
    gram = Y_train.T @ Y_train + ridge * np.eye(c)
    pinv = np.linalg.solve(gram, Y_train.T)  # (C, M)
    coeffs = pinv @ rhs
    return coeffs.reshape(c, *values_train.shape[1:])


def eval_sh(Y: np.ndarray, coeffs: np.ndarray, window_l2: float = 1.0) -> np.ndarray:
    """Evaluate SH coefficients at directions with basis matrix Y (M, C)."""
    c_eff = coeffs
    if window_l2 < 1.0 and coeffs.shape[0] >= 9:
        # Hanning/Lanczos window on higher bands to damp ringing
        w = np.ones(coeffs.shape[0], dtype=np.float64)
        w[1:4] = 0.5 + 0.5 * window_l2
        w[4:9] = window_l2
        if coeffs.shape[0] > 9:
            w[9:] = window_l2 * window_l2
        c_eff = coeffs * w[:, None, None, None]
    out = np.tensordot(Y, c_eff, axes=([1], [0]))  # (M, 2, P, 3)
    return out


def fit_coarse_proxy_sh(
    grid: LeafGrid,
    Y_train: np.ndarray,
    values_train: np.ndarray,
    coarse_nu: int = 8,
    coarse_nv: int = 8,
) -> tuple[np.ndarray, int]:
    """Mr.doob-style coarse proxy baseline: downsample transport onto coarse patches
    (coarse_nu x coarse_nv), fit order-2 SH per coarse patch, and bilinearly interpolate
    back to the fine grid."""
    m = values_train.shape[0]
    fine = values_train.reshape(m, 2, grid.nu, grid.nv, 3)
    su = grid.nu // coarse_nu
    sv = grid.nv // coarse_nv
    # Area-averaged coarse patch values
    coarse = fine.reshape(m, 2, coarse_nu, su, coarse_nv, sv, 3).mean(axis=(3, 5))  # (M, 2, cnu, cnv, 3)
    c_flat = coarse.reshape(m, 2, coarse_nu * coarse_nv, 3)
    coeffs_c = fit_sh(Y_train, c_flat)  # (9, 2, cnu*cnv, 3)
    n_bytes = coeffs_c.size * 2  # fp16 packed
    return coeffs_c.reshape(coeffs_c.shape[0], 2, coarse_nu, coarse_nv, 3), n_bytes


def eval_coarse_proxy_sh(
    grid: LeafGrid,
    Y: np.ndarray,
    coeffs_coarse: np.ndarray,
) -> np.ndarray:
    """Bilinearly interpolate coarse patch SH reconstruction onto the fine grid."""
    c_sh, _, cnu, cnv, _ = coeffs_coarse.shape
    c_vals = np.tensordot(Y, coeffs_coarse, axes=([1], [0]))  # (M, 2, cnu, cnv, 3)
    # Bilinear interpolation at grid.u, grid.v
    fu = np.clip(grid.u * cnu - 0.5, 0.0, cnu - 1.00001)
    fv = np.clip((grid.v * 0.5 + 0.5) * cnv - 0.5, 0.0, cnv - 1.00001)
    iu0 = np.floor(fu).astype(np.int32)
    iv0 = np.floor(fv).astype(np.int32)
    iu1 = np.minimum(iu0 + 1, cnu - 1)
    iv1 = np.minimum(iv0 + 1, cnv - 1)
    wu = (fu - iu0)[None, None, :, None]
    wv = (fv - iv0)[None, None, :, None]
    v00 = c_vals[:, :, iu0, iv0, :]
    v10 = c_vals[:, :, iu1, iv0, :]
    v01 = c_vals[:, :, iu0, iv1, :]
    v11 = c_vals[:, :, iu1, iv1, :]
    interp = (v00 * (1.0 - wu) + v10 * wu) * (1.0 - wv) + (v01 * (1.0 - wu) + v11 * wu) * wv
    return interp


@dataclass
class FactorizedResidualModel:
    """Akella-style factorized lamp-direction basis x surface-response residual on top of SH-L2.

    The residual R(x, side, c, L) ~= sum_{k=1}^K g_k(L) * U_k(x, side, c)
    where g(L) is a smooth directional mapping (spherical RBF / high-order SH ridge regressor
    trained strictly on training light directions -> SVD lamp factors), folded once per frame
    on the host, and U_k is a compact per-texel spatial basis (optionally achromatic scalar
    per texel multiplied by local color to maximize accuracy per byte).
    """
    rank: int
    achromatic: bool
    basis_dirs: np.ndarray   # (M_train, 3) RBF centers (training dirs)
    rbf_kappa: float         # von Mises-Fisher concentration
    lamp_weights: np.ndarray # (M_train, K) maps RBF(L) -> latent z(L) in R^K
    spatial_u: np.ndarray    # (K, 2, P, 1) if achromatic else (K, 2, P, 3)
    color_scale: np.ndarray  # (2, P, 3) local tint when achromatic else ones
    packed_bytes: int


def fit_factorized_residual(
    train_dirs: np.ndarray,
    residual_train: np.ndarray,
    grid: LeafGrid,
    rank: int = 6,
    achromatic: bool = True,
    rbf_kappa: float = 5.0,
    ridge: float = 1e-2,
) -> FactorizedResidualModel:
    """Fit a compact factorized residual strictly on training directions."""
    m = train_dirs.shape[0]
    p_count = grid.pos.shape[0]

    if achromatic:
        # Divide residual by local color envelope so scalar spatial modes preserve green hue
        color_scale = np.stack([grid.rho_front + grid.tau, grid.rho_back + grid.tau], axis=0)  # (2, P, 3)
        color_scale = np.maximum(color_scale, 0.04)
        norm_res = residual_train / color_scale[None, :, :, :]
        # Weighted scalar target across RGB channels
        lum_w = np.array([0.25, 0.65, 0.10], dtype=np.float64)
        scalar_res = np.sum(norm_res * lum_w[None, None, None, :], axis=-1)  # (M, 2, P)
        mat = scalar_res.reshape(m, 2 * p_count).T  # (2P, M)
    else:
        color_scale = np.ones((2, p_count, 3), dtype=np.float64)
        mat = residual_train.reshape(m, 2 * p_count * 3).T  # (6P, M)

    # Low-rank SVD of training residual matrix
    u_svd, s_svd, vt_svd = np.linalg.svd(mat, full_matrices=False)
    k = min(rank, u_svd.shape[1])
    u_k = u_svd[:, :k] * np.sqrt(s_svd[:k])[None, :]      # (D_spatial, K)
    z_train = (vt_svd[:k, :].T) * np.sqrt(s_svd[:k])[None, :]  # (M, K)

    # Fit smooth directional mapping L -> z(L) via spherical von Mises-Fisher RBFs on train_dirs
    dots = np.clip(train_dirs @ train_dirs.T, -1.0, 1.0)
    K_mat = np.exp(rbf_kappa * (dots - 1.0))
    lamp_weights = np.linalg.solve(K_mat + ridge * np.eye(m), z_train)  # (M, K)

    if achromatic:
        spatial_u = u_k.T.reshape(k, 2, p_count, 1)
        # Spatial weights fp16 + global lamp RBF weights fp16 (color_scale is procedural)
        packed_bytes = spatial_u.size * 2 + (train_dirs.size + lamp_weights.size) * 2
    else:
        spatial_u = u_k.T.reshape(k, 2, p_count, 3)
        packed_bytes = spatial_u.size * 2 + (train_dirs.size + lamp_weights.size) * 2

    return FactorizedResidualModel(
        rank=k,
        achromatic=achromatic,
        basis_dirs=train_dirs.copy(),
        rbf_kappa=rbf_kappa,
        lamp_weights=lamp_weights,
        spatial_u=spatial_u,
        color_scale=color_scale,
        packed_bytes=packed_bytes,
    )


def eval_factorized_residual(model: FactorizedResidualModel, dirs: np.ndarray) -> np.ndarray:
    """Evaluate residual at arbitrary light directions (M, 3) -> (M, 2, P, 3)."""
    dots = np.clip(dirs @ model.basis_dirs.T, -1.0, 1.0)
    phi = np.exp(model.rbf_kappa * (dots - 1.0))  # (M, M_train)
    z = phi @ model.lamp_weights  # (M, K)
    res = np.tensordot(z, model.spatial_u, axes=([1], [0]))  # (M, 2, P, 1 or 3)
    if model.achromatic:
        res = res * model.color_scale[None, :, :, :]
    return res


# ---------------------------------------------------------------------------
# Held-out camera HDR rendering & metrics
# ---------------------------------------------------------------------------

@dataclass
class CameraCache:
    name: str
    width: int
    height: int
    hit: np.ndarray        # (H, W) bool
    crease_pix: np.ndarray # (H, W) bool
    side_h: np.ndarray     # (N_hit,) int
    u_h: np.ndarray        # (N_hit,) float64
    v_h: np.ndarray        # (N_hit,) float64


def trace_camera_cache(
    name: str,
    cam_pos: np.ndarray,
    cam_target: np.ndarray,
    width: int = 240,
    height: int = 180,
    fov: float = 1.65,
) -> CameraCache:
    """Raytrace primary camera rays once and cache leaf surface coordinates."""
    fwd = cam_target - cam_pos
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, np.array([0.0, 1.0, 0.0]))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)

    xs = (2.0 * (np.arange(width) + 0.5) - width) / height
    ys = (2.0 * (height - 1 - np.arange(height) + 0.5) - height) / height
    gx, gy = np.meshgrid(xs, ys)
    rd = gx[..., None] * right + gy[..., None] * up + fov * fwd
    rd /= np.linalg.norm(rd, axis=-1, keepdims=True)
    ro = np.broadcast_to(cam_pos, rd.shape)

    hit, _, uh, vh, is_front = intersect_leaf_rays(ro, rd, t_min=0.05, steps=64, bisect_iters=8)
    crease_pix = np.zeros((height, width), dtype=bool)
    uh_h = uh[hit]
    vh_h = vh[hit]
    side_h = np.where(is_front[hit], 0, 1)
    crease_pix[hit] = (np.abs(vh_h) < 0.45) & (uh_h > 0.15) & (uh_h < 0.85)
    return CameraCache(name, width, height, hit, crease_pix, side_h, uh_h, vh_h)


def shade_camera_cache(grid: LeafGrid, cache: CameraCache, surface_radiance: np.ndarray) -> np.ndarray:
    """Bilinearly sample linear HDR surface radiance onto cached camera hits."""
    img = np.zeros((cache.height, cache.width, 3), dtype=np.float64)
    if cache.u_h.size == 0:
        return img
    rad_grid = surface_radiance.reshape(2, grid.nu, grid.nv, 3)
    fu = np.clip(cache.u_h * grid.nu - 0.5, 0.0, grid.nu - 1.00001)
    fv = np.clip((cache.v_h * 0.5 + 0.5) * grid.nv - 0.5, 0.0, grid.nv - 1.00001)
    iu0 = np.floor(fu).astype(np.int32)
    iv0 = np.floor(fv).astype(np.int32)
    iu1 = np.minimum(iu0 + 1, grid.nu - 1)
    iv1 = np.minimum(iv0 + 1, grid.nv - 1)
    wu = (fu - iu0)[:, None]
    wv = (fv - iv0)[:, None]
    c00 = rad_grid[cache.side_h, iu0, iv0]
    c10 = rad_grid[cache.side_h, iu1, iv0]
    c01 = rad_grid[cache.side_h, iu0, iv1]
    c11 = rad_grid[cache.side_h, iu1, iv1]
    sampled = (c00 * (1.0 - wu) + c10 * wu) * (1.0 - wv) + (c01 * (1.0 - wu) + c11 * wu) * wv
    img[cache.hit] = sampled
    return img


def render_camera_hdr(
    grid: LeafGrid,
    surface_radiance: np.ndarray,
    cam_pos: np.ndarray,
    cam_target: np.ndarray,
    width: int = 240,
    height: int = 180,
    fov: float = 1.65,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Raytrace a camera view onto the canonical leaf and bilinearly sample linear HDR radiance."""
    cache = trace_camera_cache("cam", cam_pos, cam_target, width=width, height=height, fov=fov)
    img = shade_camera_cache(grid, cache, surface_radiance)
    return img, cache.hit, cache.crease_pix


def tonemap_agx_srgb(hdr: np.ndarray, exposure: float = 1.6) -> np.ndarray:
    """Minimal AgX-like filmic curve + sRGB encoding for quick diagnostic PNG inspection."""
    x = np.maximum(hdr * exposure, 0.0)
    # ACES-like filmic for crisp diagnostic previews
    y = (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)
    y = np.clip(y, 0.0, 1.0)
    srgb = np.where(y <= 0.0031308, 12.92 * y, 1.055 * np.power(np.maximum(y, 1e-8), 1.0 / 2.4) - 0.055)
    return (np.clip(srgb, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)


# ---------------------------------------------------------------------------
# Full Project 3 experiment runner
# ---------------------------------------------------------------------------

def run_benchmark(
    nu: int = 32,
    nv: int = 32,
    n_train: int = 72,
    n_test: int = 24,
    n_ref_samples: int = 128,
    n_hi_samples: int = 512,
    out_dir: Path | None = None,
) -> dict:
    """Run complete bake, basis comparison, grazing test, and held-out camera evaluation."""
    t_total = time.perf_counter()
    grid = LeafGrid.create(nu=nu, nv=nv)
    p_count = grid.pos.shape[0]

    # Strict train / held-out light direction split with enforced minimum angular separation (>= 8 deg)
    special_test = np.array([
        lamp_dir_orbit(0.82),  # Hero oblique across crease
        lamp_dir_orbit(1.85),  # Bright grazing across fold (right)
        lamp_dir_orbit(4.62),  # Bright grazing across fold (left)
        lamp_dir_orbit(3.14),  # Backlit translucent
    ], dtype=np.float64)
    held_pool = fibonacci_sphere(n_test * 2, offset=0.23, rot_angle=1.137)
    # Keep held-out sphere points well separated from special_test
    cos_min_sep = math.cos(math.radians(8.5))
    keep_held = np.max(held_pool @ special_test.T, axis=1) < cos_min_sep
    held_sphere = held_pool[keep_held][: max(n_test - 4, 4)]
    test_dirs = np.vstack([held_sphere, special_test])

    # Build training directions strictly disjoint from all test directions (>= 8.5 deg apart)
    train_pool = fibonacci_sphere(int(n_train * 1.45), offset=0.5, rot_angle=0.0)
    keep_train = np.max(train_pool @ test_dirs.T, axis=1) < cos_min_sep
    train_dirs = train_pool[keep_train][:n_train]
    n_train = train_dirs.shape[0]
    n_test = test_dirs.shape[0]
    min_angular_sep_deg = float(np.degrees(np.arccos(np.clip(np.max(train_dirs @ test_dirs.T), -1.0, 1.0))))

    # Build fixed-budget reference gather operator AND separate higher-sample reference for noise floor
    g_ref = build_gather_operator(grid, n_samples=n_ref_samples, seed_offset=0.0)
    g_hi = build_gather_operator(grid, n_samples=n_hi_samples, seed_offset=0.3719)

    t_tr0 = time.perf_counter()
    tr_ref = integrate_transport_for_lights(grid, g_ref, train_dirs, bounces=3)
    train_bake_sec = g_ref.bake_sec + (time.perf_counter() - t_tr0)

    te_ref = integrate_transport_for_lights(grid, g_ref, test_dirs, bounces=3)
    te_hi = integrate_transport_for_lights(grid, g_hi, test_dirs, bounces=3)

    # Estimate reference noise floor between fixed budget (n_ref) and higher-sample (n_hi)
    diff_floor = te_ref["total"] - te_hi["total"]
    noise_floor = {
        "fixed_samples": n_ref_samples,
        "high_samples": n_hi_samples,
        "total_rmse": float(np.sqrt(np.mean(diff_floor ** 2))),
        "total_mae": float(np.mean(np.abs(diff_floor))),
        "crease_rmse": float(np.sqrt(np.mean(diff_floor[:, 0, grid.crease_mask, :] ** 2))),
        "crease_peak": float(np.max(np.abs(diff_floor[:, 0, grid.crease_mask, :]))),
        "indirect_rmse": float(np.sqrt(np.mean((te_ref["indirect"] - te_hi["indirect"]) ** 2))),
    }

    # SH bases
    Y_tr_l2 = sh_basis(train_dirs, 2)
    Y_te_l2 = sh_basis(test_dirs, 2)
    Y_tr_l3 = sh_basis(train_dirs, 3)
    Y_te_l3 = sh_basis(test_dirs, 3)
    Y_tr_l4 = sh_basis(train_dirs, 4)
    Y_te_l4 = sh_basis(test_dirs, 4)

    # Fit all candidates on TOTAL transfer (front & back separately)
    t_fit0 = time.perf_counter()
    coarse_coeffs, coarse_bytes = fit_coarse_proxy_sh(grid, Y_tr_l2, tr_ref["total"], coarse_nu=8, coarse_nv=8)
    sh2_coeffs = fit_sh(Y_tr_l2, tr_ref["total"])
    sh3_coeffs = fit_sh(Y_tr_l3, tr_ref["total"])
    sh4_coeffs = fit_sh(Y_tr_l4, tr_ref["total"])
    t_sh_fit = time.perf_counter() - t_fit0

    # Fit indirect-only SH-L2 and SH-L3 as well (and split direct+bounce SH matching the GPU RGBA16F atlas)
    sh2_ind_coeffs = fit_sh(Y_tr_l2, tr_ref["indirect"])
    sh3_ind_coeffs = fit_sh(Y_tr_l3, tr_ref["indirect"])
    sh2_dir_coeffs = fit_sh(Y_tr_l2, tr_ref["direct"])
    sh3_dir_coeffs = fit_sh(Y_tr_l3, tr_ref["direct"])
    coarse_ind_coeffs, coarse_ind_bytes = fit_coarse_proxy_sh(grid, Y_tr_l2, tr_ref["indirect"], coarse_nu=8, coarse_nv=8)

    # Measure held-out errors of baselines (a)-(c) BEFORE testing learned residual
    pred_coarse_raw = eval_coarse_proxy_sh(grid, Y_te_l2, coarse_coeffs)
    pred_sh2_raw = eval_sh(Y_te_l2, sh2_coeffs)
    pred_sh2_win_raw = eval_sh(Y_te_l2, sh2_coeffs, window_l2=0.82)
    # Split direct/indirect clamping (matches GPU RGBA16F .rgb=bounce, .a=direct packing at zero extra bytes)
    pred_sh2_split_clamped = np.maximum(eval_sh(Y_te_l2, sh2_dir_coeffs), 0.0) + np.maximum(eval_sh(Y_te_l2, sh2_ind_coeffs), 0.0)
    pred_sh3_raw = eval_sh(Y_te_l3, sh3_coeffs)
    pred_sh3_split_clamped = np.maximum(eval_sh(Y_te_l3, sh3_dir_coeffs), 0.0) + np.maximum(eval_sh(Y_te_l3, sh3_ind_coeffs), 0.0)
    pred_sh4_raw = eval_sh(Y_te_l4, sh4_coeffs)

    # Now train factorized/learned residual strictly on training residual (ref - SH2)
    t_res0 = time.perf_counter()
    tr_sh2 = eval_sh(Y_tr_l2, sh2_coeffs)
    tr_residual = tr_ref["total"] - tr_sh2
    res_achrom = fit_factorized_residual(train_dirs, tr_residual, grid, rank=6, achromatic=True, rbf_kappa=5.0, ridge=1e-2)
    res_rgb = fit_factorized_residual(train_dirs, tr_residual, grid, rank=6, achromatic=False, rbf_kappa=5.0, ridge=1e-2)
    t_res_fit = time.perf_counter() - t_res0

    pred_sh2_res_achrom_raw = pred_sh2_raw + eval_factorized_residual(res_achrom, test_dirs)
    pred_sh2_res_rgb_raw = pred_sh2_raw + eval_factorized_residual(res_rgb, test_dirs)

    # Also test hybrid (exact direct + SH2 indirect) for reference
    pred_hybrid_sh2_raw = te_ref["direct"] + eval_sh(Y_te_l2, sh2_ind_coeffs)
    pred_hybrid_sh3_raw = te_ref["direct"] + eval_sh(Y_te_l3, sh3_ind_coeffs)
    pred_hybrid_coarse_raw = te_ref["direct"] + eval_coarse_proxy_sh(grid, Y_te_l2, coarse_ind_coeffs)

    sh2_bytes = sh2_coeffs.size * 2  # fp16
    sh3_bytes = sh3_coeffs.size * 2
    sh4_bytes = sh4_coeffs.size * 2

    candidates = [
        ("coarse_proxy_8x8", pred_coarse_raw, coarse_bytes),
        ("sh_order2_raw", pred_sh2_raw, sh2_bytes),
        ("sh_order2_windowed", pred_sh2_win_raw, sh2_bytes),
        ("sh_order2_split_clamped", pred_sh2_split_clamped, sh2_bytes + (sh2_coeffs.size // 3) * 2),
        ("sh_order3", pred_sh3_raw, sh3_bytes),
        ("sh_order3_split_clamped", pred_sh3_split_clamped, sh3_bytes + (sh3_coeffs.size // 3) * 2),
        ("sh_order4", pred_sh4_raw, sh4_bytes),
        ("sh2_plus_factorized_achrom6", pred_sh2_res_achrom_raw, sh2_bytes + res_achrom.packed_bytes),
        ("sh2_plus_factorized_rgb6", pred_sh2_res_rgb_raw, sh2_bytes + res_rgb.packed_bytes),
    ]

    # Grazing light test index (bright grazing across the fold: intensity 3.5x)
    grazing_idx = n_test - 3  # lamp_dir_orbit(1.85)
    grazing_gain = 3.5

    # Held-out camera viewpoints (4 distinct views: hero 3/4, steep crease macro, grazing profile, backlit underside)
    cameras = [
        ("hero_3q", np.array([0.62, 1.05, 1.48]), np.array([0.0, 0.16, 0.0])),
        ("crease_closeup", np.array([0.18, 0.98, 0.78]), np.array([0.0, 0.12, 0.04])),
        ("grazing_profile", np.array([1.45, 0.45, 0.50]), np.array([0.0, 0.18, 0.0])),
        ("backlit_underside", np.array([-0.55, -0.58, 1.28]), np.array([0.0, 0.12, 0.0])),
    ]
    eval_cam_lights = [n_test - 4, n_test - 3, n_test - 2, n_test - 1]  # hero, grazing-R, grazing-L, backlit

    # Trace primary rays ONCE per held-out camera, then shade all lights & models identically
    cam_caches = {cname: trace_camera_cache(cname, cpos, ctgt, width=192, height=144) for cname, cpos, ctgt in cameras}
    ref_cam_imgs = {}
    hi_cam_imgs = {}
    for cname, cache in cam_caches.items():
        for li in eval_cam_lights:
            ref_cam_imgs[(cname, li)] = shade_camera_cache(grid, cache, te_ref["total"][li])
            hi_cam_imgs[(cname, li)] = shade_camera_cache(grid, cache, te_hi["total"][li])

    # Camera-space reference noise floor
    cam_floor_sq = []
    for cname, cache in cam_caches.items():
        for li in eval_cam_lights:
            d = ref_cam_imgs[(cname, li)][cache.hit] - hi_cam_imgs[(cname, li)][cache.hit]
            cam_floor_sq.append(np.mean(d ** 2))
    noise_floor["heldout_camera_hdr_rmse"] = float(np.sqrt(np.mean(cam_floor_sq)))

    # Evaluate every candidate
    results_models = {}
    target_hi = te_hi["total"]
    for name, pred_raw, n_bytes in candidates:
        assert np.all(np.isfinite(pred_raw)), f"Non-finite values in {name}"
        pred_clamped = np.maximum(pred_raw, 0.0)
        err = pred_clamped - target_hi
        crease_err = err[:, 0, grid.crease_mask, :]

        # Bright grazing light negative-lobe / ringing diagnostics
        graz_raw = pred_raw[grazing_idx] * grazing_gain
        graz_ref = target_hi[grazing_idx] * grazing_gain
        graz_clamped = np.maximum(graz_raw, 0.0)
        min_lobe = float(np.min(graz_raw))
        neg_frac = float(np.mean(graz_raw < -1e-4))
        graz_rmse = float(np.sqrt(np.mean((graz_clamped - graz_ref) ** 2)))
        graz_crease_peak = float(np.max(np.abs(graz_clamped[0, grid.crease_mask] - graz_ref[0, grid.crease_mask])))

        # Held-out camera HDR error
        cam_sq = []
        cam_crease_peaks = []
        for cname, cache in cam_caches.items():
            for li in eval_cam_lights:
                img_p = shade_camera_cache(grid, cache, pred_clamped[li])
                diff = img_p - hi_cam_imgs[(cname, li)]
                cam_sq.append(np.mean(diff[cache.hit] ** 2))
                if np.any(cache.crease_pix):
                    cam_crease_peaks.append(float(np.max(np.abs(diff[cache.crease_pix]))))

        results_models[name] = {
            "packed_bytes": int(n_bytes),
            "packed_kb": round(n_bytes / 1024.0, 2),
            "heldout_surface_rmse": float(np.sqrt(np.mean(err ** 2))),
            "heldout_surface_mae": float(np.mean(np.abs(err))),
            "heldout_crease_rmse": float(np.sqrt(np.mean(crease_err ** 2))),
            "heldout_crease_peak": float(np.max(np.abs(crease_err))),
            "heldout_camera_hdr_rmse": float(np.sqrt(np.mean(cam_sq))),
            "heldout_camera_crease_peak": float(max(cam_crease_peaks)),
            "grazing_min_raw_lobe": min_lobe,
            "grazing_neg_lobe_fraction": neg_frac,
            "grazing_hdr_rmse": graz_rmse,
            "grazing_crease_peak": graz_crease_peak,
        }

    # Compute accuracy-per-byte gain over SH Order 2 for higher-order SH vs factorized residuals
    base_rmse = results_models["sh_order2_raw"]["heldout_surface_rmse"]
    base_cam_rmse = results_models["sh_order2_raw"]["heldout_camera_hdr_rmse"]
    base_bytes = results_models["sh_order2_raw"]["packed_bytes"]
    for name in ("sh_order3", "sh_order4", "sh2_plus_factorized_achrom6", "sh2_plus_factorized_rgb6"):
        m_info = results_models[name]
        extra_kb = max((m_info["packed_bytes"] - base_bytes) / 1024.0, 1e-6)
        m_info["surface_rmse_reduction_per_extra_kb"] = float((base_rmse - m_info["heldout_surface_rmse"]) / extra_kb)
        m_info["camera_rmse_reduction_per_extra_kb"] = float((base_cam_rmse - m_info["heldout_camera_hdr_rmse"]) / extra_kb)

    # Also record indirect-only comparison (when paired with exact direct shadows)
    indirect_models = {}
    for name, pred_ind, n_bytes in [
        ("coarse_proxy_8x8_indirect", eval_coarse_proxy_sh(grid, Y_te_l2, coarse_ind_coeffs), coarse_ind_bytes),
        ("sh_order2_indirect", eval_sh(Y_te_l2, sh2_ind_coeffs), sh2_bytes),
        ("sh_order3_indirect", eval_sh(Y_te_l3, sh3_ind_coeffs), sh3_bytes),
    ]:
        pred_c = np.maximum(pred_ind, 0.0)
        err = pred_c - te_hi["indirect"]
        indirect_models[name] = {
            "packed_kb": round(n_bytes / 1024.0, 2),
            "heldout_indirect_rmse": float(np.sqrt(np.mean(err ** 2))),
            "heldout_indirect_crease_peak": float(np.max(np.abs(err[:, 0, grid.crease_mask, :]))),
            "grazing_min_raw_lobe": float(np.min(pred_ind[grazing_idx] * grazing_gain)),
            "grazing_neg_lobe_fraction": float(np.mean(pred_ind[grazing_idx] < -1e-4)),
        }

    # Decision: does factorized residual beat higher-order SH in held-out accuracy per byte?
    sh3_eff = results_models["sh_order3"]["surface_rmse_reduction_per_extra_kb"]
    achrom_eff = results_models["sh2_plus_factorized_achrom6"]["surface_rmse_reduction_per_extra_kb"]
    achrom_rmse = results_models["sh2_plus_factorized_achrom6"]["heldout_surface_rmse"]
    sh3_rmse = results_models["sh_order3"]["heldout_surface_rmse"]
    residual_beats_sh3_per_byte = bool(
        achrom_eff > sh3_eff and achrom_rmse < base_rmse
    )

    report = {
        "grid": {"nu": nu, "nv": nv, "texels": p_count},
        "split": {
            "train_light_dirs": n_train,
            "heldout_light_dirs": n_test,
            "min_angular_separation_deg": round(min_angular_sep_deg, 2),
            "heldout_cameras": [c[0] for c in cameras],
        },
        "timings_sec": {
            "gather_ref_bake": round(g_ref.bake_sec, 3),
            "gather_hi_bake": round(g_hi.bake_sec, 3),
            "train_transport_total": round(train_bake_sec, 3),
            "sh_fit": round(t_sh_fit, 4),
            "residual_fit": round(t_res_fit, 4),
            "benchmark_total": round(time.perf_counter() - t_total, 3),
        },
        "reference_noise_floor": noise_floor,
        "total_transfer_models": results_models,
        "indirect_only_models": indirect_models,
        "learned_residual_decision": {
            "sh3_rmse_reduction_per_extra_kb": round(sh3_eff, 6),
            "achrom6_rmse_reduction_per_extra_kb": round(achrom_eff, 6),
            "achrom6_heldout_rmse": round(achrom_rmse, 6),
            "sh3_heldout_rmse": round(sh3_rmse, 6),
            "ship_residual": residual_beats_sh3_per_byte,
        },
    }

    if out_dir is not None:
        out_dir.mkdir(parents=True, exist_ok=True)
        (out_dir / "benchmark-report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
        try:
            from PIL import Image
            # Save a side-by-side comparison contact sheet for Hero & Grazing lights
            rows = []
            hero_cache = cam_caches["hero_3q"]
            for label, li in [("hero", n_test - 4), ("grazing", grazing_idx), ("backlit", n_test - 1)]:
                panels = []
                for rad in (
                    te_hi["direct"][li],
                    te_hi["indirect"][li],
                    np.maximum(pred_coarse_raw[li], 0.0),
                    np.maximum(pred_sh2_raw[li], 0.0),
                    np.maximum(pred_sh3_raw[li], 0.0),
                    np.maximum(pred_sh2_res_achrom_raw[li], 0.0),
                    te_hi["total"][li],
                ):
                    hdr = shade_camera_cache(grid, hero_cache, rad)
                    panels.append(tonemap_agx_srgb(hdr, exposure=2.2 if label != "grazing" else 3.2))
                rows.append(np.concatenate(panels, axis=1))
            sheet = np.concatenate(rows, axis=0)
            Image.fromarray(sheet).save(out_dir / "baker-comparison-sheet.png")
        except ImportError:
            pass

    return report


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--nu", type=int, default=32)
    ap.add_argument("--nv", type=int, default=32)
    ap.add_argument("--train-lights", type=int, default=72)
    ap.add_argument("--test-lights", type=int, default=24)
    ap.add_argument("--ref-samples", type=int, default=128)
    ap.add_argument("--hi-samples", type=int, default=512)
    ap.add_argument("--out-dir", type=Path, default=None)
    args = ap.parse_args()
    with np.errstate(divide="ignore", over="ignore", invalid="ignore"):
        report = run_benchmark(
            nu=args.nu,
            nv=args.nv,
            n_train=args.train_lights,
            n_test=args.test_lights,
            n_ref_samples=args.ref_samples,
            n_hi_samples=args.hi_samples,
            out_dir=args.out_dir,
        )
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
