// Upland slope terrain fragment shader sharing sun, sky, and aerial perspective with the forest.
in vec3 vWorldPos;

uniform vec3 uCamPos;

layout(location = 0) out vec4 outHdrCov;
layout(location = 1) out vec4 outNormalDepth;
layout(location = 2) out vec4 outPrevWorldRep;
layout(location = 3) out vec4 outMeta;

float hash21u(vec2 p) {
    uvec2 q = uvec2(ivec2(floor(p)));
    uint h = q.x * 1664525u + q.y * 1013904223u + 374761393u;
    h = ((h >> 16u) ^ h) * 2246822519u;
    return float((h >> 8u) & 0x00ffffffu) / 16777216.0;
}

float valueNoise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21u(i);
    float b = hash21u(i + vec2(1.0, 0.0));
    float c = hash21u(i + vec2(0.0, 1.0));
    float d = hash21u(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void main() {
    vec3 n = terrainNormal(vWorldPos.xz);
    float macroN = valueNoise2(vWorldPos.xz * 0.28) * 0.6 + valueNoise2(vWorldPos.xz * 1.45) * 0.4;
    float microN = valueNoise2(vWorldPos.xz * 5.2) * 0.65 + valueNoise2(vWorldPos.xz * 17.5) * 0.35;
    float slope = 1.0 - clamp(n.y, 0.0, 1.0);
    // Upland heather, moss, grass tufts, and slate-rock outcrops on steeper slopes
    vec3 turf    = vec3(0.036, 0.072, 0.020);
    vec3 heather = vec3(0.092, 0.056, 0.026);
    vec3 peat    = vec3(0.032, 0.026, 0.018);
    vec3 slate   = vec3(0.078, 0.075, 0.072);
    vec3 albedo = mix(turf, heather, smoothstep(0.32, 0.72, macroN));
    albedo = mix(albedo, peat, smoothstep(0.55, 0.88, microN) * 0.48);
    albedo *= 0.68 + 0.62 * microN;
    albedo = mix(albedo, slate * (0.75 + 0.5 * microN), smoothstep(0.07, 0.22, slope));

    // Subtle micro-normal relief for grass/peat grain
    float gx = valueNoise2(vWorldPos.xz * 6.0 + vec2(0.15, 0.0)) - valueNoise2(vWorldPos.xz * 6.0 - vec2(0.15, 0.0));
    float gz = valueNoise2(vWorldPos.xz * 6.0 + vec2(0.0, 0.15)) - valueNoise2(vWorldPos.xz * 6.0 - vec2(0.0, 0.15));
    n = normalize(n + vec3(-gx, 0.0, -gz) * 0.22);

    float dist = length(vWorldPos - uCamPos);
    vec3 hdr = shadeForestSurface(vWorldPos, n, uCamPos, albedo, 0.88, 0.0, 0.95);
    outHdrCov = vec4(hdr, 0.0); // tree silhouette mask stays 0 on ground
    outNormalDepth = vec4(n, dist);
    outPrevWorldRep = vec4(vWorldPos, REP_TERRAIN);
    outMeta = vec4(0.0, 0.88, 0.0, 0.0);
}
