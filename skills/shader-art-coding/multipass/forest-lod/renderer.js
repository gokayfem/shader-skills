// Instanced Forest LOD custom renderer wired via viewer.js registerCustomRenderer hook.
(function (ns) {
    function createRenderer(ctx) {
        const gl = ctx.gl;
        const shaders = ctx.shaders || {};
        const commonSrc = shaders['common.glsl'];
        if (!commonSrc) throw Error('Missing forest-lod/common.glsl');

        const header = '#version 300 es\nprecision highp float;\n';
        const compile = (vsName, fsName) =>
            ns.compileProgram(gl, header + commonSrc + '\n' + shaders[vsName], header + commonSrc + '\n' + shaders[fsName]);

        const skyProg      = compile('quad.vert', 'sky.frag');
        const terrainProg  = compile('terrain.vert', 'terrain.frag');
        const meshProg     = compile('mesh.vert', 'mesh.frag');
        const cardProg     = compile('card.vert', 'card.frag');
        const impostorProg = compile('impostor.vert', 'impostor.frag');
        const metricProg   = compile('quad.vert', 'metric.frag');
        const displayProg  = compile('quad.vert', 'display.frag');

        // Shared state
        let currentSeed = (ctx.scene && ctx.scene.seed) || 1337;
        let representation = 'lod-2band'; // all-mesh | upright-cards | parallax-impostors | lod-2band
        let viewPreset = 'hero'; // hero | closeup
        let lodThresholdPx = 2.0;
        let windStrength = 0.7;

        function mat4Mul(a, b) {
            const o = new Float32Array(16);
            for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) {
                o[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3];
            }
            return o;
        }
        function mat4Invert(m) {
            const o = new Float32Array(16);
            const a00=m[0],a01=m[1],a02=m[2],a03=m[3],a10=m[4],a11=m[5],a12=m[6],a13=m[7],a20=m[8],a21=m[9],a22=m[10],a23=m[11],a30=m[12],a31=m[13],a32=m[14],a33=m[15];
            const b00=a00*a11-a01*a10,b01=a00*a12-a02*a10,b02=a00*a13-a03*a10,b03=a01*a12-a02*a11,b04=a01*a13-a03*a11,b05=a02*a13-a03*a12;
            const b06=a20*a31-a21*a30,b07=a20*a32-a22*a30,b08=a20*a33-a23*a30,b09=a21*a32-a22*a31,b10=a21*a33-a23*a31,b11=a22*a33-a23*a32;
            const det=1/(b00*b11-b01*b10+b02*b09+b03*b08-b04*b07+b05*b06);
            o[0]=(a11*b11-a12*b10+a13*b09)*det; o[1]=(a02*b10-a01*b11-a03*b09)*det; o[2]=(a31*b05-a32*b04+a33*b03)*det; o[3]=(a22*b04-a21*b05-a23*b03)*det;
            o[4]=(a12*b08-a10*b11-a13*b07)*det; o[5]=(a00*b11-a02*b08+a03*b07)*det; o[6]=(a32*b02-a30*b05-a33*b01)*det; o[7]=(a20*b05-a22*b02+a23*b01)*det;
            o[8]=(a10*b10-a11*b08+a13*b06)*det; o[9]=(a01*b08-a00*b10-a03*b06)*det; o[10]=(a30*b04-a31*b02+a33*b00)*det; o[11]=(a21*b02-a20*b04-a23*b00)*det;
            o[12]=(a11*b07-a10*b09-a12*b06)*det; o[13]=(a00*b09-a01*b07+a02*b06)*det; o[14]=(a31*b01-a30*b03-a32*b00)*det; o[15]=(a20*b03-a21*b01+a22*b00)*det;
            return o;
        }
        function makeCloseupCam(baseCam, w, h) {
            const ro = [-1.4, 3.3, -14.2];
            const ta = [0.6, 5.1, 16.0];
            const fov = 36;
            const norm = v => { const l = Math.hypot(v[0], v[1], v[2]); return [v[0]/l, v[1]/l, v[2]/l]; };
            const cross = (a, b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
            const dot = (a, b) => a[0]*b[0] + a[1]*b[1] + a[2]*b[2];
            const fwd = norm([ta[0]-ro[0], ta[1]-ro[1], ta[2]-ro[2]]);
            const u = norm(cross(fwd, [0, 1, 0]));
            const v = cross(u, fwd);
            const cam = new Float32Array([u[0],u[1],u[2], v[0],v[1],v[2], fwd[0],fwd[1],fwd[2]]);
            const focal = 1.0 / Math.tan((fov * Math.PI) / 360.0);
            const near = baseCam.near || 0.2, far = baseCam.far || 260.0;
            const nf = 1.0 / (near - far);
            const view = new Float32Array([
                u[0], v[0], -fwd[0], 0,
                u[1], v[1], -fwd[1], 0,
                u[2], v[2], -fwd[2], 0,
                -dot(u, ro), -dot(v, ro), dot(fwd, ro), 1
            ]);
            const proj = new Float32Array([
                focal / (w / Math.max(h, 1)), 0, 0, 0,
                0, focal, 0, 0,
                0, 0, (far + near) * nf, -1,
                0, 0, 2 * far * near * nf, 0
            ]);
            const viewProj = mat4Mul(proj, view);
            return { ro, ta, roll: 0, fov, focal, near, far, cam, view, proj, viewProj, invViewProj: mat4Invert(viewProj) };
        }

        let treeMesh = null;
        let atlas = null;
        let forest = null;

        // Mesh VAO + buffers
        const meshVao = gl.createVertexArray();
        const meshVbo = gl.createBuffer();
        const meshIbo = gl.createBuffer();
        const instVboNear = gl.createBuffer();
        const instVboFar = gl.createBuffer();
        const instVboCard = gl.createBuffer();

        // Terrain VAO + buffers
        const terrainData = ns.buildTerrainMesh(128, 128);
        const terrainVao = gl.createVertexArray();
        const terrainVbo = gl.createBuffer();
        const terrainIbo = gl.createBuffer();
        gl.bindVertexArray(terrainVao);
        gl.bindBuffer(gl.ARRAY_BUFFER, terrainVbo);
        gl.bufferData(gl.ARRAY_BUFFER, terrainData.vertices, gl.STATIC_DRAW);
        gl.enableVertexAttribArray(0);
        gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 12, 0);
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, terrainIbo);
        gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, terrainData.indices, gl.STATIC_DRAW);
        gl.bindVertexArray(null);

        // Upright card quad VAO (2 triangles, x in [-1,1], y in [0,1])
        const quadVerts = new Float32Array([
            -1, 0,  1, 0,  1, 1,
            -1, 0,  1, 1, -1, 1
        ]);
        const cardVao = gl.createVertexArray();
        const cardVbo = gl.createBuffer();
        gl.bindVertexArray(cardVao);
        gl.bindBuffer(gl.ARRAY_BUFFER, cardVbo);
        gl.bufferData(gl.ARRAY_BUFFER, quadVerts, gl.STATIC_DRAW);
        gl.enableVertexAttribArray(0);
        gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 8, 0);
        gl.bindBuffer(gl.ARRAY_BUFFER, instVboCard);
        gl.enableVertexAttribArray(4);
        gl.vertexAttribPointer(4, 4, gl.FLOAT, false, 32, 0);
        gl.vertexAttribDivisor(4, 1);
        gl.enableVertexAttribArray(5);
        gl.vertexAttribPointer(5, 4, gl.FLOAT, false, 32, 16);
        gl.vertexAttribDivisor(5, 1);
        gl.bindVertexArray(null);

        // Impostor unit cube VAO ([0, 1]^3)
        const boxVerts = new Float32Array([
            0,0,0, 1,0,0, 1,1,0, 0,1,0,
            0,0,1, 1,0,1, 1,1,1, 0,1,1
        ]);
        const boxIdx = new Uint16Array([
            0,2,1, 0,3,2, // -z
            4,5,6, 4,6,7, // +z
            0,4,7, 0,7,3, // -x
            1,2,6, 1,6,5, // +x
            0,1,5, 0,5,4, // -y
            3,7,6, 3,6,2  // +y
        ]);
        const impostorVao = gl.createVertexArray();
        const impostorVbo = gl.createBuffer();
        const impostorIbo = gl.createBuffer();
        gl.bindVertexArray(impostorVao);
        gl.bindBuffer(gl.ARRAY_BUFFER, impostorVbo);
        gl.bufferData(gl.ARRAY_BUFFER, boxVerts, gl.STATIC_DRAW);
        gl.enableVertexAttribArray(0);
        gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 12, 0);
        gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, impostorIbo);
        gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, boxIdx, gl.STATIC_DRAW);
        gl.bindBuffer(gl.ARRAY_BUFFER, instVboFar);
        gl.enableVertexAttribArray(4);
        gl.vertexAttribPointer(4, 4, gl.FLOAT, false, 32, 0);
        gl.vertexAttribDivisor(4, 1);
        gl.enableVertexAttribArray(5);
        gl.vertexAttribPointer(5, 4, gl.FLOAT, false, 32, 16);
        gl.vertexAttribDivisor(5, 1);
        gl.bindVertexArray(null);

        const emptyVao = gl.createVertexArray();

        // Build/rebuild deterministic tree mesh, multi-view atlas, and instance list
        let nearBuf = null, farBuf = null, cardBuf = null;
        let nearCount = 0, farCount = 0, cardCount = 0;

        function rebuildAssets(seed) {
            currentSeed = seed | 0;
            if (atlas) { atlas.dispose(); atlas = null; }
            treeMesh = ns.buildTreeMesh(currentSeed);
            forest = ns.buildForestInstances(currentSeed);

            nearBuf = new Float32Array(forest.count * 8);
            farBuf  = new Float32Array(forest.count * 8);
            cardBuf = new Float32Array(forest.count * 8);

            gl.bindVertexArray(meshVao);
            gl.bindBuffer(gl.ARRAY_BUFFER, meshVbo);
            gl.bufferData(gl.ARRAY_BUFFER, treeMesh.vertices, gl.STATIC_DRAW);
            const stride = 13 * 4;
            gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, stride, 0);
            gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 3, gl.FLOAT, false, stride, 12);
            gl.enableVertexAttribArray(2); gl.vertexAttribPointer(2, 3, gl.FLOAT, false, stride, 24);
            gl.enableVertexAttribArray(3); gl.vertexAttribPointer(3, 4, gl.FLOAT, false, stride, 36);
            gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, meshIbo);
            gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, treeMesh.indices, gl.STATIC_DRAW);
            gl.bindBuffer(gl.ARRAY_BUFFER, instVboNear);
            gl.bufferData(gl.ARRAY_BUFFER, forest.count * 32, gl.DYNAMIC_DRAW);
            gl.enableVertexAttribArray(4); gl.vertexAttribPointer(4, 4, gl.FLOAT, false, 32, 0); gl.vertexAttribDivisor(4, 1);
            gl.enableVertexAttribArray(5); gl.vertexAttribPointer(5, 4, gl.FLOAT, false, 32, 16); gl.vertexAttribDivisor(5, 1);
            gl.bindVertexArray(null);

            gl.bindBuffer(gl.ARRAY_BUFFER, instVboFar);
            gl.bufferData(gl.ARRAY_BUFFER, forest.count * 32, gl.DYNAMIC_DRAW);
            gl.bindBuffer(gl.ARRAY_BUFFER, instVboCard);
            gl.bufferData(gl.ARRAY_BUFFER, forest.count * 32, gl.DYNAMIC_DRAW);

            atlas = ns.bakeTreeAtlas(gl, treeMesh, meshVao, commonSrc, shaders['bake.vert'], shaders['bake.frag']);
            updateHint();
        }

        // G-buffer and metric ping-pong render targets
        let fboW = 0, fboH = 0;
        let gbufFbo = null, gHdrCov = null, gNormDepth = null, gPrevWRep = null, gMeta = null, gDepthRb = null;
        let metricFbos = [null, null], metricTexs = [null, null], diagTex = null;
        let metricIdx = 0;
        let prevMetricValid = false;

        function makeTargetTex(w, h, internalFmt) {
            const t = gl.createTexture();
            gl.bindTexture(gl.TEXTURE_2D, t);
            gl.texStorage2D(gl.TEXTURE_2D, 1, internalFmt, w, h);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
            return t;
        }

        function freeTargets() {
            if (gbufFbo) gl.deleteFramebuffer(gbufFbo);
            if (gHdrCov) gl.deleteTexture(gHdrCov);
            if (gNormDepth) gl.deleteTexture(gNormDepth);
            if (gPrevWRep) gl.deleteTexture(gPrevWRep);
            if (gMeta) gl.deleteTexture(gMeta);
            if (gDepthRb) gl.deleteRenderbuffer(gDepthRb);
            for (let i = 0; i < 2; i++) {
                if (metricFbos[i]) gl.deleteFramebuffer(metricFbos[i]);
                if (metricTexs[i]) gl.deleteTexture(metricTexs[i]);
                metricFbos[i] = null; metricTexs[i] = null;
            }
            if (diagTex) gl.deleteTexture(diagTex);
            gbufFbo = gHdrCov = gNormDepth = gPrevWRep = gMeta = gDepthRb = diagTex = null;
        }

        function ensureTargets(w, h) {
            if (fboW === w && fboH === h && gbufFbo) return;
            freeTargets();
            fboW = w; fboH = h;
            prevMetricValid = false;

            gHdrCov    = makeTargetTex(w, h, gl.RGBA16F);
            gNormDepth = makeTargetTex(w, h, gl.RGBA16F);
            gPrevWRep  = makeTargetTex(w, h, gl.RGBA32F);
            gMeta      = makeTargetTex(w, h, gl.RGBA16F);
            gDepthRb   = gl.createRenderbuffer();
            gl.bindRenderbuffer(gl.RENDERBUFFER, gDepthRb);
            gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT24, w, h);

            gbufFbo = gl.createFramebuffer();
            gl.bindFramebuffer(gl.FRAMEBUFFER, gbufFbo);
            gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, gHdrCov, 0);
            gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT1, gl.TEXTURE_2D, gNormDepth, 0);
            gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT2, gl.TEXTURE_2D, gPrevWRep, 0);
            gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT3, gl.TEXTURE_2D, gMeta, 0);
            gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, gDepthRb);
            gl.drawBuffers([gl.COLOR_ATTACHMENT0, gl.COLOR_ATTACHMENT1, gl.COLOR_ATTACHMENT2, gl.COLOR_ATTACHMENT3]);
            if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) {
                throw Error('Forest LOD G-buffer incomplete');
            }

            diagTex = makeTargetTex(w, h, gl.RGBA16F);
            for (let i = 0; i < 2; i++) {
                metricTexs[i] = makeTargetTex(w, h, gl.RGBA16F);
                metricFbos[i] = gl.createFramebuffer();
                gl.bindFramebuffer(gl.FRAMEBUFFER, metricFbos[i]);
                gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, metricTexs[i], 0);
                gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT1, gl.TEXTURE_2D, diagTex, 0);
                gl.drawBuffers([gl.COLOR_ATTACHMENT0, gl.COLOR_ATTACHMENT1]);
                if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) {
                    throw Error('Forest LOD metric FBO incomplete');
                }
            }
            gl.bindFramebuffer(gl.FRAMEBUFFER, null);
        }

        function partitionInstances(cam, height) {
            nearCount = 0;
            farCount = 0;
            cardCount = 0;
            const ro = cam.ro;
            const fwdX = cam.cam[6], fwdY = cam.cam[7], fwdZ = cam.cam[8];
            const focal = cam.focal;
            const src = forest.data;

            for (let i = 0; i < forest.count; i++) {
                const o = i * 8;
                const x = src[o], y = src[o + 1], z = src[o + 2], scale = src[o + 3];
                const dx = x - ro[0], dy = (y + 0.5 * scale) - ro[1], dz = z - ro[2];
                const depth = dx * fwdX + dy * fwdY + dz * fwdZ;
                if (depth < -scale * 1.5) continue;

                let dest = null, idx = 0;
                if (representation === 'all-mesh') {
                    dest = nearBuf; idx = nearCount++;
                } else if (representation === 'upright-cards') {
                    dest = cardBuf; idx = cardCount++;
                } else if (representation === 'parallax-impostors') {
                    dest = farBuf; idx = farCount++;
                } else {
                    const worldError = 0.024 * scale;
                    const errPx = (worldError * focal * height) / (2.0 * Math.max(depth, 1e-4));
                    if (errPx >= lodThresholdPx) {
                        dest = nearBuf; idx = nearCount++;
                    } else {
                        dest = farBuf; idx = farCount++;
                    }
                }
                const dOff = idx * 8;
                for (let k = 0; k < 8; k++) dest[dOff + k] = src[o + k];
            }
        }

        function updateHint() {
            if (!ctx.setHint || !atlas || !treeMesh || !forest) return;
            const mib = (atlas.atlasBytes / (1024 * 1024)).toFixed(2);
            ctx.setHint(
                `Mode: ${representation} | ${forest.count} trees (mesh: ${nearCount}, impostor: ${farCount}, card: ${cardCount}) | ` +
                `Tree: ${treeMesh.triangleCount} tris | Atlas: ${atlas.width}x${atlas.height} (${atlas.views} views, ${mib} MiB)`
            );
        }

        // UI controls inside ctx.controlsEl
        let repSelect = null, lodSlider = null, lodOut = null, windSlider = null, windOut = null;
        if (ctx.controlsEl) {
            ctx.controlsEl.replaceChildren();

            const repLabel = document.createElement('label');
            repSelect = document.createElement('select');
            for (const optVal of ['lod-2band', 'all-mesh', 'parallax-impostors', 'upright-cards']) {
                const opt = document.createElement('option');
                opt.value = optVal;
                opt.textContent = optVal;
                repSelect.appendChild(opt);
            }
            repSelect.value = representation;
            repSelect.onchange = () => {
                representation = repSelect.value;
                prevMetricValid = false;
                if (ctx.onParameterChange) ctx.onParameterChange('representation', representation);
            };
            repLabel.append('Representation ', repSelect);

            const lodLabel = document.createElement('label');
            lodSlider = document.createElement('input');
            lodSlider.type = 'range';
            Object.assign(lodSlider, { min: 0.4, max: 6.0, step: 0.1, value: lodThresholdPx });
            lodOut = document.createElement('output');
            lodOut.value = lodThresholdPx.toFixed(1);
            lodSlider.oninput = () => {
                lodThresholdPx = Number(lodSlider.value);
                lodOut.value = lodThresholdPx.toFixed(1);
                prevMetricValid = false;
                if (ctx.onParameterChange) ctx.onParameterChange('lodThresholdPx', lodThresholdPx);
            };
            lodLabel.append('LOD error (px) ', lodSlider, lodOut);

            const windLabel = document.createElement('label');
            windSlider = document.createElement('input');
            windSlider.type = 'range';
            Object.assign(windSlider, { min: 0.0, max: 1.8, step: 0.05, value: windStrength });
            windOut = document.createElement('output');
            windOut.value = windStrength.toFixed(2);
            windSlider.oninput = () => {
                windStrength = Number(windSlider.value);
                windOut.value = windStrength.toFixed(2);
                if (ctx.onParameterChange) ctx.onParameterChange('windStrength', windStrength);
            };
            windLabel.append('Wind ', windSlider, windOut);

            ctx.controlsEl.append(repLabel, lodLabel, windLabel);
            ctx.controlsEl.hidden = false;
        }

        rebuildAssets(currentSeed);

        function bindAtlasTextures(prog, unitStart) {
            gl.activeTexture(gl.TEXTURE0 + unitStart);
            gl.bindTexture(gl.TEXTURE_2D, atlas.albedoTex);
            gl.uniform1i(gl.getUniformLocation(prog, 'uAlbedoTex'), unitStart);
            gl.activeTexture(gl.TEXTURE0 + unitStart + 1);
            gl.bindTexture(gl.TEXTURE_2D, atlas.normalTex);
            gl.uniform1i(gl.getUniformLocation(prog, 'uNormalTex'), unitStart + 1);
            gl.activeTexture(gl.TEXTURE0 + unitStart + 2);
            gl.bindTexture(gl.TEXTURE_2D, atlas.depthTex);
            gl.uniform1i(gl.getUniformLocation(prog, 'uDepthTex'), unitStart + 2);
        }

        function render(state) {
            if (state.seed !== undefined && (state.seed | 0) !== currentSeed) {
                rebuildAssets(state.seed | 0);
            }
            const w = state.width | 0;
            const h = state.height | 0;
            ensureTargets(w, h);

            const cam = viewPreset === 'closeup' ? makeCloseupCam(state.camera, w, h) : state.camera;
            const prevCam = viewPreset === 'closeup' ? cam : (state.prevCamera || cam);
            const animTime = state.animTime !== undefined ? state.animTime : (state.windActive ? state.time : 0.0);
            const prevAnimTime = state.prevAnimTime !== undefined ? state.prevAnimTime : animTime;
            const windPhase = animTime * 1.45;
            const prevWindPhase = prevAnimTime * 1.45;

            partitionInstances(cam, h);
            updateHint();

            // 1. G-buffer pass
            gl.bindFramebuffer(gl.FRAMEBUFFER, gbufFbo);
            gl.viewport(0, 0, w, h);
            gl.clearDepth(1.0);
            gl.clear(gl.DEPTH_BUFFER_BIT);

            // Sky
            gl.disable(gl.DEPTH_TEST);
            gl.depthMask(false);
            gl.disable(gl.CULL_FACE);
            gl.useProgram(skyProg);
            gl.uniformMatrix4fv(gl.getUniformLocation(skyProg, 'uInvViewProj'), false, cam.invViewProj);
            gl.uniform3fv(gl.getUniformLocation(skyProg, 'uCamPos'), cam.ro);
            gl.bindVertexArray(emptyVao);
            gl.drawArrays(gl.TRIANGLES, 0, 3);

            // Terrain
            gl.enable(gl.DEPTH_TEST);
            gl.depthFunc(gl.LESS);
            gl.depthMask(true);
            gl.enable(gl.CULL_FACE);
            gl.cullFace(gl.BACK);
            gl.useProgram(terrainProg);
            gl.uniformMatrix4fv(gl.getUniformLocation(terrainProg, 'uViewProj'), false, cam.viewProj);
            gl.uniform3fv(gl.getUniformLocation(terrainProg, 'uCamPos'), cam.ro);
            gl.bindVertexArray(terrainVao);
            gl.drawElements(gl.TRIANGLES, terrainData.indexCount, gl.UNSIGNED_INT, 0);

            // Near 3D mesh trees
            if (nearCount > 0) {
                gl.disable(gl.CULL_FACE);
                gl.useProgram(meshProg);
                gl.uniformMatrix4fv(gl.getUniformLocation(meshProg, 'uViewProj'), false, cam.viewProj);
                gl.uniform3fv(gl.getUniformLocation(meshProg, 'uCamPos'), cam.ro);
                gl.uniform1f(gl.getUniformLocation(meshProg, 'uWindStrength'), windStrength);
                gl.uniform1f(gl.getUniformLocation(meshProg, 'uWindPhase'), windPhase);
                gl.uniform1f(gl.getUniformLocation(meshProg, 'uPrevWindPhase'), prevWindPhase);
                gl.bindBuffer(gl.ARRAY_BUFFER, instVboNear);
                gl.bufferSubData(gl.ARRAY_BUFFER, 0, nearBuf.subarray(0, nearCount * 8));
                gl.bindVertexArray(meshVao);
                gl.drawElementsInstanced(gl.TRIANGLES, treeMesh.indices.length, gl.UNSIGNED_INT, 0, nearCount);
            }

            // Upright cards (naive baseline)
            if (cardCount > 0) {
                gl.disable(gl.CULL_FACE);
                gl.useProgram(cardProg);
                gl.uniformMatrix4fv(gl.getUniformLocation(cardProg, 'uViewProj'), false, cam.viewProj);
                gl.uniform3fv(gl.getUniformLocation(cardProg, 'uCamPos'), cam.ro);
                gl.uniform3fv(gl.getUniformLocation(cardProg, 'uTreeCenter'), treeMesh.center);
                gl.uniform1f(gl.getUniformLocation(cardProg, 'uRadius'), treeMesh.boundingRadius);
                gl.uniform1f(gl.getUniformLocation(cardProg, 'uWindStrength'), windStrength);
                gl.uniform1f(gl.getUniformLocation(cardProg, 'uWindPhase'), windPhase);
                gl.uniform1f(gl.getUniformLocation(cardProg, 'uPrevWindPhase'), prevWindPhase);
                bindAtlasTextures(cardProg, 0);
                gl.bindBuffer(gl.ARRAY_BUFFER, instVboCard);
                gl.bufferSubData(gl.ARRAY_BUFFER, 0, cardBuf.subarray(0, cardCount * 8));
                gl.bindVertexArray(cardVao);
                gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, cardCount);
            }

            // Parallax impostors
            if (farCount > 0) {
                gl.enable(gl.CULL_FACE);
                gl.cullFace(gl.FRONT);
                gl.useProgram(impostorProg);
                gl.uniformMatrix4fv(gl.getUniformLocation(impostorProg, 'uViewProj'), false, cam.viewProj);
                gl.uniform3fv(gl.getUniformLocation(impostorProg, 'uCamPos'), cam.ro);
                gl.uniform3fv(gl.getUniformLocation(impostorProg, 'uBMin'), treeMesh.bmin);
                gl.uniform3fv(gl.getUniformLocation(impostorProg, 'uBMax'), treeMesh.bmax);
                gl.uniform3fv(gl.getUniformLocation(impostorProg, 'uTreeCenter'), treeMesh.center);
                gl.uniform1f(gl.getUniformLocation(impostorProg, 'uRadius'), treeMesh.boundingRadius);
                gl.uniform1f(gl.getUniformLocation(impostorProg, 'uWindStrength'), windStrength);
                gl.uniform1f(gl.getUniformLocation(impostorProg, 'uWindPhase'), windPhase);
                gl.uniform1f(gl.getUniformLocation(impostorProg, 'uPrevWindPhase'), prevWindPhase);
                bindAtlasTextures(impostorProg, 0);
                gl.bindBuffer(gl.ARRAY_BUFFER, instVboFar);
                gl.bufferSubData(gl.ARRAY_BUFFER, 0, farBuf.subarray(0, farCount * 8));
                gl.bindVertexArray(impostorVao);
                gl.drawElementsInstanced(gl.TRIANGLES, 36, gl.UNSIGNED_SHORT, 0, farCount);
            }

            // 2. Metric & history update pass
            const readMetric = metricIdx;
            const writeMetric = 1 - metricIdx;
            gl.bindFramebuffer(gl.FRAMEBUFFER, metricFbos[writeMetric]);
            gl.viewport(0, 0, w, h);
            gl.disable(gl.DEPTH_TEST);
            gl.disable(gl.CULL_FACE);
            gl.depthMask(false);

            gl.useProgram(metricProg);
            const bindTex = (prog, name, unit, tex) => {
                gl.activeTexture(gl.TEXTURE0 + unit);
                gl.bindTexture(gl.TEXTURE_2D, tex);
                gl.uniform1i(gl.getUniformLocation(prog, name), unit);
            };
            bindTex(metricProg, 'uHdrCovTex', 0, gHdrCov);
            bindTex(metricProg, 'uNormalDepthTex', 1, gNormDepth);
            bindTex(metricProg, 'uPrevWorldRepTex', 2, gPrevWRep);
            bindTex(metricProg, 'uPrevMetricTex', 3, metricTexs[readMetric]);
            gl.uniformMatrix4fv(gl.getUniformLocation(metricProg, 'uPrevViewProj'), false, prevCam.viewProj);
            gl.uniform3fv(gl.getUniformLocation(metricProg, 'uPrevCamPos'), prevCam.ro);
            gl.uniform1f(gl.getUniformLocation(metricProg, 'uPrevValid'), prevMetricValid ? 1.0 : 0.0);
            gl.uniform1f(gl.getUniformLocation(metricProg, 'uCut'), state.cut ? 1.0 : 0.0);
            gl.bindVertexArray(emptyVao);
            gl.drawArrays(gl.TRIANGLES, 0, 3);

            metricIdx = writeMetric;
            prevMetricValid = true;

            // 3. Final display pass
            gl.bindFramebuffer(gl.FRAMEBUFFER, null);
            gl.viewport(0, 0, w, h);
            gl.useProgram(displayProg);
            bindTex(displayProg, 'uHdrCovTex', 0, gHdrCov);
            bindTex(displayProg, 'uNormalDepthTex', 1, gNormDepth);
            bindTex(displayProg, 'uPrevWorldRepTex', 2, gPrevWRep);
            bindTex(displayProg, 'uMetaTex', 3, gMeta);
            bindTex(displayProg, 'uDiagTex', 4, diagTex);
            gl.uniform1i(gl.getUniformLocation(displayProg, 'uDebugMode'), (state.mode | 0));
            gl.bindVertexArray(emptyVao);
            gl.drawArrays(gl.TRIANGLES, 0, 3);

            gl.bindVertexArray(null);
            gl.depthMask(true);
        }

        function reset(state) {
            prevMetricValid = false;
            if (state && state.seed !== undefined && (state.seed | 0) !== currentSeed) {
                rebuildAssets(state.seed | 0);
            }
        }

        function setOption(key, value) {
            if (key === 'representation') {
                if (['all-mesh', 'upright-cards', 'parallax-impostors', 'lod-2band'].includes(value)) {
                    representation = value;
                    if (repSelect) repSelect.value = value;
                    prevMetricValid = false;
                }
            } else if (key === 'lodThresholdPx') {
                lodThresholdPx = Number(value);
                if (lodSlider) lodSlider.value = lodThresholdPx;
                if (lodOut) lodOut.value = lodThresholdPx.toFixed(1);
                prevMetricValid = false;
            } else if (key === 'windStrength') {
                windStrength = Number(value);
                if (windSlider) windSlider.value = windStrength;
                if (windOut) windOut.value = windStrength.toFixed(2);
            } else if (key === 'viewPreset') {
                if (value === 'hero' || value === 'closeup') {
                    viewPreset = value;
                    prevMetricValid = false;
                }
            } else if (key === 'seed') {
                rebuildAssets(value | 0);
                prevMetricValid = false;
            }
        }

        function getStats() {
            return {
                representation,
                viewPreset,
                seed: currentSeed,
                atlasBytes: atlas ? atlas.atlasBytes : 0,
                atlasSize: atlas ? (atlas.width + 'x' + atlas.height) : '0x0',
                atlasViews: atlas ? atlas.views : 0,
                treeVertexCount: treeMesh ? treeMesh.vertexCount : 0,
                treeTriangleCount: treeMesh ? treeMesh.triangleCount : 0,
                instanceCount: forest ? forest.count : 0,
                nearMeshCount: nearCount,
                farImpostorCount: farCount,
                cardCount,
                lodThresholdPx,
                windStrength
            };
        }

        function dispose() {
            if (atlas) atlas.dispose();
            freeTargets();
            for (const p of [skyProg, terrainProg, meshProg, cardProg, impostorProg, metricProg, displayProg]) {
                gl.deleteProgram(p);
            }
            for (const v of [meshVao, terrainVao, cardVao, impostorVao, emptyVao]) {
                gl.deleteVertexArray(v);
            }
            for (const b of [meshVbo, meshIbo, instVboNear, instVboFar, instVboCard, terrainVbo, terrainIbo, cardVbo, impostorVbo, impostorIbo]) {
                gl.deleteBuffer(b);
            }
        }

        return {
            render,
            reset,
            resize(w, h) { ensureTargets(w, h); },
            setMode() {},
            setOption,
            getStats,
            dispose
        };
    }

    if (typeof window !== 'undefined' && typeof window.registerCustomRenderer === 'function') {
        window.registerCustomRenderer('forest-lod', createRenderer);
    }
    ns.createRenderer = createRenderer;
})(globalThis.ForestLOD = globalThis.ForestLOD || {});
