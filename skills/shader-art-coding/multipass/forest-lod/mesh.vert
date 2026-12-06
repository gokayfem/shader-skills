// Instanced 3D procedural tree mesh vertex shader (exact reference representation).
layout(location = 0) in vec3 aPos;
layout(location = 1) in vec3 aNormal;
layout(location = 2) in vec3 aAlbedo;
layout(location = 3) in vec4 aMeta;          // x=matId, y=windWeight, z=ao, w=thickness
layout(location = 4) in vec4 aInstPosScale;  // xyz=worldBase, w=scale
layout(location = 5) in vec4 aInstMeta;      // x=yaw, y=seed, z=tint, w=reserved

uniform mat4 uViewProj;
uniform float uWindStrength;
uniform float uWindPhase;
uniform float uPrevWindPhase;

out vec3 vWorldPos;
out vec3 vPrevWorldPos;
out vec3 vWorldNormal;
out vec3 vAlbedo;
out vec4 vMeta;

vec3 evalDeformedWorld(vec3 localPos, vec3 worldBase, float scale, float yaw, float seed, float windW, float phase) {
    vec2 macro = treeMacroWindXZ(localPos.y, worldBase, uWindStrength, phase, seed);
    float flutter = 0.009 * uWindStrength * windW * sin(phase * 3.1 + localPos.x * 13.0 + localPos.z * 11.0 + seed * TAU);
    vec3 swayed = localPos + vec3(macro.x + flutter, 0.0, macro.y + flutter * 0.6);
    return worldBase + rotateYVec(swayed, yaw) * scale;
}

void main() {
    vec3 worldBase = aInstPosScale.xyz;
    float scale = aInstPosScale.w;
    float yaw = aInstMeta.x;
    float seed = aInstMeta.y;
    float tint = aInstMeta.z;

    vWorldPos = evalDeformedWorld(aPos, worldBase, scale, yaw, seed, aMeta.y, uWindPhase);
    vPrevWorldPos = evalDeformedWorld(aPos, worldBase, scale, yaw, seed, aMeta.y, uPrevWindPhase);
    vWorldNormal = normalize(rotateYVec(aNormal, yaw));
    vAlbedo = aAlbedo * tint;
    vMeta = aMeta;
    gl_Position = uViewProj * vec4(vWorldPos, 1.0);
}
