// Deterministic seeded 3D procedural tree mesh builder (trunk, articulated boughs, needle foliage clusters).
// Canonical tree sits with root at (0, 0, 0), crown top near y = 1.0, and radial extent within [-0.48, 0.48].
(function (ns) {
    function mulberry32(seed) {
        let a = (seed >>> 0) || 1;
        return function next() {
            a = (a + 0x6D2B79F5) >>> 0;
            let t = Math.imul(a ^ (a >>> 15), 1 | a);
            t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
        };
    }

    function addVec3(a, b) { return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]; }
    function subVec3(a, b) { return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]; }
    function scaleVec3(a, s) { return [a[0] * s, a[1] * s, a[2] * s]; }
    function crossVec3(a, b) {
        return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
    }
    function normVec3(a) {
        const l = Math.hypot(a[0], a[1], a[2]);
        return l > 1e-8 ? [a[0] / l, a[1] / l, a[2] / l] : [0, 1, 0];
    }

    function basisFromDir(dir) {
        const fwd = normVec3(dir);
        const ref = Math.abs(fwd[1]) < 0.92 ? [0, 1, 0] : [1, 0, 0];
        const right = normVec3(crossVec3(ref, fwd));
        const up = crossVec3(fwd, right);
        return { right, up, fwd };
    }

    /**
     * Build one canonical procedural conifer mesh from a deterministic seed.
     * Vertex stride: 13 floats
     *   pos (3), normal (3), albedo (3), meta (4: matId, windWeight, ao, thickness)
     */
    function buildTreeMesh(seed) {
        const treeSeed = seed === undefined ? 1337 : seed;
        const rng = mulberry32(treeSeed);
        const verts = [];
        const indices = [];

        const bmin = [Infinity, Infinity, Infinity];
        const bmax = [-Infinity, -Infinity, -Infinity];

        function pushVert(pos, normal, albedo, matId, windWeight, ao, thickness) {
            const idx = verts.length / 13;
            const n = normVec3(normal);
            verts.push(
                pos[0], pos[1], pos[2],
                n[0], n[1], n[2],
                albedo[0], albedo[1], albedo[2],
                matId, windWeight, ao, thickness
            );
            for (let k = 0; k < 3; k++) {
                if (pos[k] < bmin[k]) bmin[k] = pos[k];
                if (pos[k] > bmax[k]) bmax[k] = pos[k];
            }
            return idx;
        }

        function pushTri(a, b, c) {
            indices.push(a, b, c);
        }

        function pushTube(spine, radii, sides, albedoBase, aoBase, matId, windFn) {
            const ringStarts = [];
            for (let i = 0; i < spine.length; i++) {
                const p = spine[i];
                const prev = spine[Math.max(0, i - 1)];
                const next = spine[Math.min(spine.length - 1, i + 1)];
                const tangent = normVec3(subVec3(next, prev));
                const { right, up } = basisFromDir(tangent);
                const r = radii[i];
                const t = i / Math.max(1, spine.length - 1);
                const start = verts.length / 13;
                ringStarts.push(start);
                for (let s = 0; s < sides; s++) {
                    const ang = (s / sides) * Math.PI * 2;
                    const ca = Math.cos(ang), sa = Math.sin(ang);
                    const radial = addVec3(scaleVec3(right, ca), scaleVec3(up, sa));
                    const pos = addVec3(p, scaleVec3(radial, r));
                    const ao = Math.min(1, aoBase + 0.35 * t);
                    const shadeJitter = 0.88 + 0.22 * rng();
                    const col = scaleVec3(albedoBase, shadeJitter);
                    const w = windFn(pos, t);
                    pushVert(pos, radial, col, matId, w, ao, 0.95);
                }
            }
            for (let i = 0; i < spine.length - 1; i++) {
                const a0 = ringStarts[i];
                const b0 = ringStarts[i + 1];
                for (let s = 0; s < sides; s++) {
                    const sn = (s + 1) % sides;
                    pushTri(a0 + s, b0 + s, b0 + sn);
                    pushTri(a0 + s, b0 + sn, a0 + sn);
                }
            }
            const tipCenter = spine[spine.length - 1];
            const tipTangent = normVec3(subVec3(tipCenter, spine[spine.length - 2]));
            const tipIdx = pushVert(
                tipCenter, tipTangent, albedoBase, matId, windFn(tipCenter, 1.0),
                Math.min(1, aoBase + 0.35), 0.9
            );
            const lastRing = ringStarts[ringStarts.length - 1];
            for (let s = 0; s < sides; s++) {
                pushTri(lastRing + s, tipIdx, lastRing + ((s + 1) % sides));
            }
        }

        // 1. Trunk with root flare and slight organic crook
        const trunkSegs = 12;
        const trunkSpine = [];
        const trunkRadii = [];
        const crookX = (rng() - 0.5) * 0.032;
        const crookZ = (rng() - 0.5) * 0.032;
        for (let i = 0; i <= trunkSegs; i++) {
            const t = i / trunkSegs;
            const y = t * 0.96;
            const x = crookX * Math.sin(t * Math.PI * 1.15) + 0.008 * Math.sin(t * 7.0 + treeSeed);
            const z = crookZ * Math.sin(t * Math.PI * 1.15) + 0.008 * Math.cos(t * 6.0 + treeSeed);
            trunkSpine.push([x, y, z]);
            const flare = i === 0 ? 1.45 : i === 1 ? 1.12 : 1.0;
            const r = (0.044 * Math.pow(1.0 - 0.84 * t, 0.85) + 0.005) * flare;
            trunkRadii.push(r);
        }
        const barkAlbedo = [0.056, 0.036, 0.022];
        pushTube(trunkSpine, trunkRadii, 8, barkAlbedo, 0.45, 0.0, (p) => Math.pow(Math.max(0, p[1]), 1.45));

        function trunkAt(yTarget) {
            const u = Math.max(0, Math.min(1, yTarget / 0.96)) * trunkSegs;
            const i0 = Math.min(trunkSegs - 1, Math.floor(u));
            const f = u - i0;
            const p0 = trunkSpine[i0], p1 = trunkSpine[i0 + 1];
            return [
                p0[0] + (p1[0] - p0[0]) * f,
                p0[1] + (p1[1] - p0[1]) * f,
                p0[2] + (p1[2] - p0[2]) * f
            ];
        }

        function addFoliageCluster(center, dir, radius, crownFrac, radialFrac) {
            const { right, up, fwd } = basisFromDir(dir);
            const outward = normVec3([center[0], (crownFrac - 0.35) * 0.45 + 0.25, center[2]]);
            const ao = Math.min(1.0, 0.28 + 0.54 * radialFrac + 0.22 * crownFrac);
            const thickness = 0.20 + 0.24 * (1.0 - radialFrac);
            const hueVar = (rng() - 0.5) * 0.014;
            const tipGlow = 0.58 + 0.62 * radialFrac;
            const albedo = [
                Math.max(0.015, (0.036 + hueVar) * tipGlow),
                Math.max(0.030, (0.090 + 0.024 * crownFrac) * tipGlow),
                Math.max(0.012, (0.024 - hueVar * 0.5) * tipGlow)
            ];
            const windW = Math.min(1.35, Math.pow(Math.max(0, center[1]), 1.45) * (0.88 + 0.25 * radialFrac));

            const planes = [
                [right, up],
                [normVec3(addVec3(scaleVec3(right, 0.6), scaleVec3(fwd, 0.8))), up],
                [right, normVec3(addVec3(scaleVec3(up, 0.65), scaleVec3(fwd, 0.76)))]
            ];
            for (let pIdx = 0; pIdx < planes.length; pIdx++) {
                const ax = scaleVec3(planes[pIdx][0], radius);
                const ay = scaleVec3(planes[pIdx][1], radius);
                const az = scaleVec3(fwd, radius * 0.25);
                // Tapered diamond-feather needle spray: narrow stem base, wide mid-fan, pointed sunlit tip
                const pts = [
                    addVec3(center, scaleVec3(ay, -0.58)),                                     // 0: stem base
                    addVec3(center, addVec3(scaleVec3(ax,  0.92), scaleVec3(ay, -0.05))),      // 1: right wing
                    addVec3(center, addVec3(scaleVec3(ay,  0.98), scaleVec3(az,  0.45))),      // 2: pointed tip
                    addVec3(center, addVec3(scaleVec3(ax, -0.92), scaleVec3(ay, -0.05))),      // 3: left wing
                    addVec3(center, addVec3(scaleVec3(ay,  0.22), scaleVec3(az, -0.18)))       // 4: mid rib
                ];
                const ptAo = [ao * 0.65, ao * 0.96, Math.min(1.0, ao * 1.12), ao * 0.96, ao * 0.85];
                const ptAlb = [
                    scaleVec3(albedo, 0.72),
                    scaleVec3(albedo, 1.02),
                    scaleVec3(albedo, 1.24),
                    scaleVec3(albedo, 1.02),
                    scaleVec3(albedo, 0.90)
                ];
                const n0 = normVec3(addVec3(scaleVec3(outward, 0.75), scaleVec3(planes[pIdx][1], 0.25)));
                const base = verts.length / 13;
                for (let c = 0; c < 5; c++) {
                    const cornerOut = normVec3(addVec3(n0, scaleVec3(subVec3(pts[c], center), 1.3)));
                    pushVert(pts[c], cornerOut, ptAlb[c], 1.0, windW, ptAo[c], thickness);
                }
                pushTri(base + 0, base + 1, base + 4);
                pushTri(base + 1, base + 2, base + 4);
                pushTri(base + 2, base + 3, base + 4);
                pushTri(base + 3, base + 0, base + 4);
            }
        }

        // 2. Articulated whorled boughs with clear sky-gap spacing between lower tiers
        const tiers = 7;
        let azBase = rng() * Math.PI * 2;
        for (let tIdx = 0; tIdx < tiers; tIdx++) {
            const crownFrac = tIdx / (tiers - 1);
            const yBase = 0.20 + 0.66 * crownFrac;
            const origin = trunkAt(yBase);
            const boughCount = tIdx < 2 ? 4 : tIdx < 5 ? 5 : 4;
            const maxLen = (0.37 - 0.24 * Math.pow(crownFrac, 1.15)) * (0.9 + 0.2 * rng());
            azBase += 0.68 + 0.4 * rng();

            for (let b = 0; b < boughCount; b++) {
                const az = azBase + (b / boughCount) * Math.PI * 2 + (rng() - 0.5) * 0.35;
                const ca = Math.cos(az), sa = Math.sin(az);
                const len = maxLen * (0.82 + 0.32 * rng());
                const droop = -0.055 * (1.0 - crownFrac) + 0.035 * crownFrac;
                const segs = 4;
                const spine = [];
                const radii = [];
                for (let s = 0; s <= segs; s++) {
                    const f = s / segs;
                    const rOut = len * f;
                    const yOff = droop * Math.sin(f * Math.PI) + 0.045 * Math.pow(f, 2.2);
                    const swirl = (rng() - 0.5) * 0.012 * f;
                    spine.push([
                        origin[0] + ca * rOut - sa * swirl,
                        origin[1] + yOff,
                        origin[2] + sa * rOut + ca * swirl
                    ]);
                    radii.push(0.014 * (1.0 - 0.65 * crownFrac) * (1.0 - 0.72 * f) + 0.0025);
                }
                pushTube(spine, radii, 5, barkAlbedo, 0.35 + 0.2 * crownFrac, 0.0, (p, f) =>
                    Math.pow(Math.max(0, p[1]), 1.45) * (0.9 + 0.2 * f)
                );

                for (let k = 1; k <= 4; k++) {
                    const kf = 0.28 + 0.72 * (k / 4);
                    const si = Math.min(segs - 1, Math.floor(kf * segs));
                    const sf = kf * segs - si;
                    const p = [
                        spine[si][0] + (spine[si + 1][0] - spine[si][0]) * sf,
                        spine[si][1] + (spine[si + 1][1] - spine[si][1]) * sf,
                        spine[si][2] + (spine[si + 1][2] - spine[si][2]) * sf
                    ];
                    const tangent = normVec3(subVec3(spine[si + 1], spine[si]));
                    const clusterRadius = (0.068 - 0.022 * crownFrac) * (1.05 - 0.25 * kf);
                    addFoliageCluster(p, tangent, clusterRadius, crownFrac, kf);
                    if (k >= 2 && k <= 3) {
                        const sideSign = (k % 2 === 0 ? 1 : -1);
                        const latPos = [
                            p[0] + (-sa * sideSign) * clusterRadius * 0.85,
                            p[1] + 0.01 * rng(),
                            p[2] + (ca * sideSign) * clusterRadius * 0.85
                        ];
                        const latDir = normVec3([tangent[0] - sa * sideSign * 0.6, tangent[1] + 0.25, tangent[2] + ca * sideSign * 0.6]);
                        addFoliageCluster(latPos, latDir, clusterRadius * 0.82, crownFrac, kf * 0.95);
                    }
                }
            }
        }

        // 3. Crown spire clusters
        for (let s = 0; s < 5; s++) {
            const f = s / 4;
            const y = 0.86 + 0.12 * f;
            const p = trunkAt(Math.min(0.95, y));
            const ang = s * 2.39996 + rng() * 0.5;
            const off = 0.038 * (1.0 - 0.7 * f);
            const pos = [p[0] + Math.cos(ang) * off, y, p[2] + Math.sin(ang) * off];
            addFoliageCluster(pos, [Math.cos(ang) * 0.3, 0.95, Math.sin(ang) * 0.3], 0.056 * (1.0 - 0.45 * f), 1.0, 0.9);
        }

        const pad = 0.015;
        bmin[0] -= pad; bmin[1] -= pad; bmin[2] -= pad;
        bmax[0] += pad; bmax[1] += pad; bmax[2] += pad;

        const center = [
            0.5 * (bmin[0] + bmax[0]),
            0.5 * (bmin[1] + bmax[1]),
            0.5 * (bmin[2] + bmax[2])
        ];
        const halfExtents = [
            0.5 * (bmax[0] - bmin[0]),
            0.5 * (bmax[1] - bmin[1]),
            0.5 * (bmax[2] - bmin[2])
        ];
        const boundingRadius = Math.hypot(halfExtents[0], halfExtents[1], halfExtents[2]);

        return {
            seed: treeSeed,
            vertices: new Float32Array(verts),
            indices: new Uint32Array(indices),
            vertexCount: verts.length / 13,
            triangleCount: indices.length / 3,
            bmin,
            bmax,
            center,
            halfExtents,
            boundingRadius
        };
    }

    ns.mulberry32 = mulberry32;
    ns.buildTreeMesh = buildTreeMesh;
})(globalThis.ForestLOD = globalThis.ForestLOD || {});
