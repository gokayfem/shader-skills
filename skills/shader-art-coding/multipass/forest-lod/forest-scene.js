// Deterministic upland slope terrain mesh + seeded forest instance generator.
(function (ns) {
    function terrainHeight(x, z) {
        const slope = 0.115 * z;
        const undul = 1.15 * Math.sin(0.085 * x + 0.035 * z)
                    + 0.65 * Math.cos(0.145 * z - 0.065 * x)
                    + 0.28 * Math.sin(0.28 * x + 0.21 * z);
        return slope + undul;
    }

    function buildTerrainMesh(nx, nz) {
        const cols = nx || 128;
        const rows = nz || 128;
        const xMin = -110.0, xMax = 110.0;
        const zMin = -45.0, zMax = 135.0;
        const verts = new Float32Array((cols + 1) * (rows + 1) * 3);
        let ptr = 0;
        for (let iz = 0; iz <= rows; iz++) {
            const z = zMin + (zMax - zMin) * (iz / rows);
            for (let ix = 0; ix <= cols; ix++) {
                const x = xMin + (xMax - xMin) * (ix / cols);
                verts[ptr++] = x;
                verts[ptr++] = terrainHeight(x, z);
                verts[ptr++] = z;
            }
        }
        const indices = new Uint32Array(cols * rows * 6);
        let iPtr = 0;
        const stride = cols + 1;
        for (let iz = 0; iz < rows; iz++) {
            for (let ix = 0; ix < cols; ix++) {
                const a = iz * stride + ix;
                const b = a + 1;
                const c = a + stride;
                const d = c + 1;
                indices[iPtr++] = a; indices[iPtr++] = c; indices[iPtr++] = b;
                indices[iPtr++] = b; indices[iPtr++] = c; indices[iPtr++] = d;
            }
        }
        return { vertices: verts, indices, indexCount: indices.length };
    }

    /**
     * Generate a deterministic seeded list of forest tree instances on the upland slope.
     * Returns { count, data (Float32Array of 8 floats/instance: x,y,z,scale, yaw,seed,tint,0) }.
     */
    function buildForestInstances(seed) {
        const rng = ns.mulberry32((seed || 1337) ^ 0x51F07E57);
        const list = [];

        function tryAdd(x, z, scaleMin, scaleMax, minDist) {
            // Keep hero camera & strafe corridor clear
            if (z < -16.5 && Math.abs(x) < 12.0) return false;
            const dCam = Math.hypot(x - 0.0, z - (-22.0));
            if (dCam < 7.2) return false;
            for (let i = 0; i < list.length; i++) {
                const dx = list[i].x - x;
                const dz = list[i].z - z;
                if (dx * dx + dz * dz < minDist * minDist) return false;
            }
            const y = terrainHeight(x, z) - 0.12;
            const scale = scaleMin + (scaleMax - scaleMin) * rng();
            const yaw = rng() * Math.PI * 2;
            const instSeed = rng();
            const tint = 0.84 + 0.34 * rng();
            list.push({ x, y, z, scale, yaw, seed: instSeed, tint });
            return true;
        }

        // Intentional hero & disocclusion foreground trees (visible sky gaps + clear trunk parallax)
        tryAdd(-4.6, -10.5, 6.2, 6.9, 2.5);
        tryAdd( 4.9, -10.0, 5.8, 6.5, 2.5);
        tryAdd(-1.4, -12.6, 5.2, 5.8, 2.2); // foreground tree crossed by disocclusion path
        tryAdd(-8.5,  -4.5, 6.6, 7.6, 3.0);
        tryAdd( 8.2,  -3.5, 6.4, 7.4, 3.0);
        tryAdd( 0.8,   1.5, 7.0, 7.8, 3.0); // mid-frame hero tree with open sky flanks

        // Seeded upland forest across near, mid, and far ridge zones
        const zones = [
            { count: 22, xSpan: 24, zMin: -13, zMax: 10, sMin: 5.0, sMax: 7.5, sep: 4.4 },
            { count: 44, xSpan: 38, zMin:  10, zMax: 38, sMin: 5.5, sMax: 8.6, sep: 4.8 },
            { count: 52, xSpan: 56, zMin:  38, zMax: 78, sMin: 6.2, sMax: 9.8, sep: 5.2 }
        ];
        for (const z of zones) {
            let placed = 0;
            let tries = 0;
            while (placed < z.count && tries < z.count * 12) {
                tries++;
                const x = (rng() * 2 - 1) * z.xSpan;
                const zz = z.zMin + rng() * (z.zMax - z.zMin);
                // Carve an organic winding sky-gap clearing along the center-left ridge so backlight shines through
                const clearing = Math.abs(x + 2.2 - 3.5 * Math.sin(zz * 0.08));
                if (clearing < 2.2 && zz > 6 && zz < 36) continue;
                if (tryAdd(x, zz, z.sMin, z.sMax, z.sep)) placed++;
            }
        }

        const data = new Float32Array(list.length * 8);
        for (let i = 0; i < list.length; i++) {
            const t = list[i];
            const o = i * 8;
            data[o + 0] = t.x;
            data[o + 1] = t.y;
            data[o + 2] = t.z;
            data[o + 3] = t.scale;
            data[o + 4] = t.yaw;
            data[o + 5] = t.seed;
            data[o + 6] = t.tint;
            data[o + 7] = 0.0;
        }
        return { count: list.length, instances: list, data };
    }

    ns.terrainHeight = terrainHeight;
    ns.buildTerrainMesh = buildTerrainMesh;
    ns.buildForestInstances = buildForestInstances;
})(globalThis.ForestLOD = globalThis.ForestLOD || {});
