// The jfaStep2D study needs seven jump-flood passes after seed initialization.
// Keep the floating-point sign channel for the last unit jump in the image pass.
function prepareJumpFlood(gl, source) {
  if (!gl.getExtension("EXT_color_buffer_float")) throw Error("Float render targets are required for jump flooding.");
  const image = gl.getParameter(gl.CURRENT_PROGRAM);
  const viewport = gl.getParameter(gl.VIEWPORT);
  const pass = gl.createProgram();
  const fb = gl.createFramebuffer();
  const targets = [gl.createTexture(), gl.createTexture()];
  try {
    for (const [kind, code] of [
      [gl.VERTEX_SHADER, "#version 300 es\nvoid main(){gl_Position=vec4(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.,0.,1.);}"],
      [gl.FRAGMENT_SHADER, source]
    ]) {
      const stage = gl.createShader(kind);
      gl.shaderSource(stage, code);
      gl.compileShader(stage);
      gl.attachShader(pass, stage);
      gl.deleteShader(stage);
    }
    gl.linkProgram(pass);
    if (!gl.getProgramParameter(pass, gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(pass));
    gl.useProgram(pass);
    gl.bindFramebuffer(gl.FRAMEBUFFER, fb);
    gl.viewport(0, 0, 256, 256);
    gl.uniform3f(gl.getUniformLocation(pass, "iResolution"), 256, 256, 1);
    for (const texture of targets) {
      gl.bindTexture(gl.TEXTURE_2D, texture);
      gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA32F, 256, 256);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
    }
    for (let i = 0; i < 8; ++i) {
      gl.bindTexture(gl.TEXTURE_2D, targets[1 - (i % 2)]);
      gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, targets[i % 2], 0);
      if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) throw Error("Invalid jump-flood target");
      gl.uniform1i(gl.getUniformLocation(pass, "iFrame"), i);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
    }
    gl.bindTexture(gl.TEXTURE_2D, targets[1]);
    return targets[1];
  } catch (error) {
    gl.deleteTexture(targets[1]);
    throw error;
  } finally {
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.viewport(...viewport);
    gl.useProgram(image);
    gl.deleteTexture(targets[0]);
    gl.deleteFramebuffer(fb);
    gl.deleteProgram(pass);
  }
}
