// Ray-marched octahedral parallax impostor fragment shader with depth offset & shared wind/lighting.
in vec3 vWorldPos;
in vec4 vInstPosScale;
in vec4 vInstMeta;

uniform sampler2D uAlbedoTex;
uniform sampler2D uNormalTex;
uniform sampler2D uDepthTex;
uniform mat4 uViewProj;
uniform vec3 uCamPos;
uniform vec3 uBMin;
uniform vec3 uBMax;
uniform vec3 uTreeCenter;
uniform float uRadius;
uniform float uWindStrength;
uniform float uWindPhase;
uniform float uPrevWindPhase;

layout(location = 0) out vec4 outHdrCov;
layout(location = 1) out vec4 outNormalDepth;
layout(location = 2) out vec4 outPrevWorldRep;
layout(location = 3) out vec4 outMeta;

vec2 boxIntersect(vec3 ro, vec3 rd, vec3 halfExt) {
    vec3 invRd = 1.0 / mix(rd, vec3(1e-6), lessThan(abs(rd), vec3(1e-6)));
    vec3 t1 = (-halfExt - ro) * invRd;
    vec3 t2 = ( halfExt - ro) * invRd;
    vec3 tMin = min(t1, t2);
    vec3 tMax = max(t1, t2);
    float tN = max(max(tMin.x, tMin.y), tMin.z);
    float tF = min(min(tMax.x, tMax.y), tMax.z);
    if (tN > tF || tF < 0.0) return vec2(-1.0);
    return vec2(tN, tF);
}

void sampleAtlasFiltered(ivec2 cellIdx, vec2 uv, out vec3 albedo, out vec3 normal, out float ao, out float matId, out float thickness) {
    ivec2 origin = cellIdx * ATLAS_TILE;
    vec2 f = clamp(uv, vec2(0.0), vec2(1.0)) * float(ATLAS_TILE) - .5;
    ivec2 p0 = ivec2(floor(f));
    vec2 w = f - vec2(p0);

    // Keep the nearest covered hit as the material and depth reference.
    ivec2 center = origin + clamp(ivec2(floor(f + .5)), ivec2(0), ivec2(ATLAS_TILE - 1));
    vec4 ref = texelFetch(uDepthTex, center, 0);
    vec3 accA = vec3(0.0);
    vec3 accN = vec3(0.0);
    float accAo = 0.0, accM = 0.0, accTh = 0.0, wSum = 0.0;

    for (int dy = 0; dy <= 1; dy++) {
        for (int dx = 0; dx <= 1; dx++) {
            ivec2 tp = origin + clamp(p0 + ivec2(dx, dy), ivec2(0), ivec2(ATLAS_TILE - 1));
            vec4 aS = texelFetch(uAlbedoTex, tp, 0);
            if (aS.a > 0.5) {
                float bw = (dx == 0 ? (1.0 - w.x) : w.x) * (dy == 0 ? (1.0 - w.y) : w.y);
                vec4 nS = texelFetch(uNormalTex, tp, 0);
                vec4 dS = texelFetch(uDepthTex, tp, 0);
                // Do not bleed a background shoot through a foreground trunk.
                bw *= (1. - smoothstep(.024, .11, abs(dS.r-ref.r))) * (1. - step(.5,abs(dS.g-ref.g)));
                accA += srgbToLinear(aS.rgb) * bw;
                accN += (nS.rgb * 2.0 - 1.0) * bw;
                accAo += nS.a * bw;
                accM += dS.g * bw;
                accTh += dS.b * bw;
                wSum += bw;
            }
        }
    }
    if (wSum > 1e-4) {
        albedo = accA / wSum;
        normal = dot(accN,accN)>1e-10 ? normalize(accN) : vec3(0.,1.,0.);
        ao = accAo / wSum;
        matId = accM / wSum > 0.5 ? 1.0 : 0.0;
        thickness = accTh / wSum;
    } else {
        albedo = vec3(0.03, 0.07, 0.02);
        normal = vec3(0.0, 1.0, 0.0);
        ao = 0.5;
        matId = 1.0;
        thickness = 0.3;
    }
}

bool sampleSliceHit(ivec2 origin, vec2 uv, float rayDepth, out float surfDepth) {
    // Point-sample depth to avoid interpolating mid-air depth ramps across foreground/background gaps
    ivec2 px = clamp(ivec2(floor(clamp(uv, vec2(0.0), vec2(1.0)) * float(ATLAS_TILE))), ivec2(0), ivec2(ATLAS_TILE - 1));
    vec4 dS = texelFetch(uDepthTex, origin + px, 0);
    if (dS.a <= 0.5) return false;
    surfDepth = dS.r;
    return (rayDepth <= surfDepth && rayDepth >= surfDepth - IMPOSTOR_SHELL);
}

bool marchAtlasCell(ivec2 cellIdx, vec3 ro, vec3 rd, float tStart, float tEnd, vec3 worldBase, float seed,
                    out float hitT, out vec3 hitAlb, out vec3 hitNorm, out float hitAo, out float hitMat, out float hitThick) {
    vec3 cellViewDir = octDecode(vec2(cellIdx) / float(ATLAS_GRID - 1));
    vec3 right, up;
    cellOrthoBasis(cellViewDir, right, up);
    ivec2 origin = cellIdx * ATLAS_TILE;

    const int STEPS = 52;
    float dt = (tEnd - tStart) / float(STEPS);
    float prevT = tStart;
    bool found = false;
    float curT = tStart;
    float dummyD = 0.0;

    for (int i = 0; i < STEPS; i++) {
        curT = tStart + (float(i) + 0.5) * dt;
        vec3 p = ro + rd * curT;
        vec2 mw = treeMacroWindXZ(p.y, worldBase, uWindStrength, uWindPhase, seed);
        vec3 q = (p - vec3(mw.x, 0.0, mw.y)) - uTreeCenter;
        float u = 0.5 * dot(q, right) / uRadius + 0.5;
        float v = 0.5 * dot(q, up) / uRadius + 0.5;
        float d = dot(q, cellViewDir) / uRadius;
        if (u >= 0.0 && u <= 1.0 && v >= 0.0 && v <= 1.0) {
            if (sampleSliceHit(origin, vec2(u, v), d, dummyD)) {
                found = true;
                break;
            }
        }
        prevT = curT;
    }

    if (!found) return false;

    // 5-step binary refinement
    float lo = prevT, hi = curT;
    for (int b = 0; b < 5; b++) {
        float mid = 0.5 * (lo + hi);
        vec3 p = ro + rd * mid;
        vec2 mw = treeMacroWindXZ(p.y, worldBase, uWindStrength, uWindPhase, seed);
        vec3 q = (p - vec3(mw.x, 0.0, mw.y)) - uTreeCenter;
        float u = 0.5 * dot(q, right) / uRadius + 0.5;
        float v = 0.5 * dot(q, up) / uRadius + 0.5;
        float d = dot(q, cellViewDir) / uRadius;
        bool inside = false;
        if (u >= 0.0 && u <= 1.0 && v >= 0.0 && v <= 1.0) {
            inside = sampleSliceHit(origin, vec2(u, v), d, dummyD);
        }
        if (inside) hi = mid; else lo = mid;
    }

    hitT = hi;
    vec3 pHit = ro + rd * hitT;
    vec2 mwHit = treeMacroWindXZ(pHit.y, worldBase, uWindStrength, uWindPhase, seed);
    vec3 qHit = (pHit - vec3(mwHit.x, 0.0, mwHit.y)) - uTreeCenter;
    vec2 hitUv = vec2(0.5 * dot(qHit, right) / uRadius + 0.5, 0.5 * dot(qHit, up) / uRadius + 0.5);
    sampleAtlasFiltered(cellIdx, hitUv, hitAlb, hitNorm, hitAo, hitMat, hitThick);
    return true;
}

void main() {
    vec3 worldBase = vInstPosScale.xyz;
    float scale = vInstPosScale.w;
    float yaw = vInstMeta.x;
    float seed = vInstMeta.y;
    float tint = vInstMeta.z;

    vec3 ro = rotateYVec((uCamPos - worldBase) / scale, -yaw);
    vec3 pBox = rotateYVec((vWorldPos - worldBase) / scale, -yaw);
    vec3 rd = normalize(pBox - ro);

    vec3 bminPad = uBMin - vec3(0.15, 0.01, 0.15);
    vec3 bmaxPad = uBMax + vec3(0.15, 0.02, 0.15);
    vec3 boxCenter = 0.5 * (bminPad + bmaxPad);
    vec3 boxHalf = 0.5 * (bmaxPad - bminPad);
    vec2 span = boxIntersect(ro - boxCenter, rd, boxHalf);
    if (span.y <= 0.0) discard;
    float tStart = max(span.x, 0.0);
    float tEnd = span.y;

    vec3 viewDir = normalize(ro - uTreeCenter);
    vec2 gridUv = clamp(octEncode(viewDir) * float(ATLAS_GRID - 1), vec2(0.0), vec2(float(ATLAS_GRID - 1) - 1e-4));
    ivec2 cell = ivec2(floor(gridUv));
    vec2 frac = gridUv - vec2(cell);

    ivec2 c0, c1, c2;
    vec3 bary;
    if (frac.x + frac.y <= 1.0) {
        c0 = cell;
        c1 = cell + ivec2(1, 0);
        c2 = cell + ivec2(0, 1);
        bary = vec3(1.0 - frac.x - frac.y, frac.x, frac.y);
    } else {
        c0 = cell + ivec2(1, 1);
        c1 = cell + ivec2(1, 0);
        c2 = cell + ivec2(0, 1);
        bary = vec3(frac.x + frac.y - 1.0, 1.0 - frac.y, 1.0 - frac.x);
    }
    // Select dominant cell from enclosing octahedral triangle (avoids multi-view ghosting & 3x march cost)
    ivec2 bestCell = c0;
    if (bary.y >= bary.x && bary.y >= bary.z) bestCell = c1;
    else if (bary.z > bary.x && bary.z > bary.y) bestCell = c2;

    float tHit; vec3 albedo; vec3 localNorm; float ao; float matId; float thickness;
    if (!marchAtlasCell(bestCell, ro, rd, tStart, tEnd, worldBase, seed, tHit, albedo, localNorm, ao, matId, thickness)) {
        discard;
    }

    vec3 hitLocal = ro + rd * tHit;
    localNorm = normalize(localNorm);
    vec3 worldNorm = normalize(rotateYVec(localNorm, yaw));
    albedo *= tint;

    vec3 worldHit = worldBase + rotateYVec(hitLocal, yaw) * scale;
    vec2 mwCur = treeMacroWindXZ(hitLocal.y, worldBase, uWindStrength, uWindPhase, seed);
    vec2 mwPrev = treeMacroWindXZ(hitLocal.y, worldBase, uWindStrength, uPrevWindPhase, seed);
    vec3 localPrev = hitLocal + vec3(mwPrev.x - mwCur.x, 0.0, mwPrev.y - mwCur.y);
    vec3 prevWorldHit = worldBase + rotateYVec(localPrev, yaw) * scale;

    vec4 clip = uViewProj * vec4(worldHit, 1.0);
    gl_FragDepth = 0.5 * (clip.z / clip.w) + 0.5;

    vec3 hdr = shadeForestSurface(worldHit, worldNorm, uCamPos, albedo, ao, matId, thickness);
    float dist = length(worldHit - uCamPos);

    outHdrCov = vec4(hdr, 1.0);
    outNormalDepth = vec4(worldNorm, dist);
    outPrevWorldRep = vec4(prevWorldHit, REP_IMPOSTOR);
    outMeta = vec4(1.0, ao, matId, 0.0);
}
