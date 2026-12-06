#version 300 es
precision highp float;
precision highp int;

layout(location = 0) in vec3 aLocalPos;
layout(location = 1) in vec3 aNormal;
layout(location = 2) in vec2 aPatchUV;

uniform mat4 uViewProjRot;
uniform vec3 uPatchOffset;  // patchOrigin - camPos (RTE in float64 on CPU)
uniform vec3 uPatchOrigin;

out vec3 vRelPos;
out vec3 vWorldPos;
out vec3 vNormal;
out vec2 vPatchUV;

void main() {
    vec3 relPos = aLocalPos + uPatchOffset;
    vRelPos = relPos;
    vWorldPos = aLocalPos + uPatchOrigin;
    vNormal = normalize(aNormal);
    vPatchUV = aPatchUV;
    gl_Position = uViewProjRot * vec4(relPos, 1.0);
}
