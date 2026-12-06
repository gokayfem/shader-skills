// Crack-free 2:1 balanced quadtree terrain (Phase A: flat, Phase B: cube-sphere orbit-to-ground).
// Original implementation inspired by:
// - kenjinp/hello-terrain (2:1 quadtree balancing, 2-slot edge neighbor tracking, seam stitching)
// - SimonDevYoutube/ProceduralTerrain_Part10 (neighbor LOD conformity and edge normal repair)
// - Shader-skills glsl/hash.glsl & glsl/noise.glsl (PCG 3D hashing & quintic gradient noise)

(function (global) {
    'use strict';

    const PLANET_RADIUS = 200.0;
    const FLAT_HALF_SIZE = 256.0;
    const GRID_SIZE = 32; // Exact power of 2 for bit-exact dyadic boundary coordinates
    const VERTS_PER_ROW = GRID_SIZE + 1;
    const MAX_LOD_SPHERE = 8;
    const MAX_LOD_FLAT = 7;
    const MAX_PATCHES = 240;
    const SPLIT_RATIO = 2.05;

    // Right-handed cube faces: cross(U, V) === N so CCW triangle winding always faces outward.
    const CUBE_FACES = [
        { name: '+X', N: [ 1,  0,  0], U: [ 0,  0, -1], V: [ 0,  1,  0] },
        { name: '-X', N: [-1,  0,  0], U: [ 0,  0,  1], V: [ 0,  1,  0] },
        { name: '+Y', N: [ 0,  1,  0], U: [ 1,  0,  0], V: [ 0,  0, -1] },
        { name: '-Y', N: [ 0, -1,  0], U: [ 1,  0,  0], V: [ 0,  0,  1] },
        { name: '+Z', N: [ 0,  0,  1], U: [ 1,  0,  0], V: [ 0,  1,  0] },
        { name: '-Z', N: [ 0,  0, -1], U: [-1,  0,  0], V: [ 0,  1,  0] },
    ];

    // Edge indices: 0 = W (-U), 1 = E (+U), 2 = S (-V), 3 = N (+V)
    const EDGE_DIRS = [
        [-1,  0],
        [ 1,  0],
        [ 0, -1],
        [ 0,  1],
    ];

    // Corner indices: 0 = SW (0,0), 1 = SE (N,0), 2 = NW (0,N), 3 = NE (N,N)
    const CORNER_DIAG = [
        [-1, -1],
        [ 1, -1],
        [-1,  1],
        [ 1,  1],
    ];

    function dot3(ax, ay, az, bx, by, bz) {
        return ax * bx + ay * by + az * bz;
    }

    function faceVecMatch(vx, vy, vz) {
        for (let f = 0; f < 6; f++) {
            const N = CUBE_FACES[f].N;
            if (N[0] === vx && N[1] === vy && N[2] === vz) return f;
        }
        return -1;
    }

    // Spherified cube projection: symmetric in world (X, Y, Z), bit-identical across all 12 edges & 8 corners.
    function spherify(cx, cy, cz) {
        const x2 = cx * cx, y2 = cy * cy, z2 = cz * cz;
        const sx = cx * Math.sqrt(Math.max(0.0, 1.0 - 0.5 * (y2 + z2) + (y2 * z2) / 3.0));
        const sy = cy * Math.sqrt(Math.max(0.0, 1.0 - 0.5 * (z2 + x2) + (z2 * x2) / 3.0));
        const sz = cz * Math.sqrt(Math.max(0.0, 1.0 - 0.5 * (x2 + y2) + (x2 * y2) / 3.0));
        const inv = 1.0 / (Math.hypot(sx, sy, sz) || 1.0);
        return [sx * inv, sy * inv, sz * inv];
    }

    function cubePointToSphereDir(face, u, v) {
        const F = CUBE_FACES[face];
        const cx = F.N[0] + u * F.U[0] + v * F.V[0];
        const cy = F.N[1] + u * F.U[1] + v * F.V[1];
        const cz = F.N[2] + u * F.U[2] + v * F.V[2];
        return spherify(cx, cy, cz);
    }

    // ---- Canonical 3D PCG Gradient Noise (zero sin hashes, zero heap allocations) ----
    function gradDot3(ix, iy, iz, fx, fy, fz) {
        let x = (Math.imul(ix | 0, 1664525) + 1013904223) >>> 0;
        let y = (Math.imul(iy | 0, 1664525) + 1013904223) >>> 0;
        let z = (Math.imul(iz | 0, 1664525) + 1013904223) >>> 0;
        x = (x + Math.imul(y, z)) >>> 0;
        y = (y + Math.imul(z, x)) >>> 0;
        z = (z + Math.imul(x, y)) >>> 0;
        x ^= x >>> 16;
        y ^= y >>> 16;
        z ^= z >>> 16;
        x = (x + Math.imul(y, z)) >>> 0;
        y = (y + Math.imul(z, x)) >>> 0;
        z = (z + Math.imul(x, y)) >>> 0;
        const scale = 2.0 / 16777216.0;
        const gx = (x >>> 8) * scale - 1.0;
        const gy = (y >>> 8) * scale - 1.0;
        const gz = (z >>> 8) * scale - 1.0;
        return gx * fx + gy * fy + gz * fz;
    }

    function gradientNoise3(px, py, pz) {
        const ix = Math.floor(px), iy = Math.floor(py), iz = Math.floor(pz);
        const fx = px - ix, fy = py - iy, fz = pz - iz;
        const ux = fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0);
        const uy = fy * fy * fy * (fy * (fy * 6.0 - 15.0) + 10.0);
        const uz = fz * fz * fz * (fz * (fz * 6.0 - 15.0) + 10.0);

        const fx1 = fx - 1.0, fy1 = fy - 1.0, fz1 = fz - 1.0;
        const n000 = gradDot3(ix,     iy,     iz,     fx,  fy,  fz);
        const n100 = gradDot3(ix + 1, iy,     iz,     fx1, fy,  fz);
        const n010 = gradDot3(ix,     iy + 1, iz,     fx,  fy1, fz);
        const n110 = gradDot3(ix + 1, iy + 1, iz,     fx1, fy1, fz);
        const n001 = gradDot3(ix,     iy,     iz + 1, fx,  fy,  fz1);
        const n101 = gradDot3(ix + 1, iy,     iz + 1, fx1, fy,  fz1);
        const n011 = gradDot3(ix,     iy + 1, iz + 1, fx,  fy1, fz1);
        const n111 = gradDot3(ix + 1, iy + 1, iz + 1, fx1, fy1, fz1);

        const nx00 = n000 + (n100 - n000) * ux;
        const nx10 = n010 + (n110 - n010) * ux;
        const nx01 = n001 + (n101 - n001) * ux;
        const nx11 = n011 + (n111 - n011) * ux;
        const nxy0 = nx00 + (nx10 - nx00) * uy;
        const nxy1 = nx01 + (nx11 - nx01) * uy;
        return nxy0 + (nxy1 - nxy0) * uz;
    }

    function fbm3(px, py, pz, octaves) {
        let sum = 0.0, amp = 0.5, norm = 0.0;
        let x = px, y = py, z = pz;
        for (let i = 0; i < octaves; i++) {
            sum += amp * gradientNoise3(x, y, z);
            norm += amp;
            amp *= 0.5;
            // Fixed orthonormal rotation + shift
            const nx = (0.00 * x + 0.80 * y + 0.60 * z) * 2.03 + 17.13;
            const ny = (-0.80 * x + 0.36 * y - 0.48 * z) * 2.03 - 3.71;
            const nz = (-0.60 * x - 0.48 * y + 0.64 * z) * 2.03 + 5.29;
            x = nx; y = ny; z = nz;
        }
        return sum / norm;
    }

    function ridged3(px, py, pz, octaves) {
        let sum = 0.0, amp = 0.5, weight = 1.0, norm = 0.0;
        let x = px, y = py, z = pz;
        for (let i = 0; i < octaves; i++) {
            const g = gradientNoise3(x, y, z) * 1.32;
            // C-infinity smooth sharp arête crest (tight eps = 0.0055 avoids pillowy domes and C0 zippering)
            let n = Math.max(0.0, 1.0 - Math.sqrt(g * g + 0.0055));
            n *= n;
            sum += amp * n * weight;
            norm += amp;
            weight = Math.min(Math.max(n * 1.95, 0.0), 1.0);
            amp *= 0.5;
            const nx = (0.00 * x + 0.80 * y + 0.60 * z) * 2.07 + 11.31;
            const ny = (-0.80 * x + 0.36 * y - 0.48 * z) * 2.07 + 7.19;
            const nz = (-0.60 * x - 0.48 * y + 0.64 * z) * 2.07 - 15.93;
            x = nx; y = ny; z = nz;
        }
        return sum / norm;
    }

    function smoothstep(a, b, x) {
        const t = Math.min(Math.max((x - a) / (b - a), 0.0), 1.0);
        return t * t * (3.0 - 2.0 * t);
    }

    // Canonical cube-sphere height from unit direction (dx, dy, dz).
    // Includes global ridged ranges + a dramatic hero alpine divide spanning cube-edge (+X/+Y) and corner (+X/+Y/+Z).
    function sampleHeightSphere(dx, dy, dz) {
        const wx = dx * 2.4 + 0.45 * fbm3(dx * 2.8 + 3.1, dy * 2.8 - 1.7, dz * 2.8 + 5.4, 3);
        const wy = dy * 2.4 + 0.45 * fbm3(dx * 2.8 - 4.2, dy * 2.8 + 6.3, dz * 2.8 - 2.8, 3);
        const wz = dz * 2.4 + 0.45 * fbm3(dx * 2.8 + 7.5, dy * 2.8 + 2.1, dz * 2.8 - 6.1, 3);

        const continent = fbm3(wx * 0.85, wy * 0.85, wz * 0.85, 4);
        const uplift = smoothstep(-0.18, 0.44, continent);

        const mainRidges = ridged3(wx * 2.15, wy * 2.15, wz * 2.15, 5);
        const spurRibs = ridged3(dx * 10.5 + 1.2, dy * 10.5 - 2.4, dz * 10.5 + 0.8, 4);
        const fineCrags = ridged3(dx * 22.0 - 3.1, dy * 22.0 + 1.9, dz * 22.0 - 0.7, 3);

        // Hero alpine snow-ridge divide crossing cube edge (+X,+Y) and cube corner (1,1,1) cleanly in 3D space
        const dividePlane = (dx - dy) * 0.70710678 + 0.16 * fbm3(dx * 5.8, dy * 5.8, dz * 5.8, 3);
        const heroMask = smoothstep(0.20, 0.78, dz * 0.6 + 0.55 * (dx + dy) * 0.7071);
        const heroSpine = Math.exp(-(dividePlane * dividePlane) / 0.0065) * heroMask;
        const heroCrest = heroSpine * (5.6 + 4.4 * ridged3(dx * 8.2, dy * 8.2, dz * 8.2, 4));

        const base = -2.6 + 2.5 * continent;
        const mountains = uplift * (0.7 + 11.2 * Math.pow(mainRidges, 1.45))
                        + (0.28 + 0.72 * uplift) * (2.6 * spurRibs + 0.95 * fineCrags);
        return base + mountains + heroCrest;
    }

    // Flat mode height function (world xz in [-FLAT_HALF_SIZE, FLAT_HALF_SIZE]).
    // Sinuous alpine divide crosses x = 0 and z = 0 patch seams cleanly.
    function sampleHeightFlat(wx, wz) {
        const sx = wx * 0.022;
        const sz = wz * 0.022;
        const spineX = 14.0 * Math.sin(wz * 0.032) + 5.5 * Math.sin(wz * 0.079);
        const d = wx - spineX;
        const flankWidth = 34.0 - 11.0 * smoothstep(-4.0, 4.0, d);
        const flank = Math.exp(-(Math.sqrt(d * d + 2.2) - 1.48324) / flankWidth);
        const crest = 10.2 + 2.8 * Math.sin(wz * 0.025) + 2.2 * gradientNoise3(wz * 0.048, 1.3, 4.7);

        const warp = 0.58 * fbm3(sx + 2.1, 0.37, sz - 1.4, 3);
        const ridges = ridged3(sx * 1.75 + warp, 0.71, sz * 1.75 - warp, 5);
        const ribs = ridged3(wx * 0.058, 1.15, wz * 0.058, 4);
        const buttress = ridged3(wx * 0.13 - 2.3, 0.42, wz * 0.13 + 1.7, 3);
        const valley = smoothstep(20.0, 105.0, Math.abs(d)) * (2.2 + 10.5 * Math.pow(ridges, 1.45));
        return -1.9 + crest * flank + valley + (0.65 + 2.2 * flank) * ribs + (0.35 + 0.9 * flank) * buttress + 1.6 * fbm3(sx, 0.25, sz, 3);
    }

    // ---- Cross-Face Quadtree Addressing & 2:1 Balancing ----
    function stepCell(mode, face, level, ix, iy, dx, dy) {
        const n = 1 << level;
        const nx = ix + dx;
        const ny = iy + dy;
        if (nx >= 0 && nx < n && ny >= 0 && ny < n) {
            return { face, ix: nx, iy: ny };
        }
        if (mode === 0) return null; // Flat domain ends at border

        const xOut = nx < 0 || nx >= n;
        const yOut = ny < 0 || ny >= n;
        if (xOut && yOut) {
            // Cube corner: only 3 faces meet here, no 4th diagonal neighbor exists.
            return null;
        }

        const F = CUBE_FACES[face];
        const step = 2.0 / n;
        let outDirX = 0, outDirY = 0, outDirZ = 0;
        let uEdge, vEdge;
        if (nx < 0) {
            outDirX = -F.U[0]; outDirY = -F.U[1]; outDirZ = -F.U[2];
            uEdge = -1.0;
            vEdge = -1.0 + (ny + 0.5) * step;
        } else if (nx >= n) {
            outDirX = F.U[0]; outDirY = F.U[1]; outDirZ = F.U[2];
            uEdge = 1.0;
            vEdge = -1.0 + (ny + 0.5) * step;
        } else if (ny < 0) {
            outDirX = -F.V[0]; outDirY = -F.V[1]; outDirZ = -F.V[2];
            uEdge = -1.0 + (nx + 0.5) * step;
            vEdge = -1.0;
        } else {
            outDirX = F.V[0]; outDirY = F.V[1]; outDirZ = F.V[2];
            uEdge = -1.0 + (nx + 0.5) * step;
            vEdge = 1.0;
        }

        const otherFace = faceVecMatch(outDirX, outDirY, outDirZ);
        const OF = CUBE_FACES[otherFace];
        // Shared edge midpoint minus half a step along F.N moves 0.5 cells inside otherFace.
        const px = F.N[0] + uEdge * F.U[0] + vEdge * F.V[0] - 0.5 * step * F.N[0];
        const py = F.N[1] + uEdge * F.U[1] + vEdge * F.V[1] - 0.5 * step * F.N[1];
        const pz = F.N[2] + uEdge * F.U[2] + vEdge * F.V[2] - 0.5 * step * F.N[2];

        const ou = dot3(px, py, pz, OF.U[0], OF.U[1], OF.U[2]);
        const ov = dot3(px, py, pz, OF.V[0], OF.V[1], OF.V[2]);
        const ox = Math.min(Math.max(Math.floor((ou + 1.0) * 0.5 * n), 0), n - 1);
        const oy = Math.min(Math.max(Math.floor((ov + 1.0) * 0.5 * n), 0), n - 1);
        return { face: otherFace, ix: ox, iy: oy };
    }

    function createNode(face, level, ix, iy) {
        return {
            face,
            level,
            ix,
            iy,
            children: null,
            neighbors: null, // 4 edges, each { slots: [nodeA, nodeB], minLod }
            cornerLods: [level, level, level, level],
            edgeLods: [level, level, level, level],
            stitchMask: 0,
            cubeEdgeMask: 0,
            key: `${face}:${level}:${ix}:${iy}`,
        };
    }

    function splitNode(node) {
        if (node.children) return node.children;
        const l = node.level + 1;
        const x2 = node.ix * 2;
        const y2 = node.iy * 2;
        node.children = [
            createNode(node.face, l, x2,     y2),     // SW
            createNode(node.face, l, x2 + 1, y2),     // SE
            createNode(node.face, l, x2,     y2 + 1), // NW
            createNode(node.face, l, x2 + 1, y2 + 1), // NE
        ];
        return node.children;
    }

    // Locate the active leaf covering (face, level, ix, iy).
    function findLeaf(roots, face, level, ix, iy) {
        let cur = roots[face];
        for (let b = level - 1; b >= 0; b--) {
            if (!cur.children) return cur;
            const cx = (ix >> b) & 1;
            const cy = (iy >> b) & 1;
            cur = cur.children[cy * 2 + cx];
        }
        return cur;
    }

    // Locate the active node at exact `level` (or coarser leaf if not subdivided to `level`).
    function findNodeAtOrAbove(roots, face, level, ix, iy) {
        let cur = roots[face];
        for (let b = level - 1; b >= 0; b--) {
            if (!cur.children) return cur;
            const cx = (ix >> b) & 1;
            const cy = (iy >> b) & 1;
            cur = cur.children[cy * 2 + cx];
        }
        return cur;
    }

    function nodeCenterAndRadius(mode, node) {
        const n = 1 << node.level;
        const step = 2.0 / n;
        const u0 = -1.0 + node.ix * step, u1 = u0 + step;
        const v0 = -1.0 + node.iy * step, v1 = v0 + step;
        const uc = 0.5 * (u0 + u1), vc = 0.5 * (v0 + v1);
        if (mode === 0) {
            const wx = uc * FLAT_HALF_SIZE;
            const wz = -vc * FLAT_HALF_SIZE;
            const wy = sampleHeightFlat(wx, wz);
            const halfW = step * 0.5 * FLAT_HALF_SIZE;
            return { cx: wx, cy: wy, cz: wz, size: halfW * 2.0, radius: halfW * 1.45 + 6.0 };
        }
        const [dx, dy, dz] = cubePointToSphereDir(node.face, uc, vc);
        const h = sampleHeightSphere(dx, dy, dz);
        const r = PLANET_RADIUS + h;
        const [d00x, d00y, d00z] = cubePointToSphereDir(node.face, u0, v0);
        const [d11x, d11y, d11z] = cubePointToSphereDir(node.face, u1, v1);
        const chord = Math.hypot(d11x - d00x, d11y - d00y, d11z - d00z) * PLANET_RADIUS;
        return { cx: dx * r, cy: dy * r, cz: dz * r, size: chord * 0.75, radius: chord * 0.55 + 8.0 };
    }

    function collectLeaves(roots, out) {
        for (let f = 0; f < roots.length; f++) {
            const stack = [roots[f]];
            while (stack.length) {
                const cur = stack.pop();
                if (!cur.children) {
                    out.push(cur);
                } else {
                    for (let c = 0; c < 4; c++) stack.push(cur.children[c]);
                }
            }
        }
    }

    // 2:1 balance pass (inspired by kenjinp/hello-terrain balance2to1.ts).
    function balanceQuadtree(mode, roots) {
        const queue = [];
        collectLeaves(roots, queue);
        const inQueue = new Set(queue);

        while (queue.length > 0) {
            const leaf = queue.pop();
            inQueue.delete(leaf);
            if (leaf.children) continue; // Already split

            for (let dir = 0; dir < 4; dir++) {
                const [dx, dy] = EDGE_DIRS[dir];
                const nb = stepCell(mode, leaf.face, leaf.level, leaf.ix, leaf.iy, dx, dy);
                if (!nb) continue;
                const neighbor = findLeaf(roots, nb.face, leaf.level, nb.ix, nb.iy);
                if (neighbor && neighbor.level < leaf.level - 1) {
                    const kids = splitNode(neighbor);
                    for (let c = 0; c < 4; c++) {
                        if (!inQueue.has(kids[c])) {
                            queue.push(kids[c]);
                            inQueue.add(kids[c]);
                        }
                    }
                    // Re-check leaf in case neighbor was >2 levels coarser
                    if (!inQueue.has(leaf)) {
                        queue.push(leaf);
                        inQueue.add(leaf);
                    }
                }
            }
        }
    }

    // Shared edge midpoint in 3D/world space for resolving 2 finer child slots on any neighbor (including across cube edges).
    function edgeMidpointWorld(mode, face, level, ix, iy, dir) {
        const n = 1 << level;
        const step = 2.0 / n;
        const u0 = -1.0 + ix * step;
        const v0 = -1.0 + iy * step;
        let u = u0 + 0.5 * step, v = v0 + 0.5 * step;
        if (dir === 0) u = u0;
        else if (dir === 1) u = u0 + step;
        else if (dir === 2) v = v0;
        else v = v0 + step;
        if (mode === 0) return [u * FLAT_HALF_SIZE, 0.0, -v * FLAT_HALF_SIZE];
        const F = CUBE_FACES[face];
        return [
            F.N[0] + u * F.U[0] + v * F.V[0],
            F.N[1] + u * F.U[1] + v * F.V[1],
            F.N[2] + u * F.U[2] + v * F.V[2],
        ];
    }

    function cornerWorldCoord(mode, face, level, ix, iy, cornerIdx) {
        const n = 1 << level;
        const step = 2.0 / n;
        const u = -1.0 + (ix + (cornerIdx & 1)) * step;
        const v = -1.0 + (iy + (cornerIdx >> 1)) * step;
        if (mode === 0) return [u * FLAT_HALF_SIZE, 0.0, -v * FLAT_HALF_SIZE];
        const F = CUBE_FACES[face];
        return [
            F.N[0] + u * F.U[0] + v * F.V[0],
            F.N[1] + u * F.U[1] + v * F.V[1],
            F.N[2] + u * F.U[2] + v * F.V[2],
        ];
    }

    // Resolve explicit 2 neighbor slots per edge & corner LODs after balancing.
    function resolveNeighborsAndSeams(mode, roots) {
        const leaves = [];
        collectLeaves(roots, leaves);

        for (let i = 0; i < leaves.length; i++) {
            const leaf = leaves[i];
            const n = 1 << leaf.level;
            leaf.cubeEdgeMask = (mode === 1)
                ? ((leaf.ix === 0 ? 1 : 0) |
                   (leaf.ix === n - 1 ? 2 : 0) |
                   (leaf.iy === 0 ? 4 : 0) |
                   (leaf.iy === n - 1 ? 8 : 0))
                : 0;
            leaf.neighbors = [null, null, null, null];
            leaf.edgeLods = [leaf.level, leaf.level, leaf.level, leaf.level];
            leaf.stitchMask = 0;

            for (let dir = 0; dir < 4; dir++) {
                const [dx, dy] = EDGE_DIRS[dir];
                const nb = stepCell(mode, leaf.face, leaf.level, leaf.ix, leaf.iy, dx, dy);
                if (!nb) {
                    leaf.neighbors[dir] = { slots: [null, null], minLod: leaf.level };
                    continue;
                }
                const node = findNodeAtOrAbove(roots, nb.face, leaf.level, nb.ix, nb.iy);
                if (!node.children) {
                    // Same or coarser LOD: both neighbor slots hold the single neighbor leaf
                    leaf.neighbors[dir] = { slots: [node, node], minLod: node.level };
                    leaf.edgeLods[dir] = node.level;
                    if (node.level < leaf.level) {
                        leaf.stitchMask |= (1 << dir);
                    }
                } else {
                    // Finer neighbor (level + 1): find the 2 children touching leaf's edge `dir`.
                    // Pick the two children whose centers are closest to leaf's edge midpoint.
                    const mid = edgeMidpointWorld(mode, leaf.face, leaf.level, leaf.ix, leaf.iy, dir);
                    const scored = [];
                    for (let c = 0; c < 4; c++) {
                        const child = node.children[c];
                        const cn = 1 << child.level;
                        const cStep = 2.0 / cn;
                        const cu = -1.0 + (child.ix + 0.5) * cStep;
                        const cv = -1.0 + (child.iy + 0.5) * cStep;
                        let cw;
                        if (mode === 0) {
                            cw = [cu * FLAT_HALF_SIZE, 0.0, -cv * FLAT_HALF_SIZE];
                        } else {
                            const CF = CUBE_FACES[child.face];
                            cw = [
                                CF.N[0] + cu * CF.U[0] + cv * CF.V[0],
                                CF.N[1] + cu * CF.U[1] + cv * CF.V[1],
                                CF.N[2] + cu * CF.U[2] + cv * CF.V[2],
                            ];
                        }
                        const d2 = (cw[0] - mid[0]) ** 2 + (cw[1] - mid[1]) ** 2 + (cw[2] - mid[2]) ** 2;
                        scored.push({ child, d2 });
                    }
                    scored.sort((a, b) => a.d2 - b.d2);
                    const s0 = scored[0].child;
                    const s1 = scored[1].child;
                    // Order slots consistently relative to corner 0 vs corner 1 of this edge
                    leaf.neighbors[dir] = { slots: [s0, s1], minLod: Math.min(s0.level, s1.level) };
                    leaf.edgeLods[dir] = Math.min(s0.level, s1.level);
                }
            }
        }

        // Compute minimum LOD across all patches sharing each of the 4 corners (for continuous corner normals).
        for (let i = 0; i < leaves.length; i++) {
            const leaf = leaves[i];
            leaf.cornerLods = [leaf.level, leaf.level, leaf.level, leaf.level];
            // Corner 0 = SW (edges W=0, S=2), 1 = SE (E=1, S=2), 2 = NW (W=0, N=3), 3 = NE (E=1, N=3)
            const edgePairs = [[0, 2], [1, 2], [0, 3], [1, 3]];
            for (let c = 0; c < 4; c++) {
                let minLod = leaf.level;
                const cPos = cornerWorldCoord(mode, leaf.face, leaf.level, leaf.ix, leaf.iy, c);
                for (let ei = 0; ei < 2; ei++) {
                    const nbInfo = leaf.neighbors[edgePairs[c][ei]];
                    for (let s = 0; s < 2; s++) {
                        const slot = nbInfo.slots[s];
                        if (!slot) continue;
                        if (slot.level <= leaf.level) {
                            minLod = Math.min(minLod, slot.level);
                        } else {
                            // Finer slot only touches corner `c` if one of its 4 corners matches `cPos`
                            let touches = false;
                            for (let sc = 0; sc < 4; sc++) {
                                const scPos = cornerWorldCoord(mode, slot.face, slot.level, slot.ix, slot.iy, sc);
                                if (Math.abs(scPos[0] - cPos[0]) + Math.abs(scPos[1] - cPos[1]) + Math.abs(scPos[2] - cPos[2]) < 1e-9) {
                                    touches = true;
                                    break;
                                }
                            }
                            if (touches) minLod = Math.min(minLod, slot.level);
                        }
                    }
                }
                // Also check diagonal neighbor across corner `c` (if not a 3-face cube corner)
                const [dx, dy] = CORNER_DIAG[c];
                const diag = stepCell(mode, leaf.face, leaf.level, leaf.ix, leaf.iy, dx, dy);
                if (diag) {
                    const dLeaf = findLeaf(roots, diag.face, leaf.level, diag.ix, diag.iy);
                    if (dLeaf) minLod = Math.min(minLod, dLeaf.level);
                }
                leaf.cornerLods[c] = minLod;
            }
        }
        return leaves;
    }

    // ---- 16-Variant Stitched Index Buffer Builder ----
    // Uses 2x2 macro-quads around center vertex C = (x0+1, y0+1) on stitched perimeter blocks,
    // cleanly skipping odd perimeter vertices on coarse-neighbor edges with zero T-junctions.
    function buildStitchedIndices(stitchMask) {
        const indices = [];
        const V = VERTS_PER_ROW;
        const half = GRID_SIZE >> 1;

        for (let my = 0; my < half; my++) {
            const y0 = my * 2;
            for (let mx = 0; mx < half; mx++) {
                const x0 = mx * 2;
                const sW = mx === 0 && (stitchMask & 1) !== 0;
                const sE = mx === half - 1 && (stitchMask & 2) !== 0;
                const sS = my === 0 && (stitchMask & 4) !== 0;
                const sN = my === half - 1 && (stitchMask & 8) !== 0;

                if (!sW && !sE && !sS && !sN) {
                    // Standard 4 fine quads (8 CCW triangles)
                    for (let qy = 0; qy < 2; qy++) {
                        const y = y0 + qy;
                        for (let qx = 0; qx < 2; qx++) {
                            const x = x0 + qx;
                            const i00 = y * V + x;
                            const i10 = y * V + (x + 1);
                            const i01 = (y + 1) * V + x;
                            const i11 = (y + 1) * V + (x + 1);
                            indices.push(i00, i10, i11, i00, i11, i01);
                        }
                    }
                } else {
                    const center = (y0 + 1) * V + (x0 + 1);
                    const ring = [
                        y0 * V + x0,                 // 0: SW
                        ...(sS ? [] : [y0 * V + x0 + 1]),         // 1: S mid
                        y0 * V + x0 + 2,             // 2: SE
                        ...(sE ? [] : [(y0 + 1) * V + x0 + 2]),   // 3: E mid
                        (y0 + 2) * V + x0 + 2,       // 4: NE
                        ...(sN ? [] : [(y0 + 2) * V + x0 + 1]),   // 5: N mid
                        (y0 + 2) * V + x0,           // 6: NW
                        ...(sW ? [] : [(y0 + 1) * V + x0]),       // 7: W mid
                    ];
                    for (let k = 0; k < ring.length; k++) {
                        indices.push(center, ring[k], ring[(k + 1) % ring.length]);
                    }
                }
            }
        }
        return new Uint16Array(indices);
    }

    // ---- Canonical Patch Mesh Builder (Position + Repaired Seamless Normals) ----
    function canonicalSphereNormal(dx, dy, dz, angularStep) {
        // Basis depends ONLY on unit direction (dx, dy, dz) so all faces share identical tangent axes.
        let ux = 0, uy = 1, uz = 0;
        if (Math.abs(dy) > 0.9) { ux = 1; uy = 0; uz = 0; }
        // T1 = normalize(cross(up, d))
        let t1x = uy * dz - uz * dy;
        let t1y = uz * dx - ux * dz;
        let t1z = ux * dy - uy * dx;
        const l1 = 1.0 / (Math.hypot(t1x, t1y, t1z) || 1.0);
        t1x *= l1; t1y *= l1; t1z *= l1;
        // T2 = cross(d, T1)
        const t2x = dy * t1z - dz * t1y;
        const t2y = dz * t1x - dx * t1z;
        const t2z = dx * t1y - dy * t1x;

        const h0 = sampleHeightSphere(dx, dy, dz);

        function ptAt(sx, sy, sz) {
            const inv = 1.0 / (Math.hypot(sx, sy, sz) || 1.0);
            const ndx = sx * inv, ndy = sy * inv, ndz = sz * inv;
            const r = PLANET_RADIUS + sampleHeightSphere(ndx, ndy, ndz);
            return [r * ndx, r * ndy, r * ndz];
        }

        const p1p = ptAt(dx + angularStep * t1x, dy + angularStep * t1y, dz + angularStep * t1z);
        const p1m = ptAt(dx - angularStep * t1x, dy - angularStep * t1y, dz - angularStep * t1z);
        const p2p = ptAt(dx + angularStep * t2x, dy + angularStep * t2y, dz + angularStep * t2z);
        const p2m = ptAt(dx - angularStep * t2x, dy - angularStep * t2y, dz - angularStep * t2z);

        // cross(P_t1, P_t2): since T1 x T2 = d (because T2 = d x T1 -> T1 x (d x T1) = d),
        // cross(p1p - p1m, p2p - p2m) points outward along +d!
        const ax = p1p[0] - p1m[0], ay = p1p[1] - p1m[1], az = p1p[2] - p1m[2];
        const bx = p2p[0] - p2m[0], by = p2p[1] - p2m[1], bz = p2p[2] - p2m[2];
        let nx = ay * bz - az * by;
        let ny = az * bx - ax * bz;
        let nz = ax * by - ay * bx;
        const len = 1.0 / (Math.hypot(nx, ny, nz) || 1.0);
        nx *= len; ny *= len; nz *= len;
        if (nx * dx + ny * dy + nz * dz < 0.0) {
            nx = -nx; ny = -ny; nz = -nz;
        }
        return [nx, ny, nz, h0];
    }

    function canonicalFlatNormal(wx, wz, step) {
        const h0 = sampleHeightFlat(wx, wz);
        const hx = sampleHeightFlat(wx + step, wz) - sampleHeightFlat(wx - step, wz);
        const hz = sampleHeightFlat(wx, wz + step) - sampleHeightFlat(wx, wz - step);
        const inv = 1.0 / (Math.hypot(-hx, 2.0 * step, -hz) || 1.0);
        return [-hx * inv, 2.0 * step * inv, -hz * inv, h0];
    }

    function buildPatchGeometry(mode, patch) {
        const N = GRID_SIZE;
        const V = VERTS_PER_ROW;
        const nCells = 1 << patch.level;
        const cellSpan = 2.0 / nCells;
        const u0 = -1.0 + patch.ix * cellSpan;
        const u1 = -1.0 + (patch.ix + 1) * cellSpan;
        const v0 = -1.0 + patch.iy * cellSpan;
        const v1 = -1.0 + (patch.iy + 1) * cellSpan;

        // Exact origin at patch center in float64 for RTE rendering
        const uc = 0.5 * (u0 + u1), vc = 0.5 * (v0 + v1);
        let origX, origY, origZ;
        if (mode === 0) {
            origX = uc * FLAT_HALF_SIZE;
            origZ = -vc * FLAT_HALF_SIZE;
            origY = sampleHeightFlat(origX, origZ);
        } else {
            const [cdx, cdy, cdz] = cubePointToSphereDir(patch.face, uc, vc);
            const r = PLANET_RADIUS + sampleHeightSphere(cdx, cdy, cdz);
            origX = cdx * r; origY = cdy * r; origZ = cdz * r;
        }

        // Precompute (N+3)x(N+3) world positions for fast interior normals
        const pad = V + 2;
        const gridPos = new Float64Array(pad * pad * 3);
        const dirs = mode === 1 ? new Float64Array(V * V * 3) : null;

        for (let gj = -1; gj <= N + 1; gj++) {
            const tv = gj / N;
            const v = gj === 0 ? v0 : (gj === N ? v1 : v0 + (v1 - v0) * tv);
            for (let gi = -1; gi <= N + 1; gi++) {
                const tu = gi / N;
                const u = gi === 0 ? u0 : (gi === N ? u1 : u0 + (u1 - u0) * tu);
                const gIdx = ((gj + 1) * pad + (gi + 1)) * 3;
                if (mode === 0) {
                    const wx = u * FLAT_HALF_SIZE;
                    const wz = -v * FLAT_HALF_SIZE;
                    gridPos[gIdx] = wx;
                    gridPos[gIdx + 1] = sampleHeightFlat(wx, wz);
                    gridPos[gIdx + 2] = wz;
                } else {
                    const [dx, dy, dz] = cubePointToSphereDir(patch.face, u, v);
                    const r = PLANET_RADIUS + sampleHeightSphere(dx, dy, dz);
                    gridPos[gIdx] = r * dx;
                    gridPos[gIdx + 1] = r * dy;
                    gridPos[gIdx + 2] = r * dz;
                    if (gi >= 0 && gi <= N && gj >= 0 && gj <= N) {
                        const dIdx = (gj * V + gi) * 3;
                        dirs[dIdx] = dx;
                        dirs[dIdx + 1] = dy;
                        dirs[dIdx + 2] = dz;
                    }
                }
            }
        }

        // Stride: 8 floats per vertex [lx, ly, lz, nx, ny, nz, u, v]
        const verts = new Float32Array(V * V * 8);
        const worldPos64 = new Float64Array(V * V * 3);
        const normals64 = new Float64Array(V * V * 3);

        for (let j = 0; j < V; j++) {
            for (let i = 0; i < V; i++) {
                const vIdx = j * V + i;
                const gIdx = ((j + 1) * pad + (i + 1)) * 3;
                const wx = gridPos[gIdx], wy = gridPos[gIdx + 1], wz = gridPos[gIdx + 2];
                worldPos64[vIdx * 3] = wx;
                worldPos64[vIdx * 3 + 1] = wy;
                worldPos64[vIdx * 3 + 2] = wz;

                const onW = i === 0, onE = i === N, onS = j === 0, onN = j === N;
                const onBoundary = onW || onE || onS || onN;

                let nx, ny, nz;
                if (!onBoundary) {
                    const xp = ((j + 1) * pad + (i + 2)) * 3;
                    const xm = ((j + 1) * pad + i) * 3;
                    const yp = ((j + 2) * pad + (i + 1)) * 3;
                    const ym = (j * pad + (i + 1)) * 3;
                    const ax = gridPos[xp] - gridPos[xm];
                    const ay = gridPos[xp + 1] - gridPos[xm + 1];
                    const az = gridPos[xp + 2] - gridPos[xm + 2];
                    const bx = gridPos[yp] - gridPos[ym];
                    const by = gridPos[yp + 1] - gridPos[ym + 1];
                    const bz = gridPos[yp + 2] - gridPos[ym + 2];
                    // Both flat (+X x -Z = +Y) and cube-sphere (U x V = +N) are right-handed outward!
                    nx = ay * bz - az * by;
                    ny = az * bx - ax * bz;
                    nz = ax * by - ay * bx;
                    const inv = 1.0 / (Math.hypot(nx, ny, nz) || 1.0);
                    nx *= inv; ny *= inv; nz *= inv;
                } else {
                    // Boundary vertex: determine effective LOD across touching edges/corners
                    let effLod = patch.level;
                    if (onW && onS) effLod = patch.cornerLods[0];
                    else if (onE && onS) effLod = patch.cornerLods[1];
                    else if (onW && onN) effLod = patch.cornerLods[2];
                    else if (onE && onN) effLod = patch.cornerLods[3];
                    else if (onW) effLod = Math.min(patch.level, patch.edgeLods[0]);
                    else if (onE) effLod = Math.min(patch.level, patch.edgeLods[1]);
                    else if (onS) effLod = Math.min(patch.level, patch.edgeLods[2]);
                    else if (onN) effLod = Math.min(patch.level, patch.edgeLods[3]);

                    if (mode === 0) {
                        const step = (2.0 * FLAT_HALF_SIZE / (1 << effLod)) / N;
                        const cn = canonicalFlatNormal(wx, wz, step);
                        nx = cn[0]; ny = cn[1]; nz = cn[2];
                    } else {
                        // Angular step scaled to match effective LOD grid resolution cleanly
                        const stepAng = (1.55 / (1 << effLod)) / N;
                        const dIdx = vIdx * 3;
                        const cn = canonicalSphereNormal(dirs[dIdx], dirs[dIdx + 1], dirs[dIdx + 2], stepAng);
                        nx = cn[0]; ny = cn[1]; nz = cn[2];
                    }
                }

                normals64[vIdx * 3] = nx;
                normals64[vIdx * 3 + 1] = ny;
                normals64[vIdx * 3 + 2] = nz;
            }
        }

        // Enforce exact midpoint position & normal on odd vertices of stitched edges (in addition to stitched index buffer)
        const st = patch.stitchMask;
        function snapOdd(idx, idxA, idxB) {
            const p = idx * 3, a = idxA * 3, b = idxB * 3;
            worldPos64[p]     = 0.5 * (worldPos64[a]     + worldPos64[b]);
            worldPos64[p + 1] = 0.5 * (worldPos64[a + 1] + worldPos64[b + 1]);
            worldPos64[p + 2] = 0.5 * (worldPos64[a + 2] + worldPos64[b + 2]);
            let nx = normals64[a] + normals64[b];
            let ny = normals64[a + 1] + normals64[b + 1];
            let nz = normals64[a + 2] + normals64[b + 2];
            const inv = 1.0 / (Math.hypot(nx, ny, nz) || 1.0);
            normals64[p] = nx * inv;
            normals64[p + 1] = ny * inv;
            normals64[p + 2] = nz * inv;
        }
        if (st & 1) for (let j = 1; j < N; j += 2) snapOdd(j * V, (j - 1) * V, (j + 1) * V);
        if (st & 2) for (let j = 1; j < N; j += 2) snapOdd(j * V + N, (j - 1) * V + N, (j + 1) * V + N);
        if (st & 4) for (let i = 1; i < N; i += 2) snapOdd(i, i - 1, i + 1);
        if (st & 8) for (let i = 1; i < N; i += 2) snapOdd(N * V + i, N * V + i - 1, N * V + i + 1);

        for (let j = 0; j < V; j++) {
            for (let i = 0; i < V; i++) {
                const vIdx = j * V + i;
                const o = vIdx * 8;
                const p = vIdx * 3;
                verts[o]     = worldPos64[p]     - origX;
                verts[o + 1] = worldPos64[p + 1] - origY;
                verts[o + 2] = worldPos64[p + 2] - origZ;
                verts[o + 3] = normals64[p];
                verts[o + 4] = normals64[p + 1];
                verts[o + 5] = normals64[p + 2];
                verts[o + 6] = i / N;
                verts[o + 7] = j / N;
            }
        }

        return {
            origin: [origX, origY, origZ],
            verts,
            worldPos64,
            normals64,
        };
    }

    // ---- Matrix & Camera Math (Float64 -> Float32) ----
    function mat4Perspective(fovYRad, aspect, near, far) {
        const f = 1.0 / Math.tan(0.5 * fovYRad);
        const nf = 1.0 / (near - far);
        return new Float32Array([
            f / aspect, 0, 0, 0,
            0, f, 0, 0,
            0, 0, (far + near) * nf, -1,
            0, 0, (2 * far * near) * nf, 0,
        ]);
    }

    // Rotation-only lookAt matrix (translation is handled by RTE uPatchOffset = patchOrigin - camPos).
    function mat4ViewRotation(pos, target, upHint) {
        let fx = target[0] - pos[0], fy = target[1] - pos[1], fz = target[2] - pos[2];
        const fl = 1.0 / (Math.hypot(fx, fy, fz) || 1.0);
        fx *= fl; fy *= fl; fz *= fl;

        let sx = fy * upHint[2] - fz * upHint[1];
        let sy = fz * upHint[0] - fx * upHint[2];
        let sz = fx * upHint[1] - fy * upHint[0];
        let sl = Math.hypot(sx, sy, sz);
        if (sl < 1e-6) {
            const altUp = Math.abs(fy) < 0.9 ? [0, 1, 0] : [1, 0, 0];
            sx = fy * altUp[2] - fz * altUp[1];
            sy = fz * altUp[0] - fx * altUp[2];
            sz = fx * altUp[1] - fy * altUp[0];
            sl = Math.hypot(sx, sy, sz) || 1.0;
        }
        sx /= sl; sy /= sl; sz /= sl;

        const ux = sy * fz - sz * fy;
        const uy = sz * fx - sx * fz;
        const uz = sx * fy - sy * fx;

        return new Float32Array([
            sx, ux, -fx, 0,
            sy, uy, -fy, 0,
            sz, uz, -fz, 0,
            0,  0,   0,  1,
        ]);
    }

    function mat4Mul(a, b) {
        const out = new Float32Array(16);
        for (let c = 0; c < 4; c++) {
            for (let r = 0; r < 4; r++) {
                out[c * 4 + r] =
                    a[0 * 4 + r] * b[c * 4 + 0] +
                    a[1 * 4 + r] * b[c * 4 + 1] +
                    a[2 * 4 + r] * b[c * 4 + 2] +
                    a[3 * 4 + r] * b[c * 4 + 3];
            }
        }
        return out;
    }

    function mat4Invert(m) {
        const inv = new Float32Array(16);
        inv[0] = m[5]*m[10]*m[15] - m[5]*m[11]*m[14] - m[9]*m[6]*m[15] + m[9]*m[7]*m[14] + m[13]*m[6]*m[11] - m[13]*m[7]*m[10];
        inv[4] = -m[4]*m[10]*m[15] + m[4]*m[11]*m[14] + m[8]*m[6]*m[15] - m[8]*m[7]*m[14] - m[12]*m[6]*m[11] + m[12]*m[7]*m[10];
        inv[8] = m[4]*m[9]*m[15] - m[4]*m[11]*m[13] - m[8]*m[5]*m[15] + m[8]*m[7]*m[13] + m[12]*m[5]*m[11] - m[12]*m[7]*m[9];
        inv[12] = -m[4]*m[9]*m[14] + m[4]*m[10]*m[13] + m[8]*m[5]*m[14] - m[8]*m[6]*m[13] - m[12]*m[5]*m[10] + m[12]*m[6]*m[9];
        inv[1] = -m[1]*m[10]*m[15] + m[1]*m[11]*m[14] + m[9]*m[2]*m[15] - m[9]*m[3]*m[14] - m[13]*m[2]*m[11] + m[13]*m[3]*m[10];
        inv[5] = m[0]*m[10]*m[15] - m[0]*m[11]*m[14] - m[8]*m[2]*m[15] + m[8]*m[3]*m[14] + m[12]*m[2]*m[11] - m[12]*m[3]*m[10];
        inv[9] = -m[0]*m[9]*m[15] + m[0]*m[11]*m[13] + m[8]*m[1]*m[15] - m[8]*m[3]*m[13] - m[12]*m[1]*m[11] + m[12]*m[3]*m[9];
        inv[13] = m[0]*m[9]*m[14] - m[0]*m[10]*m[13] - m[8]*m[1]*m[14] + m[8]*m[2]*m[13] + m[12]*m[1]*m[10] - m[12]*m[2]*m[9];
        inv[2] = m[1]*m[6]*m[15] - m[1]*m[7]*m[14] - m[5]*m[2]*m[15] + m[5]*m[3]*m[14] + m[13]*m[2]*m[7] - m[13]*m[3]*m[6];
        inv[6] = -m[0]*m[6]*m[15] + m[0]*m[7]*m[14] + m[4]*m[2]*m[15] - m[4]*m[3]*m[14] - m[12]*m[2]*m[7] + m[12]*m[3]*m[6];
        inv[10] = m[0]*m[5]*m[15] - m[0]*m[7]*m[13] - m[4]*m[1]*m[15] + m[4]*m[3]*m[13] + m[12]*m[1]*m[7] - m[12]*m[3]*m[5];
        inv[14] = -m[0]*m[5]*m[14] + m[0]*m[6]*m[13] + m[4]*m[1]*m[14] - m[4]*m[2]*m[13] - m[12]*m[1]*m[6] + m[12]*m[2]*m[5];
        inv[3] = -m[1]*m[6]*m[11] + m[1]*m[7]*m[10] + m[5]*m[2]*m[11] - m[5]*m[3]*m[10] - m[9]*m[2]*m[7] + m[9]*m[3]*m[6];
        inv[7] = m[0]*m[6]*m[11] - m[0]*m[7]*m[10] - m[4]*m[2]*m[11] + m[4]*m[3]*m[10] + m[8]*m[2]*m[7] - m[8]*m[3]*m[6];
        inv[11] = -m[0]*m[5]*m[11] + m[0]*m[7]*m[9] + m[4]*m[1]*m[11] - m[4]*m[3]*m[9] - m[8]*m[1]*m[7] + m[8]*m[3]*m[5];
        inv[15] = m[0]*m[5]*m[10] - m[0]*m[6]*m[9] - m[4]*m[1]*m[10] + m[4]*m[2]*m[9] + m[8]*m[1]*m[6] - m[8]*m[2]*m[5];
        const det = m[0]*inv[0] + m[1]*inv[4] + m[2]*inv[8] + m[3]*inv[12];
        const invDet = det ? 1.0 / det : 1.0;
        for (let i = 0; i < 16; i++) inv[i] *= invDet;
        return inv;
    }

    function normalize3(v) {
        const inv = 1.0 / (Math.hypot(v[0], v[1], v[2]) || 1.0);
        return [v[0] * inv, v[1] * inv, v[2] * inv];
    }

    function surfacePointSphere(dx, dy, dz, altOffset) {
        const d = normalize3([dx, dy, dz]);
        const r = PLANET_RADIUS + sampleHeightSphere(d[0], d[1], d[2]) + altOffset;
        return [d[0] * r, d[1] * r, d[2] * r];
    }

    function getPresetCamera(mode, preset, time, yawOffset, pitchOffset, distScale) {
        if (mode === 0) {
            // Flat mode presets
            if (preset === 'orbit') {
                const ang = 0.46 + yawOffset;
                const dist = 112.0 * distScale;
                return {
                    pos: [Math.sin(ang) * dist, 36.0 + pitchOffset * 20.0, -Math.cos(ang) * dist],
                    target: [-4.0, 5.5, 24.0],
                    up: [0, 1, 0],
                };
            }
            if (preset === 'cube-edge') {
                // Straddle x = 0 center quadtree seam at low oblique angle
                return {
                    pos: [2.5 + yawOffset * 25.0, 26.0 + pitchOffset * 10.0, -58.0 * distScale],
                    target: [0.0, 8.0, 10.0],
                    up: [0, 1, 0],
                };
            }
            if (preset === 'cube-corner') {
                // Center quadtree 4-way corner at (0, 0)
                return {
                    pos: [24.0 + yawOffset * 20.0, 32.0 + pitchOffset * 10.0, -34.0 * distScale],
                    target: [0.0, 6.0, 0.0],
                    up: [0, 1, 0],
                };
            }
            if (preset === 'mid-altitude') {
                return {
                    pos: [42.0 + yawOffset * 25.0, 34.0 + pitchOffset * 10.0, -76.0 * distScale],
                    target: [0.0, 7.0, 12.0],
                    up: [0, 1, 0],
                };
            }
            if (preset === 'sweep') {
                const u = 0.5 - 0.5 * Math.cos(time * 0.45);
                const pos = [
                    15.0 + (1.0 - u) * 75.0 + yawOffset * 18.0,
                    16.0 + (1.0 - u) * 70.0 + pitchOffset * 10.0,
                    -28.0 - (1.0 - u) * 110.0,
                ];
                pos[1] = Math.max(pos[1], sampleHeightFlat(pos[0], pos[2]) + 4.5);
                return { pos, target: [0.0, 8.5, 16.0], up: [0, 1, 0] };
            }
            // ground-ridge: low dramatic view crossing the central alpine divide at x = 0
            const gx = 15.0 + yawOffset * 14.0;
            const gz = -27.0 * distScale;
            const gy = Math.max(sampleHeightFlat(gx, gz) + 6.5, 16.5 + pitchOffset * 8.0);
            return {
                pos: [gx, gy, gz],
                target: [-2.0, sampleHeightFlat(0.0, 12.0) + 1.5, 14.0],
                up: [0, 1, 0],
            };
        }

        // Cube-sphere mode presets
        if (preset === 'orbit') {
            const ang = 0.62 + yawOffset;
            const elev = 0.48 + pitchOffset * 0.5;
            const r = 560.0 * distScale;
            const pos = [
                r * Math.cos(elev) * Math.cos(ang),
                r * Math.sin(elev),
                r * Math.cos(elev) * Math.sin(ang),
            ];
            return { pos, target: [0, 0, 0], up: [0, 1, 0] };
        }
        if (preset === 'cube-edge') {
            // Directly overlooking (+X / +Y) cube edge ridge at mid-low altitude
            const edgeDir = normalize3([1.0, 1.0, 0.34]);
            const camDir = normalize3([1.06 + yawOffset * 0.3, 0.86 + pitchOffset * 0.25, -0.08]);
            const pos = surfacePointSphere(camDir[0], camDir[1], camDir[2], 24.0 * distScale);
            const target = surfacePointSphere(edgeDir[0], edgeDir[1], edgeDir[2], 1.5);
            return { pos, target, up: camDir };
        }
        if (preset === 'cube-corner') {
            // Oblique ridge view across the 3-face (+X, +Y, +Z) cube corner at (1, 1, 1) toward the horizon
            const camDir = normalize3([1.22 + yawOffset * 0.25, 0.78 + pitchOffset * 0.25, 0.62]);
            const targetDir = normalize3([0.62, 0.72, 0.88]);
            const pos = surfacePointSphere(camDir[0], camDir[1], camDir[2], 17.5 * distScale);
            const target = surfacePointSphere(targetDir[0], targetDir[1], targetDir[2], 2.0);
            return { pos, target, up: camDir };
        }
        if (preset === 'mid-altitude') {
            const camDir = normalize3([0.82 + yawOffset * 0.3, 0.72 + pitchOffset * 0.25, 0.18]);
            const lookDir = normalize3([0.66, 0.68, 0.52]);
            const pos = surfacePointSphere(camDir[0], camDir[1], camDir[2], 46.0 * distScale);
            const target = surfacePointSphere(lookDir[0], lookDir[1], lookDir[2], 0.0);
            return { pos, target, up: camDir };
        }
        if (preset === 'sweep') {
            // Smooth orbit -> cube-edge -> cube-corner -> ground ridge trajectory
            const s = 0.5 - 0.5 * Math.cos(time * 0.42);
            const alt = 340.0 * Math.pow(1.0 - s, 2.4) + 7.5;
            const dir = normalize3([
                0.78 + 0.14 * s + yawOffset * 0.2,
                0.62 + 0.18 * s + pitchOffset * 0.2,
                0.28 + 0.34 * s,
            ]);
            const pos = surfacePointSphere(dir[0], dir[1], dir[2], alt);
            const lookDir = normalize3([0.65, 0.65, 0.56]);
            const target = s < 0.35
                ? [0, 0, 0]
                : surfacePointSphere(lookDir[0], lookDir[1], lookDir[2], 0.5);
            return { pos, target, up: s < 0.35 ? [0, 1, 0] : dir };
        }
        // ground-ridge: crisp alpine cornice ridge crossing (+X / +Y) face seam near (1, 1, 0.6)
        const gDir = normalize3([0.78 + yawOffset * 0.12, 0.72 + pitchOffset * 0.12, 0.42]);
        const tDir = normalize3([0.62, 0.62, 0.54]);
        const pos = surfacePointSphere(gDir[0], gDir[1], gDir[2], 6.5 * distScale);
        const target = surfacePointSphere(tDir[0], tDir[1], tDir[2], 1.8);
        return { pos, target, up: gDir };
    }

    // ---- WebGL2 Mesh Terrain Renderer ----
    function createTerrainRenderer(gl, sources) {
        const GRID = GRID_SIZE;
        const V = VERTS_PER_ROW;

        function compileShader(type, code) {
            const sh = gl.createShader(type);
            gl.shaderSource(sh, code);
            gl.compileShader(sh);
            if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) {
                const msg = gl.getShaderInfoLog(sh);
                gl.deleteShader(sh);
                throw new Error('Terrain shader compile failed: ' + msg);
            }
            return sh;
        }

        function linkProgram(vertSrc, fragSrc) {
            const p = gl.createProgram();
            const vs = compileShader(gl.VERTEX_SHADER, vertSrc);
            const fs = compileShader(gl.FRAGMENT_SHADER, fragSrc);
            gl.attachShader(p, vs);
            gl.attachShader(p, fs);
            gl.linkProgram(p);
            gl.deleteShader(vs);
            gl.deleteShader(fs);
            if (!gl.getProgramParameter(p, gl.LINK_STATUS)) {
                const msg = gl.getProgramInfoLog(p);
                gl.deleteProgram(p);
                throw new Error('Terrain program link failed: ' + msg);
            }
            return p;
        }

        const skyProgram = linkProgram(sources.skyVert, sources.skyFrag);
        const terrainProgram = linkProgram(sources.terrainVert, sources.terrainFrag);

        // Cache all 16 stitched index buffers once
        const indexBuffers = [];
        const indexCounts = new Int32Array(16);
        for (let m = 0; m < 16; m++) {
            const idx = buildStitchedIndices(m);
            indexCounts[m] = idx.length;
            const ibo = gl.createBuffer();
            gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ibo);
            gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, idx, gl.STATIC_DRAW);
            indexBuffers.push(ibo);
        }

        const skyVao = gl.createVertexArray();

        const locSky = {
            uInvViewProjRot: gl.getUniformLocation(skyProgram, 'uInvViewProjRot'),
            uCamPos: gl.getUniformLocation(skyProgram, 'uCamPos'),
            uSunDir: gl.getUniformLocation(skyProgram, 'uSunDir'),
            uPlanetRadius: gl.getUniformLocation(skyProgram, 'uPlanetRadius'),
            uTime: gl.getUniformLocation(skyProgram, 'uTime'),
            EXPOSURE: gl.getUniformLocation(skyProgram, 'EXPOSURE'),
            uMode: gl.getUniformLocation(skyProgram, 'uMode'),
            uDebugMode: gl.getUniformLocation(skyProgram, 'uDebugMode'),
            uLightMode: gl.getUniformLocation(skyProgram, 'uLightMode'),
        };

        const locTer = {
            uViewProjRot: gl.getUniformLocation(terrainProgram, 'uViewProjRot'),
            uPatchOffset: gl.getUniformLocation(terrainProgram, 'uPatchOffset'),
            uPatchOrigin: gl.getUniformLocation(terrainProgram, 'uPatchOrigin'),
            uCamPos: gl.getUniformLocation(terrainProgram, 'uCamPos'),
            uSunDir: gl.getUniformLocation(terrainProgram, 'uSunDir'),
            uPlanetRadius: gl.getUniformLocation(terrainProgram, 'uPlanetRadius'),
            uTime: gl.getUniformLocation(terrainProgram, 'uTime'),
            EXPOSURE: gl.getUniformLocation(terrainProgram, 'EXPOSURE'),
            SNOW_LINE: gl.getUniformLocation(terrainProgram, 'SNOW_LINE'),
            SUN_ELEVATION: gl.getUniformLocation(terrainProgram, 'SUN_ELEVATION'),
            SUN_AZIMUTH: gl.getUniformLocation(terrainProgram, 'SUN_AZIMUTH'),
            uGridSize: gl.getUniformLocation(terrainProgram, 'uGridSize'),
            uMode: gl.getUniformLocation(terrainProgram, 'uMode'),
            uDebugMode: gl.getUniformLocation(terrainProgram, 'uDebugMode'),
            uLightMode: gl.getUniformLocation(terrainProgram, 'uLightMode'),
            uLevel: gl.getUniformLocation(terrainProgram, 'uLevel'),
            uFace: gl.getUniformLocation(terrainProgram, 'uFace'),
            uStitchMask: gl.getUniformLocation(terrainProgram, 'uStitchMask'),
            uEdgeLods: gl.getUniformLocation(terrainProgram, 'uEdgeLods'),
            uEdgeMasks: gl.getUniformLocation(terrainProgram, 'uEdgeMasks'),
        };

        const state = {
            mode: 1, // 0 = flat, 1 = sphere
            freezeLOD: false,
            preset: 'orbit',
            debugMode: 0,
            lightMode: 0, // 0 default, 1 grazing, 2 sweep
            forceLodPattern: null, // null | 'checker-edges' | 'corner-mismatch'
            customCamera: null,
            yawOffset: 0,
            pitchOffset: 0,
            distScale: 1.0,
            time: 0.0,
            exposure: 1.15,
            snowLine: 4.2,
            sunElevation: 0.28,
            sunAzimuth: 0.85,
        };

        // Cached patches keyed by full topological descriptor (mode, face, level, ix, iy, stitchMask, edgeLods, cornerLods)
        const gpuCache = new Map();
        let activeRoots = [];
        let activeLeaves = [];
        let lastCam = { pos: [0, 0, 560], target: [0, 0, 0], up: [0, 1, 0] };
        let lastFrameStats = { drawMs: 0, patchCount: 0, triangleCount: 0, vertexCount: 0 };

        function patchCacheKey(mode, leaf) {
            return `${mode}|${leaf.key}|${leaf.stitchMask}|${leaf.edgeLods.join(',')}|${leaf.cornerLods.join(',')}`;
        }

        function getOrBuildPatchGPU(mode, leaf) {
            const cKey = patchCacheKey(mode, leaf);
            let entry = gpuCache.get(cKey);
            if (entry) {
                entry.lastUsed = frameCounter;
                return entry;
            }
            const geom = buildPatchGeometry(mode, leaf);
            const vbo = gl.createBuffer();
            gl.bindBuffer(gl.ARRAY_BUFFER, vbo);
            gl.bufferData(gl.ARRAY_BUFFER, geom.verts, gl.STATIC_DRAW);

            const vao = gl.createVertexArray();
            gl.bindVertexArray(vao);
            gl.bindBuffer(gl.ARRAY_BUFFER, vbo);
            gl.enableVertexAttribArray(0);
            gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 32, 0);
            gl.enableVertexAttribArray(1);
            gl.vertexAttribPointer(1, 3, gl.FLOAT, false, 32, 12);
            gl.enableVertexAttribArray(2);
            gl.vertexAttribPointer(2, 2, gl.FLOAT, false, 32, 24);
            gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, indexBuffers[leaf.stitchMask]);
            gl.bindVertexArray(null);

            entry = {
                vao,
                vbo,
                origin: geom.origin,
                worldPos64: geom.worldPos64,
                normals64: geom.normals64,
                lastUsed: frameCounter,
            };
            gpuCache.set(cKey, entry);
            return entry;
        }

        let frameCounter = 0;

        function pruneGpuCache() {
            if (gpuCache.size <= 700) return;
            for (const [k, entry] of gpuCache.entries()) {
                if (frameCounter - entry.lastUsed > 40) {
                    gl.deleteVertexArray(entry.vao);
                    gl.deleteBuffer(entry.vbo);
                    gpuCache.delete(k);
                }
            }
        }

        function buildQuadtreeForCamera(camPos) {
            const roots = [];
            const numRoots = state.mode === 0 ? 1 : 6;
            const maxLod = state.mode === 0 ? MAX_LOD_FLAT : MAX_LOD_SPHERE;
            for (let f = 0; f < numRoots; f++) {
                roots.push(createNode(f, 0, 0, 0));
            }

            if (state.forceLodPattern === 'checker-edges') {
                // Faces 0,1 (±X) -> level 3; faces 2,3 (±Y) -> level 2; faces 4,5 (±Z) -> checkerboard level 2/3.
                // Guarantees differing 2:1 balanced LODs across ALL 12 cube edges and ALL 8 cube corners!
                for (let f = 0; f < numRoots; f++) {
                    const k1 = splitNode(roots[f]);
                    for (let c = 0; c < 4; c++) {
                        const k2 = splitNode(k1[c]);
                        if (f === 0 || f === 1) {
                            for (let d = 0; d < 4; d++) splitNode(k2[d]);
                        } else if (f === 4 || f === 5) {
                            for (let d = 0; d < 4; d++) {
                                const node = k2[d];
                                if (((node.ix + node.iy) & 1) === 0) splitNode(node);
                            }
                        }
                    }
                }
            } else {
                // Priority-queue style breadth-first LOD refinement around camera
                const camLen = Math.hypot(camPos[0], camPos[1], camPos[2]) || 1.0;
                const camDirX = camPos[0] / camLen, camDirY = camPos[1] / camLen, camDirZ = camPos[2] / camLen;
                const camAlt = state.mode === 1 ? Math.max(camLen - PLANET_RADIUS, 0.0) : camPos[1];
                let leafBudget = numRoots;
                const candidates = [...roots];
                while (candidates.length > 0 && leafBudget < MAX_PATCHES) {
                    // Pick highest screen error candidate first
                    let bestIdx = -1, bestScore = 0;
                    for (let i = 0; i < candidates.length; i++) {
                        const node = candidates[i];
                        if (node.level >= maxLod) continue;
                        const b = nodeCenterAndRadius(state.mode, node);
                        const dist = Math.max(Math.hypot(camPos[0] - b.cx, camPos[1] - b.cy, camPos[2] - b.cz) - b.radius, 1.5);
                        const bLen = Math.hypot(b.cx, b.cy, b.cz) || 1.0;
                        const facing = (b.cx * camDirX + b.cy * camDirY + b.cz * camDirZ) / bLen;
                        // Ensure level 2 globally, and level 3 on visible orbit hemisphere & limb for smooth planetary silhouette
                        const forceOrbitLimb = state.mode === 1 && camAlt > 120.0 && node.level === 2 && facing > -0.25;
                        const forceMin = node.level < 2 || forceOrbitLimb;
                        const score = forceMin ? (1000.0 + b.size) : (b.size / dist);
                        const threshold = forceMin ? 0.0 : SPLIT_RATIO;
                        if (score > threshold && score > bestScore) {
                            bestScore = score;
                            bestIdx = i;
                        }
                    }
                    if (bestIdx < 0) break;
                    const chosen = candidates.splice(bestIdx, 1)[0];
                    const kids = splitNode(chosen);
                    leafBudget += 3;
                    for (let c = 0; c < 4; c++) candidates.push(kids[c]);
                }
            }

            balanceQuadtree(state.mode, roots);
            const leaves = resolveNeighborsAndSeams(state.mode, roots);
            activeRoots = roots;
            activeLeaves = leaves;
        }

        function computeSunDir() {
            if (state.lightMode === 1) {
                // Grazing raking light across the ridges
                return state.mode === 1
                    ? normalize3([-0.55, 0.82, -0.14])
                    : normalize3([0.88, 0.18, 0.44]);
            }
            if (state.lightMode === 2) {
                // Deterministic animated grazing sweep
                const a = state.time * 0.75;
                return state.mode === 1
                    ? normalize3([Math.cos(a) * 0.85, 0.42 + 0.25 * Math.sin(a * 0.5), Math.sin(a) * 0.85])
                    : normalize3([Math.cos(a), 0.22 + 0.14 * Math.sin(a), Math.sin(a)]);
            }
            const el = state.sunElevation;
            const az = state.sunAzimuth;
            return normalize3([Math.cos(el) * Math.cos(az), Math.sin(el), Math.cos(el) * Math.sin(az)]);
        }

        function render(timeSec, params) {
            frameCounter++;
            state.time = timeSec;
            if (params) {
                if (typeof params.EXPOSURE === 'number') state.exposure = params.EXPOSURE;
                if (typeof params.SNOW_LINE === 'number') state.snowLine = params.SNOW_LINE;
                if (typeof params.SUN_ELEVATION === 'number') state.sunElevation = params.SUN_ELEVATION;
                if (typeof params.SUN_AZIMUTH === 'number') state.sunAzimuth = params.SUN_AZIMUTH;
            }

            const t0 = performance.now();
            const cam = state.customCamera
                ? state.customCamera
                : getPresetCamera(state.mode, state.preset, state.time, state.yawOffset, state.pitchOffset, state.distScale);
            lastCam = cam;

            if (!state.freezeLOD || activeLeaves.length === 0) {
                buildQuadtreeForCamera(cam.pos);
            }

            const w = gl.canvas.width, h = gl.canvas.height;
            const aspect = w / Math.max(h, 1);
            const camDist = state.mode === 1 ? Math.max(Math.hypot(...cam.pos) - PLANET_RADIUS, 1.0) : Math.max(cam.pos[1], 1.0);
            const near = Math.max(0.25, Math.min(camDist * 0.02, 2.0));
            const far = state.mode === 1 ? 1600.0 : 800.0;
            const proj = mat4Perspective(46 * Math.PI / 180, aspect, near, far);
            const viewRot = mat4ViewRotation(cam.pos, cam.target, cam.up);
            const viewProjRot = mat4Mul(proj, viewRot);
            const invViewProjRot = mat4Invert(viewProjRot);
            const sunDir = computeSunDir();

            gl.bindFramebuffer(gl.FRAMEBUFFER, null);
            gl.viewport(0, 0, w, h);
            gl.clearColor(0.0, 0.0, 0.0, 1.0);
            gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

            // 1. Sky / space / atmospheric backdrop
            gl.disable(gl.DEPTH_TEST);
            gl.depthMask(false);
            gl.disable(gl.CULL_FACE);
            gl.useProgram(skyProgram);
            gl.uniformMatrix4fv(locSky.uInvViewProjRot, false, invViewProjRot);
            gl.uniform3fv(locSky.uCamPos, cam.pos);
            gl.uniform3fv(locSky.uSunDir, sunDir);
            gl.uniform1f(locSky.uPlanetRadius, PLANET_RADIUS);
            gl.uniform1f(locSky.uTime, state.time);
            gl.uniform1f(locSky.EXPOSURE, state.exposure);
            gl.uniform1i(locSky.uMode, state.mode);
            gl.uniform1i(locSky.uDebugMode, state.debugMode);
            gl.uniform1i(locSky.uLightMode, state.lightMode);
            gl.bindVertexArray(skyVao);
            gl.drawArrays(gl.TRIANGLES, 0, 3);

            // 2. Terrain mesh patches (with RTE uPatchOffset)
            gl.enable(gl.DEPTH_TEST);
            gl.depthMask(true);
            gl.depthFunc(gl.LEQUAL);
            gl.enable(gl.CULL_FACE);
            gl.cullFace(gl.BACK);
            gl.frontFace(gl.CCW);

            gl.useProgram(terrainProgram);
            gl.uniformMatrix4fv(locTer.uViewProjRot, false, viewProjRot);
            gl.uniform3fv(locTer.uCamPos, cam.pos);
            gl.uniform3fv(locTer.uSunDir, sunDir);
            gl.uniform1f(locTer.uPlanetRadius, PLANET_RADIUS);
            gl.uniform1f(locTer.uTime, state.time);
            gl.uniform1f(locTer.EXPOSURE, state.exposure);
            gl.uniform1f(locTer.SNOW_LINE, state.snowLine);
            gl.uniform1f(locTer.SUN_ELEVATION, state.sunElevation);
            gl.uniform1f(locTer.SUN_AZIMUTH, state.sunAzimuth);
            gl.uniform1f(locTer.uGridSize, GRID);
            gl.uniform1i(locTer.uMode, state.mode);
            gl.uniform1i(locTer.uDebugMode, state.debugMode);
            gl.uniform1i(locTer.uLightMode, state.lightMode);

            let totalTris = 0;
            let visiblePatches = 0;
            // Extract 6 clip-space frustum planes from viewProjRot (evaluated in camera-relative coordinates)
            const m = viewProjRot;
            const planes = [
                [m[3] + m[0], m[7] + m[4], m[11] + m[8],  m[15] + m[12]], // left
                [m[3] - m[0], m[7] - m[4], m[11] - m[8],  m[15] - m[12]], // right
                [m[3] + m[1], m[7] + m[5], m[11] + m[9],  m[15] + m[13]], // bottom
                [m[3] - m[1], m[7] - m[5], m[11] - m[9],  m[15] - m[13]], // top
                [m[3] + m[2], m[7] + m[6], m[11] + m[10], m[15] + m[14]], // near
                [m[3] - m[2], m[7] - m[6], m[11] - m[10], m[15] - m[14]], // far
            ];
            for (let p = 0; p < 6; p++) {
                const pl = planes[p];
                const inv = 1.0 / (Math.hypot(pl[0], pl[1], pl[2]) || 1.0);
                pl[0] *= inv; pl[1] *= inv; pl[2] *= inv; pl[3] *= inv;
            }

            for (let i = 0; i < activeLeaves.length; i++) {
                const leaf = activeLeaves[i];
                const b = nodeCenterAndRadius(state.mode, leaf);
                const rx = b.cx - cam.pos[0], ry = b.cy - cam.pos[1], rz = b.cz - cam.pos[2];
                const boundR = b.radius * 1.15;
                let culled = false;
                for (let p = 0; p < 6; p++) {
                    const pl = planes[p];
                    if (pl[0] * rx + pl[1] * ry + pl[2] * rz + pl[3] < -boundR) {
                        culled = true;
                        break;
                    }
                }
                if (culled) continue;

                const gpu = getOrBuildPatchGPU(state.mode, leaf);
                const offX = gpu.origin[0] - cam.pos[0];
                const offY = gpu.origin[1] - cam.pos[1];
                const offZ = gpu.origin[2] - cam.pos[2];

                gl.uniform3f(locTer.uPatchOffset, offX, offY, offZ);
                gl.uniform3fv(locTer.uPatchOrigin, gpu.origin);
                gl.uniform1i(locTer.uLevel, leaf.level);
                gl.uniform1i(locTer.uFace, leaf.face);
                gl.uniform1i(locTer.uStitchMask, leaf.stitchMask);
                gl.uniform4i(locTer.uEdgeLods, leaf.edgeLods[0], leaf.edgeLods[1], leaf.edgeLods[2], leaf.edgeLods[3]);
                gl.uniform4i(locTer.uEdgeMasks, leaf.cubeEdgeMask, 0, 0, 0);

                gl.bindVertexArray(gpu.vao);
                const cnt = indexCounts[leaf.stitchMask];
                gl.drawElements(gl.TRIANGLES, cnt, gl.UNSIGNED_SHORT, 0);
                totalTris += cnt / 3;
                visiblePatches++;
            }
            gl.bindVertexArray(null);
            gl.disable(gl.CULL_FACE);
            gl.disable(gl.DEPTH_TEST);
            pruneGpuCache();

            lastFrameStats = {
                drawMs: performance.now() - t0,
                patchCount: visiblePatches,
                totalPatches: activeLeaves.length,
                triangleCount: totalTris,
                vertexCount: visiblePatches * V * V,
            };
        }

        // ---- Topology & Seam Geometry Verification API ----
        function getTopologyReport() {
            const violations = [];
            let edgesChecked = 0;
            const cubeEdgeSet = new Set();
            const cubeCornerSet = new Set();

            for (let i = 0; i < activeLeaves.length; i++) {
                const leaf = activeLeaves[i];
                for (let dir = 0; dir < 4; dir++) {
                    const nb = leaf.neighbors[dir];
                    for (let s = 0; s < 2; s++) {
                        const slot = nb.slots[s];
                        if (!slot) continue;
                        edgesChecked++;
                        const diff = Math.abs(leaf.level - slot.level);
                        if (diff > 1) {
                            violations.push({ a: leaf.key, b: slot.key, diff });
                        }
                        if (state.mode === 1 && slot.face !== leaf.face) {
                            const pair = [leaf.face, slot.face].sort().join('-');
                            cubeEdgeSet.add(pair);
                        }
                    }
                }
                if (state.mode === 1) {
                    const n = 1 << leaf.level;
                    if (leaf.ix === 0 && leaf.iy === 0) cubeCornerSet.add(cornerKey(leaf.face, -1, -1));
                    if (leaf.ix === n - 1 && leaf.iy === 0) cubeCornerSet.add(cornerKey(leaf.face, 1, -1));
                    if (leaf.ix === 0 && leaf.iy === n - 1) cubeCornerSet.add(cornerKey(leaf.face, -1, 1));
                    if (leaf.ix === n - 1 && leaf.iy === n - 1) cubeCornerSet.add(cornerKey(leaf.face, 1, 1));
                }
            }

            return {
                mode: state.mode === 0 ? 'flat' : 'sphere',
                freezeLOD: state.freezeLOD,
                patchCount: activeLeaves.length,
                balanced: violations.length === 0,
                balanceViolations: violations,
                edgesChecked,
                cubeEdgesCovered: cubeEdgeSet.size,
                cubeCornersCovered: cubeCornerSet.size,
                patches: activeLeaves.map(l => ({
                    key: l.key,
                    face: l.face,
                    level: l.level,
                    ix: l.ix,
                    iy: l.iy,
                    stitchMask: l.stitchMask,
                    edgeLods: [...l.edgeLods],
                    cornerLods: [...l.cornerLods],
                    cubeEdgeMask: l.cubeEdgeMask,
                    neighborSlots: l.neighbors.map(n => n.slots.map(s => s ? s.key : null)),
                })),
            };
        }

        function cornerKey(face, u, v) {
            const F = CUBE_FACES[face];
            const x = F.N[0] + u * F.U[0] + v * F.V[0];
            const y = F.N[1] + u * F.U[1] + v * F.V[1];
            const z = F.N[2] + u * F.U[2] + v * F.V[2];
            return `${x},${y},${z}`;
        }

        function measureSeamDeltas() {
            // Ensure GPU cache entries exist for every active leaf
            const leafGeoms = new Map();
            for (let i = 0; i < activeLeaves.length; i++) {
                const leaf = activeLeaves[i];
                leafGeoms.set(leaf.key, getOrBuildPatchGPU(state.mode, leaf));
            }

            let maxEdgePosDelta = 0.0;
            let maxEdgeNormalAngleDeg = 0.0;
            let maxCubeEdgePosDelta = 0.0;
            let maxCubeEdgeNormalAngleDeg = 0.0;
            let maxCubeCornerPosDelta = 0.0;
            let maxCubeCornerNormalAngleDeg = 0.0;
            let worstEdge = null;
            let sharedVerticesChecked = 0;
            const cubeEdgePairs = new Set();
            const cubeEdgeMismatchPairs = new Set();
            const cubeCorners = new Map();

            const V = VERTS_PER_ROW;
            const N = GRID_SIZE;

            function edgeIndices(dir) {
                const out = [];
                if (dir === 0) for (let j = 0; j < V; j++) out.push(j * V);
                else if (dir === 1) for (let j = 0; j < V; j++) out.push(j * V + N);
                else if (dir === 2) for (let i = 0; i < V; i++) out.push(i);
                else for (let i = 0; i < V; i++) out.push(N * V + i);
                return out;
            }

            function basePosOfVertex(leafNode, idx) {
                const j = Math.floor(idx / V);
                const i = idx - j * V;
                const nCells = 1 << leafNode.level;
                const span = 2.0 / nCells;
                const u = -1.0 + (leafNode.ix + i / N) * span;
                const v = -1.0 + (leafNode.iy + j / N) * span;
                if (state.mode === 0) return [u * FLAT_HALF_SIZE, -v * FLAT_HALF_SIZE, 0.0];
                const F = CUBE_FACES[leafNode.face];
                return [
                    F.N[0] + u * F.U[0] + v * F.V[0],
                    F.N[1] + u * F.U[1] + v * F.V[1],
                    F.N[2] + u * F.U[2] + v * F.V[2],
                ];
            }

            // Collect boundary vertices on each leaf and match against neighbor's shared boundary vertices
            for (let li = 0; li < activeLeaves.length; li++) {
                const leaf = activeLeaves[li];
                const gA = leafGeoms.get(leaf.key);

                // Track cube corners
                if (state.mode === 1) {
                    const n = 1 << leaf.level;
                    const corners = [
                        { cond: leaf.ix === 0 && leaf.iy === 0, u: -1, v: -1, idx: 0 },
                        { cond: leaf.ix === n - 1 && leaf.iy === 0, u: 1, v: -1, idx: N },
                        { cond: leaf.ix === 0 && leaf.iy === n - 1, u: -1, v: 1, idx: N * V },
                        { cond: leaf.ix === n - 1 && leaf.iy === n - 1, u: 1, v: 1, idx: N * V + N },
                    ];
                    for (const c of corners) {
                        if (!c.cond) continue;
                        const ck = cornerKey(leaf.face, c.u, c.v);
                        const p = c.idx * 3;
                        const sample = {
                            level: leaf.level,
                            pos: [gA.worldPos64[p], gA.worldPos64[p + 1], gA.worldPos64[p + 2]],
                            nrm: [gA.normals64[p], gA.normals64[p + 1], gA.normals64[p + 2]],
                        };
                        if (!cubeCorners.has(ck)) cubeCorners.set(ck, []);
                        cubeCorners.get(ck).push(sample);
                    }
                }

                for (let dir = 0; dir < 4; dir++) {
                    const slots = leaf.neighbors[dir].slots;
                    const isStitched = (leaf.stitchMask & (1 << dir)) !== 0;
                    const idxsA = edgeIndices(dir);

                    for (let k = 0; k < idxsA.length; k++) {
                        // On a 2:1 stitched edge, only even vertices exist in the coarse neighbor
                        if (isStitched && (k & 1) === 1) continue;
                        const ia = idxsA[k] * 3;
                        const ax = gA.worldPos64[ia], ay = gA.worldPos64[ia + 1], az = gA.worldPos64[ia + 2];
                        const nax = gA.normals64[ia], nay = gA.normals64[ia + 1], naz = gA.normals64[ia + 2];
                        const baseA = basePosOfVertex(leaf, idxsA[k]);

                        // Compare against matching shared boundary vertices on neighbor slot(s)
                        for (let s = 0; s < 2; s++) {
                            const nb = slots[s];
                            if (!nb || (s === 1 && nb === slots[0])) continue;
                            const gB = leafGeoms.get(nb.key);
                            if (!gB) continue;
                            const isCubeEdge = state.mode === 1 && nb.face !== leaf.face;
                            if (isCubeEdge) {
                                const edgeKey = [leaf.face, nb.face].sort().join('-');
                                cubeEdgePairs.add(edgeKey);
                                if (nb.level !== leaf.level) cubeEdgeMismatchPairs.add(edgeKey);
                            }

                            // Match vertex by base cube/flat coordinate (undisplaced), so height errors are never masked!
                            let bestBaseD2 = Infinity, bestIdx = -1;
                            for (let bDir = 0; bDir < 4; bDir++) {
                                const bStitched = (nb.stitchMask & (1 << bDir)) !== 0;
                                const idxsB = edgeIndices(bDir);
                                for (let bk = 0; bk < idxsB.length; bk++) {
                                    if (bStitched && (bk & 1) === 1) continue;
                                    const baseB = basePosOfVertex(nb, idxsB[bk]);
                                    const bd2 = (baseB[0] - baseA[0]) ** 2 +
                                                (baseB[1] - baseA[1]) ** 2 +
                                                (baseB[2] - baseA[2]) ** 2;
                                    if (bd2 < bestBaseD2) {
                                        bestBaseD2 = bd2;
                                        bestIdx = idxsB[bk] * 3;
                                    }
                                }
                            }

                            // Skip vertices that belong to the other half of a 2-slot finer edge
                            if (bestBaseD2 > 1e-10) continue;

                            const posDelta = Math.hypot(
                                gB.worldPos64[bestIdx] - ax,
                                gB.worldPos64[bestIdx + 1] - ay,
                                gB.worldPos64[bestIdx + 2] - az);
                            const dotN = Math.min(Math.max(
                                nax * gB.normals64[bestIdx] +
                                nay * gB.normals64[bestIdx + 1] +
                                naz * gB.normals64[bestIdx + 2],
                                -1.0), 1.0);
                            const angleDeg = Math.acos(dotN) * (180.0 / Math.PI);

                            sharedVerticesChecked++;
                            if (posDelta > maxEdgePosDelta) {
                                maxEdgePosDelta = posDelta;
                                worstEdge = { a: leaf.key, b: nb.key, posDelta, angleDeg, isCubeEdge };
                            }
                            if (angleDeg > maxEdgeNormalAngleDeg) {
                                maxEdgeNormalAngleDeg = angleDeg;
                                worstEdge = { a: leaf.key, b: nb.key, posDelta, angleDeg, isCubeEdge };
                            }
                            if (isCubeEdge) {
                                maxCubeEdgePosDelta = Math.max(maxCubeEdgePosDelta, posDelta);
                                maxCubeEdgeNormalAngleDeg = Math.max(maxCubeEdgeNormalAngleDeg, angleDeg);
                            }
                        }
                    }
                }
            }

            let cubeCornersWithLodDiff = 0;
            for (const samples of cubeCorners.values()) {
                const ref = samples[0];
                let minL = ref.level, maxL = ref.level;
                for (let i = 1; i < samples.length; i++) {
                    const s = samples[i];
                    minL = Math.min(minL, s.level);
                    maxL = Math.max(maxL, s.level);
                    const pd = Math.hypot(s.pos[0] - ref.pos[0], s.pos[1] - ref.pos[1], s.pos[2] - ref.pos[2]);
                    const dotN = Math.min(Math.max(
                        s.nrm[0] * ref.nrm[0] + s.nrm[1] * ref.nrm[1] + s.nrm[2] * ref.nrm[2],
                        -1.0), 1.0);
                    const ang = Math.acos(dotN) * (180.0 / Math.PI);
                    maxCubeCornerPosDelta = Math.max(maxCubeCornerPosDelta, pd);
                    maxCubeCornerNormalAngleDeg = Math.max(maxCubeCornerNormalAngleDeg, ang);
                }
                if (maxL > minL) cubeCornersWithLodDiff++;
            }

            return {
                mode: state.mode === 0 ? 'flat' : 'sphere',
                sharedVerticesChecked,
                maxEdgePosDelta,
                maxEdgeNormalAngleDeg,
                cubeEdgesTested: cubeEdgePairs.size,
                cubeEdgesWithLodDiff: cubeEdgeMismatchPairs.size,
                maxCubeEdgePosDelta,
                maxCubeEdgeNormalAngleDeg,
                cubeCornersTested: cubeCorners.size,
                cubeCornersWithLodDiff,
                maxCubeCornerPosDelta,
                maxCubeCornerNormalAngleDeg,
                worstEdge,
            };
        }

        function setState(opts) {
            if (!opts) return;
            if (opts.mode !== undefined) {
                state.mode = (opts.mode === 'flat' || opts.mode === 0) ? 0 : 1;
            }
            if (opts.freezeLOD !== undefined) state.freezeLOD = Boolean(opts.freezeLOD);
            if (opts.preset !== undefined) state.preset = String(opts.preset);
            if (opts.debugMode !== undefined) state.debugMode = Number(opts.debugMode);
            if (opts.lightMode !== undefined) {
                if (opts.lightMode === 'grazing') state.lightMode = 1;
                else if (opts.lightMode === 'sweep') state.lightMode = 2;
                else state.lightMode = Number(opts.lightMode) || 0;
            }
            if (opts.forceLodPattern !== undefined) state.forceLodPattern = opts.forceLodPattern;
            if (opts.customCamera !== undefined) state.customCamera = opts.customCamera;
            if (opts.time !== undefined) state.time = Number(opts.time);
            if (opts.yawOffset !== undefined) state.yawOffset = Number(opts.yawOffset);
            if (opts.pitchOffset !== undefined) state.pitchOffset = Number(opts.pitchOffset);
            if (opts.distScale !== undefined) state.distScale = Number(opts.distScale);
            if (opts.exposure !== undefined) state.exposure = Number(opts.exposure);
            if (opts.snowLine !== undefined) state.snowLine = Number(opts.snowLine);
            if (opts.sunElevation !== undefined) state.sunElevation = Number(opts.sunElevation);
            if (opts.sunAzimuth !== undefined) state.sunAzimuth = Number(opts.sunAzimuth);
            if (!state.freezeLOD) {
                const cam = state.customCamera
                    ? state.customCamera
                    : getPresetCamera(state.mode, state.preset, state.time, state.yawOffset, state.pitchOffset, state.distScale);
                buildQuadtreeForCamera(cam.pos);
            }
        }

        function dispose() {
            for (const entry of gpuCache.values()) {
                gl.deleteVertexArray(entry.vao);
                gl.deleteBuffer(entry.vbo);
            }
            gpuCache.clear();
            for (const ibo of indexBuffers) gl.deleteBuffer(ibo);
            gl.deleteVertexArray(skyVao);
            gl.deleteProgram(skyProgram);
            gl.deleteProgram(terrainProgram);
        }

        const dbg = gl.getExtension('WEBGL_debug_renderer_info');
        const rendererInfo = dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);

        return {
            program: terrainProgram,
            state,
            render,
            setState,
            dispose,
            getDebugAPI() {
                return {
                    getState: () => ({
                        mode: state.mode === 0 ? 'flat' : 'sphere',
                        freezeLOD: state.freezeLOD,
                        preset: state.preset,
                        debugMode: state.debugMode,
                        lightMode: state.lightMode,
                        forceLodPattern: state.forceLodPattern,
                        time: state.time,
                        camera: lastCam,
                        renderer: rendererInfo,
                        ...lastFrameStats,
                        minLod: activeLeaves.reduce((m, l) => Math.min(m, l.level), 99),
                        maxLod: activeLeaves.reduce((m, l) => Math.max(m, l.level), 0),
                    }),
                    setState: (opts) => {
                        setState(opts);
                        if (global.__terrainRenderHook) global.__terrainRenderHook();
                    },
                    setFreezeLOD: (v) => {
                        setState({ freezeLOD: Boolean(v) });
                    },
                    getTopology: () => getTopologyReport(),
                    measureSeamDeltas: () => measureSeamDeltas(),
                    renderNow: () => {
                        if (global.__terrainRenderHook) global.__terrainRenderHook();
                    },
                    measurePerformance: (frames = 25) => {
                        const samples = [];
                        const syncPx = new Uint8Array(4);
                        for (let i = 0; i < 4; i++) {
                            render(state.time + i * 0.016);
                            gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, syncPx);
                        }
                        for (let i = 0; i < frames; i++) {
                            const s = performance.now();
                            render(state.time + i * 0.016);
                            gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, syncPx);
                            samples.push(performance.now() - s);
                        }
                        const sorted = [...samples].sort((a, b) => a - b);
                        const p50Ms = sorted[Math.floor(sorted.length * 0.5)];
                        const p95Ms = sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * 0.95))];
                        const meanMs = samples.reduce((a, b) => a + b, 0) / samples.length;
                        return {
                            width: gl.canvas.width,
                            height: gl.canvas.height,
                            renderer: rendererInfo,
                            frames,
                            p50Ms,
                            p95Ms,
                            meanMs,
                            fps: 1000 / Math.max(meanMs, 0.001),
                            patchCount: lastFrameStats.patchCount,
                            triangleCount: lastFrameStats.triangleCount,
                        };
                    },
                };
            },
        };
    }

    global.TerrainLOD = {
        createTerrainRenderer,
        PLANET_RADIUS,
        FLAT_HALF_SIZE,
        GRID_SIZE,
    };
})(window);
