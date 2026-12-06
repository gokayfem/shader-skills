// Naive upright billboard card baseline fragment shader sampling a single front atlas slice.
in vec2 vAtlasTileUv;
in vec3 vWorldPos;
in vec3 vPrevWorldPos;
in vec3 vCardRight;
in vec3 vCardFwd;
in float vTint;

uniform sampler2D uAlbedoTex;
uniform sampler2D uNormalTex;
uniform sampler2D uDepthTex;
uniform vec3 uCamPos;

layout(location = 0) out vec4 outHdrCov;
layout(location = 1) out vec4 outNormalDepth;
layout(location = 2) out vec4 outPrevWorldRep;
layout(location = 3) out vec4 outMeta;

void main() {
    // Fixed front horizon cell (ix=3, iy=1)
    ivec2 origin = ivec2(3 * ATLAS_TILE, 1 * ATLAS_TILE);
    ivec2 px = clamp(ivec2(floor(vAtlasTileUv * float(ATLAS_TILE))), ivec2(0), ivec2(ATLAS_TILE - 1));
    vec4 aSample = texelFetch(uAlbedoTex, origin + px, 0);
    if (aSample.a < 0.5) discard;

    vec4 nSample = texelFetch(uNormalTex, origin + px, 0);
    vec4 dSample = texelFetch(uDepthTex, origin + px, 0);

    vec3 localN = normalize(nSample.rgb * 2.0 - 1.0);
    vec3 worldN = normalize(vCardRight * localN.x + vec3(0.0, 1.0, 0.0) * localN.y + vCardFwd * localN.z);
    vec3 albedo = srgbToLinear(aSample.rgb) * vTint;

    vec3 hdr = shadeForestSurface(vWorldPos, worldN, uCamPos, albedo, nSample.a, dSample.g, dSample.b);
    float dist = length(vWorldPos - uCamPos);
    outHdrCov = vec4(hdr, 1.0);
    outNormalDepth = vec4(worldN, dist);
    outPrevWorldRep = vec4(vPrevWorldPos, REP_CARD);
    outMeta = vec4(1.0, nSample.a, dSample.g, 0.0);
}
