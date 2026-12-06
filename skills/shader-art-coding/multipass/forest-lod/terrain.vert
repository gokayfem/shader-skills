// Upland slope terrain vertex shader.
layout(location = 0) in vec3 aPos;

uniform mat4 uViewProj;

out vec3 vWorldPos;

void main() {
    vWorldPos = aPos;
    gl_Position = uViewProj * vec4(aPos, 1.0);
}
