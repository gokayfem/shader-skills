// Instanced parallax impostor bounding-box vertex shader.
layout(location = 0) in vec3 aBox;           // unit cube corners in [0, 1]^3
layout(location = 4) in vec4 aInstPosScale;  // xyz=worldBase, w=scale
layout(location = 5) in vec4 aInstMeta;      // x=yaw, y=seed, z=tint, w=reserved

uniform mat4 uViewProj;
uniform vec3 uBMin;
uniform vec3 uBMax;

out vec3 vWorldPos;
out vec4 vInstPosScale;
out vec4 vInstMeta;

void main() {
    vec3 bminPad = uBMin - vec3(0.15, 0.01, 0.15);
    vec3 bmaxPad = uBMax + vec3(0.15, 0.02, 0.15);
    vec3 localPos = mix(bminPad, bmaxPad, aBox);
    vec3 worldPos = aInstPosScale.xyz + rotateYVec(localPos, aInstMeta.x) * aInstPosScale.w;

    vWorldPos = worldPos;
    vInstPosScale = aInstPosScale;
    vInstMeta = aInstMeta;
    gl_Position = uViewProj * vec4(worldPos, 1.0);
}
