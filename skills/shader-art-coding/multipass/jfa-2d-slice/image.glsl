// Image pass: Visualizes the 2D JFA slice distance field and characterizes its pixel/world error vs the exact 2D slice.
// Bind Buffer A to iChannel0 with NEAREST filtering and RGBA32F storage.

#define DEBUG_MODE 0   // 0 split JFA vs exact | 1 JFA contours | 2 nearest-seed vectors | 3 sign & seed check | 4 error heatmap | 5 >1px artifact mask

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 jfaSize = textureSize(iChannel0, 0);
    vec2 fSize = vec2(jfaSize);
    float pxWorld = SLICE_SPAN / max(fSize.x, 1.0);

    // Map display canvas cleanly into the square slice domain (centered horizontally with a 16:9 viewport).
    vec2 aspectUV = (fragCoord - 0.5 * iResolution.xy) / iResolution.y + 0.5;
    vec2 jfaCoord = clamp(aspectUV * fSize, vec2(0.5), fSize - 0.5);
    ivec2 cell = clamp(ivec2(floor(jfaCoord)), ivec2(0), jfaSize - 1);
    vec2 cellCenter = vec2(cell) + 0.5;

    vec4 jfaSample = texelFetch(iChannel0, cell, 0);
    float dJfa = jfaDistance2D(cellCenter, jfaSample, pxWorld);
    float dExact = exactSlice2D(slicePixelToWorld(cellCenter, fSize), SLICE_Z);
    float absErr = abs(dJfa - dExact);
    float pxErr = absErr / max(pxWorld, 1e-6);

    vec3 col;
#if DEBUG_MODE == 1
    col = debugDistance(dJfa);
#elif DEBUG_MODE == 2
    vec2 toSeed = jfaSample.xy - cellCenter;
    float lenS = length(toSeed);
    vec2 dir = (lenS > 1e-4) ? (toSeed / lenS) : vec2(0.0);
    col = vec3(0.5 + 0.5 * dir, clamp(lenS / (0.35 * fSize.x), 0.0, 1.0));
    if (jfaSample.z <= 0.5) col = vec3(1.0, 0.0, 0.4);
#elif DEBUG_MODE == 3
    // Compare stored JFA sign (.w) rather than dJfa < 0.0 so -0.0 on interior seed pixels keeps its negative sign.
    bool signBad = (jfaSample.w < 0.0) != (dExact < 0.0);
    bool missing = jfaSample.z <= 0.5;
    col = (dExact < 0.0) ? vec3(0.20, 0.48, 0.72) : vec3(0.14, 0.19, 0.23);
    if (signBad || missing) col = vec3(1.0, 0.12, 0.40);
    col = mix(col, vec3(1.0), 1.0 - smoothstep(0.0, 0.6 * pxWorld, abs(dExact)));
#elif DEBUG_MODE == 4
    col = debugHeat(clamp(pxErr / 2.5, 0.0, 1.0));
    col = mix(col, vec3(0.2, 1.0, 0.55), 0.65 * (1.0 - smoothstep(0.0, 0.7 * pxWorld, abs(dExact))));
#elif DEBUG_MODE == 5
    float subRidge = smoothstep(0.50, 0.90, pxErr);
    float over1px = smoothstep(0.95, 1.25, pxErr);
    col = mix(vec3(0.08, 0.11, 0.15), vec3(0.32, 0.18, 0.45), 0.85 * subRidge);
    col = mix(col, vec3(1.0, 0.22, 0.18), over1px);
    col = mix(col, vec3(0.15, 0.95, 0.55), 1.0 - smoothstep(0.0, 0.7 * pxWorld, abs(dExact)));
#else
    // Split comparison: left = JFA 2D slice SDF, right = exact 2D slice SDF, bottom strip = error heatmap.
    float split = fragCoord.x / max(iResolution.x, 1.0);
    float dShow = (split < 0.5) ? dJfa : dExact;
    col = debugDistance(dShow);
    float seam = 1.0 - smoothstep(0.0, 1.5 / max(iResolution.x, 1.0), abs(split - 0.5));
    col = mix(col, vec3(0.95), seam);
    float barY = 0.14 * iResolution.y;
    if (fragCoord.y < barY) {
        col = debugHeat(clamp(pxErr / 2.5, 0.0, 1.0));
    }
    float hSeam = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - barY));
    col = mix(col, vec3(0.95), hSeam);
#endif

    // Subtle letterbox frame outside [0, 1] square slice domain
    if (aspectUV.x < 0.0 || aspectUV.x > 1.0 || aspectUV.y < 0.0 || aspectUV.y > 1.0) {
        col = vec3(0.08, 0.10, 0.12);
    }
    fragColor = vec4(col, 1.0);
}
