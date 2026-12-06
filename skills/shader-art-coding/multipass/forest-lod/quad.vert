// Fullscreen triangle vertex shader for sky, metric, and display passes.
out vec2 vUv;

void main() {
    vec2 p = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
    vUv = p;
    gl_Position = vec4(2.0 * p - 1.0, 0.999999, 1.0);
}
