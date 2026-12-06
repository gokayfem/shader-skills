// Vertex shader for baking the canonical 3D procedural tree mesh into an octahedral multi-view atlas.
layout(location = 0) in vec3 aPos;
layout(location = 1) in vec3 aNormal;
layout(location = 2) in vec3 aAlbedo;
layout(location = 3) in vec4 aMeta; // x=matId, y=windWeight, z=ao, w=thickness

uniform vec3 uTreeCenter;
uniform float uRadius;
uniform vec3 uRight;
uniform vec3 uUp;
uniform vec3 uViewDir;

out vec3 vNormal;
out vec3 vAlbedo;
out vec4 vMeta;
out float vDepthNorm;

void main() {
    vec3 rel = aPos - uTreeCenter;
    float u = dot(rel, uRight) / uRadius;
    float v = dot(rel, uUp) / uRadius;
    float d = dot(rel, uViewDir) / uRadius; // +1 closest to ortho camera, -1 farthest
    vNormal = normalize(aNormal);
    vAlbedo = aAlbedo;
    vMeta = aMeta;
    vDepthNorm = d;
    gl_Position = vec4(u, v, -d, 1.0);
}
