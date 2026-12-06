// Naive upright billboard card baseline vertex shader (exposes silhouette/parallax shimmer under motion).
layout(location = 0) in vec2 aQuad;          // x in [-1, 1], y in [0, 1]
layout(location = 4) in vec4 aInstPosScale;  // xyz=worldBase, w=scale
layout(location = 5) in vec4 aInstMeta;      // x=yaw, y=seed, z=tint, w=reserved

uniform mat4 uViewProj;
uniform vec3 uCamPos;
uniform vec3 uTreeCenter;
uniform float uRadius;
uniform float uWindStrength;
uniform float uWindPhase;
uniform float uPrevWindPhase;

out vec2 vAtlasTileUv;
out vec3 vWorldPos;
out vec3 vPrevWorldPos;
out vec3 vCardRight;
out vec3 vCardFwd;
out float vTint;

void main() {
    vec3 worldBase = aInstPosScale.xyz;
    float scale = aInstPosScale.w;
    float seed = aInstMeta.y;
    vTint = aInstMeta.z;

    vec2 toCamXZ = normalize(vec2(uCamPos.x - worldBase.x, uCamPos.z - worldBase.z) + vec2(1e-5, 0.0));
    vec3 cardRight = vec3(toCamXZ.y, 0.0, -toCamXZ.x);
    vec3 cardFwd = vec3(toCamXZ.x, 0.0, toCamXZ.y);

    float localY = uTreeCenter.y + (aQuad.y * 2.0 - 1.0) * uRadius;
    float localX = aQuad.x * uRadius;

    vec2 mwCur = treeMacroWindXZ(max(localY, 0.0), worldBase, uWindStrength, uWindPhase, seed);
    vec2 mwPrev = treeMacroWindXZ(max(localY, 0.0), worldBase, uWindStrength, uPrevWindPhase, seed);

    vWorldPos = worldBase + cardRight * (localX * scale) + vec3(mwCur.x * scale, localY * scale, mwCur.y * scale);
    vPrevWorldPos = worldBase + cardRight * (localX * scale) + vec3(mwPrev.x * scale, localY * scale, mwPrev.y * scale);
    vCardRight = cardRight;
    vCardFwd = cardFwd;
    vAtlasTileUv = vec2(0.5 + 0.5 * aQuad.x, aQuad.y);
    gl_Position = uViewProj * vec4(vWorldPos, 1.0);
}
