// Deterministic seeded 3D procedural conifer tree mesh builder.
// Canonical tree sits with root at (0, 0, 0), crown top near y = 1.0, radial extent within [-0.48, 0.48].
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

    // Estimate diffuse sky visibility once per seed, before uploading the
    // canonical mesh to both atlas and instancing paths. A Fibonacci hemisphere
    // avoids tying the baked occlusion to any particular instance yaw.
    function bakeVisibility(verts, indices) {
        const resolution = 192, views = 16, count = verts.length / 13;
        const depth = new Float32Array(resolution * resolution);
        const projected = new Float32Array(count * 3);
        const visible = new Float32Array(count);
        for (let view = 0; view < views; ++view) {
            const h = (view + 0.5) / views, a = 2.39996323 * view;
            const r = Math.sqrt(1 - h*h);
            const { right, up, fwd } = basisFromDir([r*Math.cos(a), h, r*Math.sin(a)]);
            function project(k, axis) {
                return resolution * 0.72 * (verts[k]*axis[0] + (verts[k+1] - 0.5)*axis[1] + verts[k+2]*axis[2]);
            }
            depth.fill(-Infinity);
            for (let i = 0; i < count; ++i) {
                projected[3*i] = project(13*i, right) + resolution/2;
                projected[3*i+1] = project(13*i, up) + resolution/2;
                projected[3*i+2] = project(13*i, fwd);
            }
            for (let k = 0; k < indices.length; k += 3) {
                const i = indices[k]*3, j = indices[k+1]*3, l = indices[k+2]*3;
                const x = projected[i], y = projected[i+1], z = projected[i+2];
                const bx = projected[j]-x, by = projected[j+1]-y;
                const cx = projected[l]-x, cy = projected[l+1]-y;
                const det = bx*cy-by*cx;
                if (Math.abs(det) < 1e-6) continue;
                const x0 = Math.max(0, Math.ceil(x+Math.min(0,bx,cx)));
                const x1 = Math.min(resolution-1, Math.floor(x+Math.max(0,bx,cx)));
                const y0 = Math.max(0, Math.ceil(y+Math.min(0,by,cy)));
                const y1 = Math.min(resolution-1, Math.floor(y+Math.max(0,by,cy)));
                for (let py = y0; py <= y1; ++py) for (let px = x0; px <= x1; ++px) {
                    const u = ((px-x)*cy-(py-y)*cx)/det;
                    const v = ((py-y)*bx-(px-x)*by)/det;
                    if (u < 0 || v < 0 || u+v > 1) continue;
                    const q = py*resolution + px;
                    depth[q] = Math.max(depth[q], z+u*(projected[j+2]-z)+v*(projected[l+2]-z));
                }
            }
            for (let i = 0; i < count; ++i) {
                const x = Math.round(projected[3*i]), y = Math.round(projected[3*i+1]);
                // A 1.5 texel bias keeps coplanar triangles from self-occluding.
                if (x < 0 || x >= resolution || y < 0 || y >= resolution ||
                    depth[y*resolution+x] <= projected[3*i+2]+1.5) visible[i]++;
            }
        }
        for (let i = 0; i < count; ++i) {
            const k = 13*i+11;
            verts[k] *= 0.35 + 0.65*visible[i]/views;
        }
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
                    const ao = Math.min(1.0, aoBase + 0.38 * t);
                    const shadeJitter = 0.88 + 0.24 * rng();
                    const col = scaleVec3(albedoBase, shadeJitter);
                    const w = windFn(pos, t);
                    pushVert(pos, radial, col, matId, w, ao, 0.92);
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
                Math.min(1.0, aoBase + 0.38), 0.9
            );
            const lastRing = ringStarts[ringStarts.length - 1];
            for (let s = 0; s < sides; s++) {
                pushTri(lastRing + s, tipIdx, lastRing + ((s + 1) % sides));
            }
        }

        // 1. Trunk with root flare and natural organic taper
        const trunkSegs = 12;
        const trunkSpine = [];
        const trunkRadii = [];
        const crookX = (rng() - 0.5) * 0.032;
        const crookZ = (rng() - 0.5) * 0.032;
        for (let i = 0; i <= trunkSegs; i++) {
            const t = i / trunkSegs;
            const y = t * 0.97;
            const x = crookX * Math.sin(t * Math.PI * 1.15) + 0.007 * Math.sin(t * 7.0 + treeSeed);
            const z = crookZ * Math.sin(t * Math.PI * 1.15) + 0.007 * Math.cos(t * 6.0 + treeSeed);
            trunkSpine.push([x, y, z]);
            const flare = i === 0 ? 1.55 : i === 1 ? 1.16 : 1.0;
            const r = (0.042 * Math.pow(1.0 - 0.85 * t, 0.85) + 0.0045) * flare;
            trunkRadii.push(r);
        }
        const barkAlbedo = [0.088, 0.056, 0.034];
        pushTube(trunkSpine, trunkRadii, 8, barkAlbedo, 0.50, 0.0, (p) => Math.pow(Math.max(0, p[1]), 1.45));

        function trunkAt(yTarget) {
            const u = Math.max(0, Math.min(1, yTarget / 0.97)) * trunkSegs;
            const i0 = Math.min(trunkSegs - 1, Math.floor(u));
            const f = u - i0;
            const p0 = trunkSpine[i0], p1 = trunkSpine[i0 + 1];
            return [
                p0[0] + (p1[0] - p0[0]) * f,
                p0[1] + (p1[1] - p0[1]) * f,
                p0[2] + (p1[2] - p0[2]) * f
            ];
        }

        // Slender layered pine-needle shoot fan (replaces coarse diamond paddles and avoids intersecting bough centers)
        function addNeedleSpray(anchor, dir, shootLen, shootWidth, crownFrac, radialFrac) {
            const { right, up, fwd } = basisFromDir(dir);
            const outward = normVec3([anchor[0], (crownFrac - 0.30) * 0.55 + 0.35, anchor[2]]);
            const ao = Math.min(1.0, 0.24 + 0.58 * radialFrac + 0.22 * crownFrac);
            const thickness = 0.16 + 0.22 * (1.0 - radialFrac);
            const hueVar = (rng() - 0.5) * 0.014;
            const tipGlow = 0.60 + 0.65 * radialFrac;
            const albedo = [
                Math.max(0.016, (0.036 + hueVar) * tipGlow),
                Math.max(0.032, (0.095 + 0.026 * crownFrac) * tipGlow),
                Math.max(0.012, (0.022 - hueVar * 0.5) * tipGlow)
            ];
            const windW = Math.min(1.35, Math.pow(Math.max(0, anchor[1]), 1.45) * (0.88 + 0.25 * radialFrac));

            // 5 radiating tapered needle shoots fanned in 3D around the twig direction for fuller conifer boughs
            const shootAngles = [-0.72, -0.34, 0.02, 0.38, 0.75];
            const shootPitches = [0.10, 0.32, 0.18, -0.05, 0.14];
            const shootRolls = [-0.48, 0.22, -0.10, 0.28, -0.44];
            for (let k = 0; k < shootAngles.length; k++) {
                const sa = Math.sin(shootAngles[k]), ca = Math.cos(shootAngles[k]);
                const sp = shootPitches[k];
                const shootDir = normVec3(addVec3(
                    addVec3(scaleVec3(fwd, ca), scaleVec3(right, sa)),
                    scaleVec3(up, sp)
                ));
                const sBasis = basisFromDir(shootDir);
                const cr = Math.cos(shootRolls[k]), sr = Math.sin(shootRolls[k]);
                const sRight = addVec3(scaleVec3(sBasis.right, cr), scaleVec3(sBasis.up, sr));
                const sUp = addVec3(scaleVec3(sBasis.up, cr), scaleVec3(sBasis.right, -sr));

                const start = addVec3(anchor, addVec3(scaleVec3(sUp, 0.008), scaleVec3(shootDir, 0.007)));
                const len = shootLen * (k >= 1 && k <= 3 ? 1.18 : 0.96);
                const w = shootWidth * (k >= 1 && k <= 3 ? 1.18 : 1.02);

                const pBase = start;
                const pMidL = addVec3(start, addVec3(scaleVec3(shootDir, len * 0.42), addVec3(scaleVec3(sRight, -w), scaleVec3(sUp, 0.004))));
                const pMidR = addVec3(start, addVec3(scaleVec3(shootDir, len * 0.42), addVec3(scaleVec3(sRight,  w), scaleVec3(sUp, 0.004))));
                const pTip  = addVec3(start, addVec3(scaleVec3(shootDir, len), scaleVec3(sUp, 0.009)));

                const nBase = normVec3(addVec3(scaleVec3(outward, 0.80), scaleVec3(sUp, 0.30)));
                const nL    = normVec3(addVec3(outward, addVec3(scaleVec3(sRight, -0.35), scaleVec3(sUp, 0.35))));
                const nR    = normVec3(addVec3(outward, addVec3(scaleVec3(sRight,  0.35), scaleVec3(sUp, 0.35))));
                const nTip  = normVec3(addVec3(outward, scaleVec3(shootDir, 0.45)));

                const baseIdx = verts.length / 13;
                pushVert(pBase, nBase, scaleVec3(albedo, 0.78), 1.0, windW, ao * 0.82, thickness);
                pushVert(pMidR, nR,    scaleVec3(albedo, 1.04), 1.0, windW, ao * 0.98, thickness);
                pushVert(pTip,  nTip,  scaleVec3(albedo, 1.26), 1.0, windW, Math.min(1.0, ao * 1.12), thickness * 0.85);
                pushVert(pMidL, nL,    scaleVec3(albedo, 1.04), 1.0, windW, ao * 0.98, thickness);

                pushTri(baseIdx + 0, baseIdx + 1, baseIdx + 2);
                pushTri(baseIdx + 0, baseIdx + 2, baseIdx + 3);
            }
        }

        // 2. Articulated whorled primary boughs + forked secondary twigs with clear sky gaps
        const tiers = 7;
        let azBase = rng() * Math.PI * 2;
        for (let tIdx = 0; tIdx < tiers; tIdx++) {
            const crownFrac = tIdx / (tiers - 1);
            const yBase = 0.22 + 0.66 * crownFrac;
            const origin = trunkAt(yBase);
            const boughCount = tIdx < 2 ? 4 : tIdx < 5 ? 5 : 4;
            const maxLen = (0.37 - 0.24 * Math.pow(crownFrac, 1.15)) * (0.9 + 0.2 * rng());
            azBase += 0.72 + 0.38 * rng();

            for (let b = 0; b < boughCount; b++) {
                const az = azBase + (b / boughCount) * Math.PI * 2 + (rng() - 0.5) * 0.35;
                const ca = Math.cos(az), sa = Math.sin(az);
                const len = maxLen * (0.82 + 0.32 * rng());
                const droop = -0.055 * (1.0 - crownFrac) + 0.032 * crownFrac;
                const segs = 4;
                const spine = [];
                const radii = [];
                for (let s = 0; s <= segs; s++) {
                    const f = s / segs;
                    const rOut = len * f;
                    const yOff = droop * Math.sin(f * Math.PI) + 0.044 * Math.pow(f, 2.2);
                    const swirl = (rng() - 0.5) * 0.012 * f;
                    spine.push([
                        origin[0] + ca * rOut - sa * swirl,
                        origin[1] + yOff,
                        origin[2] + sa * rOut + ca * swirl
                    ]);
                    radii.push(0.0125 * (1.0 - 0.65 * crownFrac) * (1.0 - 0.78 * f) + 0.0018);
                }
                pushTube(spine, radii, 5, barkAlbedo, 0.42 + 0.2 * crownFrac, 0.0, (p, f) =>
                    Math.pow(Math.max(0, p[1]), 1.45) * (0.9 + 0.2 * f)
                );

                // Needle sprays along the outer 65% of the bough + forked secondary lateral twigs
                for (let k = 1; k <= 3; k++) {
                    const kf = 0.38 + 0.62 * (k / 3);
                    const si = Math.min(segs - 1, Math.floor(kf * segs));
                    const sf = kf * segs - si;
                    const p = [
                        spine[si][0] + (spine[si + 1][0] - spine[si][0]) * sf,
                        spine[si][1] + (spine[si + 1][1] - spine[si][1]) * sf,
                        spine[si][2] + (spine[si + 1][2] - spine[si][2]) * sf
                    ];
                    const tangent = normVec3(subVec3(spine[si + 1], spine[si]));
                    const sLen = (0.082 - 0.022 * crownFrac) * (1.06 - 0.18 * kf);
                    const sWidth = sLen * 0.38;
                    addNeedleSpray(p, tangent, sLen, sWidth, crownFrac, kf);

                    if (k <= 2) {
                        const sideSign = (k % 2 === 1 ? 1 : -1);
                        const latDir = normVec3([
                            tangent[0] - sa * sideSign * 0.68,
                            tangent[1] + 0.16,
                            tangent[2] + ca * sideSign * 0.68
                        ]);
                        const latLen = len * (0.34 - 0.08 * crownFrac);
                        const latMid = addVec3(p, scaleVec3(latDir, latLen * 0.5));
                        const latEnd = addVec3(p, scaleVec3(latDir, latLen));
                        pushTube([p, latMid, latEnd], [radii[si] * 0.72, radii[si] * 0.48, 0.0015], 4,
                            barkAlbedo, 0.46 + 0.2 * crownFrac, 0.0, (pt) => Math.pow(Math.max(0, pt[1]), 1.45)
                        );
                        addNeedleSpray(latMid, latDir, sLen * 0.72, sWidth * 0.78, crownFrac, kf);
                        addNeedleSpray(latEnd, latDir, sLen * 0.90, sWidth * 0.92, crownFrac, Math.min(1.0, kf + 0.15));
                    }
                }
            }
        }

        // 3. Crown spire needle sprays
        for (let s = 0; s < 6; s++) {
            const f = s / 5;
            const y = 0.86 + 0.12 * f;
            const p = trunkAt(Math.min(0.96, y));
            const ang = s * 2.39996 + rng() * 0.4;
            const off = 0.032 * (1.0 - 0.72 * f);
            const pos = [p[0] + Math.cos(ang) * off, y, p[2] + Math.sin(ang) * off];
            const dir = [Math.cos(ang) * 0.38, 0.92, Math.sin(ang) * 0.38];
            const sLen = 0.060 * (1.0 - 0.42 * f);
            addNeedleSpray(pos, dir, sLen, sLen * 0.34, 1.0, 0.94);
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
        // Tight bounding sphere around actual mesh vertices maximizes effective atlas texel density
        let maxR2 = 0.0;
        for (let i = 0; i < verts.length; i += 13) {
            const dx = verts[i] - center[0];
            const dy = verts[i + 1] - center[1];
            const dz = verts[i + 2] - center[2];
            const r2 = dx * dx + dy * dy + dz * dz;
            if (r2 > maxR2) maxR2 = r2;
        }
        bakeVisibility(verts, indices);
        const boundingRadius = Math.sqrt(maxR2) * 1.04;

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
