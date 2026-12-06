// Instanced 3D procedural tree mesh fragment shader.
in vec3 vWorldPos;
in vec3 vPrevWorldPos;
in vec3 vWorldNormal;
in vec3 vAlbedo;
in vec4 vMeta;

uniform vec3 uCamPos;

layout(location = 0) out vec4 outHdrCov;
layout(location = 1) out vec4 outNormalDepth;
layout(location = 2) out vec4 outPrevWorldRep;
layout(location = 3) out vec4 outMeta;

void main() {
    vec3 n = normalize(vWorldNormal);
    if (!gl_FrontFacing && vMeta.x > 0.5) {
        n = normalize(mix(n, -n, 0.35));
    }
    vec3 hdr = shadeForestSurface(vWorldPos, n, uCamPos, vAlbedo, vMeta.z, vMeta.x, vMeta.w);
    float dist = length(vWorldPos - uCamPos);
    outHdrCov = vec4(hdr, 1.0);
    outNormalDepth = vec4(n, dist);
    outPrevWorldRep = vec4(vPrevWorldPos, REP_MESH);
    outMeta = vec4(1.0, vMeta.z, vMeta.x, 0.0);
}
