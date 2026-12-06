// GPU multi-view octahedral depth/normal/coverage/albedo atlas baker from the canonical 3D tree mesh.
(function (ns) {
    const ATLAS_GRID = 8;
    const ATLAS_TILE = 128;

    function norm3(x, y, z) {
        const l = Math.hypot(x, y, z);
        return l > 1e-8 ? [x / l, y / l, z / l] : [0, 1, 0];
    }

    function cross3(a, b) {
        return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
    }

    // Must match common.glsl octDecode() and cellOrthoBasis() bit-for-bit
    function octDecode(u, v) {
        const ex = u * 2.0 - 1.0;
        const ey = v * 2.0 - 1.0;
        let nx = ex;
        let ny = 1.0 - Math.abs(ex) - Math.abs(ey);
        let nz = ey;
        if (ny < 0.0) {
            const sx = nx >= 0.0 ? 1.0 : -1.0;
            const sz = nz >= 0.0 ? 1.0 : -1.0;
            const ox = (1.0 - Math.abs(nz)) * sx;
            const oz = (1.0 - Math.abs(nx)) * sz;
            nx = ox;
            nz = oz;
        }
        return norm3(nx, ny, nz);
    }

    function cellOrthoBasis(viewDir) {
        const refUp = Math.abs(viewDir[1]) > 0.985 ? [0, 0, -1] : [0, 1, 0];
        const right = norm3(...cross3(refUp, viewDir));
        const up = cross3(viewDir, right);
        return { right, up };
    }

    function compileProgram(gl, vsSrc, fsSrc) {
        function makeShader(type, src) {
            const sh = gl.createShader(type);
            gl.shaderSource(sh, src);
            gl.compileShader(sh);
            if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) {
                const log = gl.getShaderInfoLog(sh);
                gl.deleteShader(sh);
                throw Error('Shader compile failed:\n' + log);
            }
            return sh;
        }
        const vs = makeShader(gl.VERTEX_SHADER, vsSrc);
        const fs = makeShader(gl.FRAGMENT_SHADER, fsSrc);
        const p = gl.createProgram();
        gl.attachShader(p, vs);
        gl.attachShader(p, fs);
        gl.linkProgram(p);
        gl.deleteShader(vs);
        gl.deleteShader(fs);
        if (!gl.getProgramParameter(p, gl.LINK_STATUS)) {
            const log = gl.getProgramInfoLog(p);
            gl.deleteProgram(p);
            throw Error('Program link failed:\n' + log);
        }
        return p;
    }

    function createAtlasTexture(gl, width, height, internalFormat) {
        const tex = gl.createTexture();
        gl.bindTexture(gl.TEXTURE_2D, tex);
        gl.texStorage2D(gl.TEXTURE_2D, 1, internalFormat, width, height);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
        return tex;
    }

    /**
     * Bake the octahedral multi-view atlas from the GPU mesh VAO.
     * Returns { albedoTex, normalTex, depthTex, width, height, grid, tileSize, views, atlasBytes, dispose }.
     */
    function bakeTreeAtlas(gl, treeMesh, meshVao, commonSrc, bakeVertSrc, bakeFragSrc) {
        if (!gl.getExtension('EXT_color_buffer_float')) {
            throw Error('Forest LOD atlas baker requires EXT_color_buffer_float');
        }
        const width = ATLAS_GRID * ATLAS_TILE;   // 768
        const height = ATLAS_GRID * ATLAS_TILE;  // 768

        const header = '#version 300 es\nprecision highp float;\n';
        const prog = compileProgram(gl, header + commonSrc + '\n' + bakeVertSrc, header + commonSrc + '\n' + bakeFragSrc);

        const albedoTex = createAtlasTexture(gl, width, height, gl.RGBA8);
        const normalTex = createAtlasTexture(gl, width, height, gl.RGBA8);
        const depthTex  = createAtlasTexture(gl, width, height, gl.RGBA16F);

        const depthRb = gl.createRenderbuffer();
        gl.bindRenderbuffer(gl.RENDERBUFFER, depthRb);
        gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT24, width, height);

        const fbo = gl.createFramebuffer();
        gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
        gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, albedoTex, 0);
        gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT1, gl.TEXTURE_2D, normalTex, 0);
        gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT2, gl.TEXTURE_2D, depthTex, 0);
        gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, depthRb);
        gl.drawBuffers([gl.COLOR_ATTACHMENT0, gl.COLOR_ATTACHMENT1, gl.COLOR_ATTACHMENT2]);

        const status = gl.checkFramebufferStatus(gl.FRAMEBUFFER);
        if (status !== gl.FRAMEBUFFER_COMPLETE) {
            throw Error('Atlas FBO incomplete: 0x' + status.toString(16));
        }

        // Clear full atlas to empty background
        gl.disable(gl.SCISSOR_TEST);
        gl.viewport(0, 0, width, height);
        gl.clearBufferfv(gl.COLOR, 0, new Float32Array([0, 0, 0, 0]));
        gl.clearBufferfv(gl.COLOR, 1, new Float32Array([0.5, 0.5, 1.0, 1.0]));
        gl.clearBufferfv(gl.COLOR, 2, new Float32Array([-2.0, 0.0, 0.5, 0.0]));
        gl.clearBufferfi(gl.DEPTH_STENCIL, 0, 1.0, 0);

        gl.enable(gl.DEPTH_TEST);
        gl.depthFunc(gl.LESS);
        gl.depthMask(true);
        gl.disable(gl.CULL_FACE);
        gl.disable(gl.BLEND);
        gl.enable(gl.SCISSOR_TEST);

        gl.useProgram(prog);
        gl.uniform3fv(gl.getUniformLocation(prog, 'uTreeCenter'), treeMesh.center);
        gl.uniform1f(gl.getUniformLocation(prog, 'uRadius'), treeMesh.boundingRadius);
        const uRight = gl.getUniformLocation(prog, 'uRight');
        const uUp = gl.getUniformLocation(prog, 'uUp');
        const uViewDir = gl.getUniformLocation(prog, 'uViewDir');

        gl.bindVertexArray(meshVao);

        for (let iy = 0; iy < ATLAS_GRID; iy++) {
            const v = iy / (ATLAS_GRID - 1);
            for (let ix = 0; ix < ATLAS_GRID; ix++) {
                const u = ix / (ATLAS_GRID - 1);
                const viewDir = octDecode(u, v);
                const { right, up } = cellOrthoBasis(viewDir);
                const vx = ix * ATLAS_TILE;
                const vy = iy * ATLAS_TILE;
                gl.viewport(vx, vy, ATLAS_TILE, ATLAS_TILE);
                gl.scissor(vx, vy, ATLAS_TILE, ATLAS_TILE);
                gl.clear(gl.DEPTH_BUFFER_BIT);
                gl.uniform3fv(uRight, right);
                gl.uniform3fv(uUp, up);
                gl.uniform3fv(uViewDir, viewDir);
                gl.drawElements(gl.TRIANGLES, treeMesh.indices.length, gl.UNSIGNED_INT, 0);
            }
        }

        gl.disable(gl.SCISSOR_TEST);
        gl.bindVertexArray(null);
        gl.bindFramebuffer(gl.FRAMEBUFFER, null);
        gl.deleteFramebuffer(fbo);
        gl.deleteRenderbuffer(depthRb);
        gl.deleteProgram(prog);

        // Exact resident GPU texture bytes: RGBA8 (4 B/px) + RGBA8 (4 B/px) + RGBA16F (8 B/px) = 16 B/px
        const pixelCount = width * height;
        const atlasBytes = pixelCount * (4 + 4 + 8);

        return {
            albedoTex,
            normalTex,
            depthTex,
            width,
            height,
            grid: ATLAS_GRID,
            tileSize: ATLAS_TILE,
            views: ATLAS_GRID * ATLAS_GRID,
            atlasBytes,
            dispose() {
                gl.deleteTexture(albedoTex);
                gl.deleteTexture(normalTex);
                gl.deleteTexture(depthTex);
            }
        };
    }

    ns.compileProgram = compileProgram;
    ns.bakeTreeAtlas = bakeTreeAtlas;
})(globalThis.ForestLOD = globalThis.ForestLOD || {});
