// Fragment shader for baking multi-view albedo+coverage, object-space normal+AO, and depth+material MRTs.
in vec3 vNormal;
in vec3 vAlbedo;
in vec4 vMeta;
in float vDepthNorm;

layout(location = 0) out vec4 outAlbedoCov;
layout(location = 1) out vec4 outNormalAo;
layout(location = 2) out vec4 outDepthMat;

void main() {
    vec3 n = normalize(vNormal);
    outAlbedoCov = vec4(linearToSrgb(clamp(vAlbedo, 0.0, 1.0)), 1.0);
    outNormalAo  = vec4(n * 0.5 + 0.5, clamp(vMeta.z, 0.0, 1.0));
    outDepthMat  = vec4(vDepthNorm, vMeta.x, vMeta.w, 1.0);
}
