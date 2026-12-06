#version 300 es
precision highp float;
precision highp int;

in vec3 vRelPos;
in vec3 vWorldPos;
in vec3 vNormal;
in vec2 vPatchUV;

out vec4 fragColor;

uniform vec3 uCamPos;
uniform vec3 uSunDir;
uniform float uPlanetRadius;
uniform float uTime;
uniform float EXPOSURE;
uniform float SNOW_LINE;
uniform float SUN_ELEVATION;
uniform float SUN_AZIMUTH;
uniform float uGridSize;
uniform int uMode;          // 0 = flat, 1 = sphere
uniform int uDebugMode;     // 0 final, 1 grayscale, 2 normals, 3 seam/LOD highlight, 4 LOD heatmap
uniform int uLightMode;     // 0 default, 1 grazing, 2 sweep
uniform int uLevel;
uniform int uFace;
uniform int uStitchMask;    // bits 0..3: W, E, S, N
uniform ivec4 uEdgeLods;    // W, E, S, N neighbor min LOD
uniform ivec4 uEdgeMasks;   // x: cube-edge bits 0..3 (W, E, S, N)

uint pcgHash(uint v) {
    uint state = v * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}

float hash13(vec3 p) {
    uvec3 q = uvec3(ivec3(floor(p)));
    uint h = pcgHash(q.x + pcgHash(q.y + pcgHash(q.z)));
    return float(h >> 8u) * (1.0 / 16777216.0);
}

vec3 hash33(vec3 p) {
    uvec3 q = uvec3(ivec3(floor(p)));
    uint h0 = pcgHash(q.x + pcgHash(q.y + pcgHash(q.z)));
    uint h1 = pcgHash(h0 ^ 0x9e3779b9u);
    uint h2 = pcgHash(h1 ^ 0x85ebca6bu);
    return vec3(h0 >> 8u, h1 >> 8u, h2 >> 8u) * (1.0 / 16777216.0);
}

vec4 gradientNoise3D(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    vec3 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);

    vec3 g000 = hash33(i) * 2.0 - 1.0;
    vec3 g100 = hash33(i + vec3(1, 0, 0)) * 2.0 - 1.0;
    vec3 g010 = hash33(i + vec3(0, 1, 0)) * 2.0 - 1.0;
    vec3 g110 = hash33(i + vec3(1, 1, 0)) * 2.0 - 1.0;
    vec3 g001 = hash33(i + vec3(0, 0, 1)) * 2.0 - 1.0;
    vec3 g101 = hash33(i + vec3(1, 0, 1)) * 2.0 - 1.0;
    vec3 g011 = hash33(i + vec3(0, 1, 1)) * 2.0 - 1.0;
    vec3 g111 = hash33(i + vec3(1, 1, 1)) * 2.0 - 1.0;

    float v000 = dot(g000, f);
    float v100 = dot(g100, f - vec3(1, 0, 0));
    float v010 = dot(g010, f - vec3(0, 1, 0));
    float v110 = dot(g110, f - vec3(1, 1, 0));
    float v001 = dot(g001, f - vec3(0, 0, 1));
    float v101 = dot(g101, f - vec3(1, 0, 1));
    float v011 = dot(g011, f - vec3(0, 1, 1));
    float v111 = dot(g111, f - vec3(1, 1, 1));

    float kx = v100 - v000, ky = v010 - v000, kz = v001 - v000;
    float kxy = v000 - v100 - v010 + v110;
    float kyz = v000 - v010 - v001 + v011;
    float kzx = v000 - v100 - v001 + v101;
    float kxyz = -v000 + v100 + v010 - v110 + v001 - v101 - v011 + v111;

    float val = v000 + kx * u.x + ky * u.y + kz * u.z
              + kxy * u.x * u.y + kyz * u.y * u.z + kzx * u.z * u.x + kxyz * u.x * u.y * u.z;
    vec3 grad = g000 + (g100 - g000) * u.x + (g010 - g000) * u.y + (g001 - g000) * u.z
              + (g000 - g100 - g010 + g110) * u.x * u.y
              + (g000 - g010 - g001 + g011) * u.y * u.z
              + (g000 - g100 - g001 + g101) * u.z * u.x
              + (-g000 + g100 + g010 - g110 + g001 - g101 - g011 + g111) * u.x * u.y * u.z
              + du * vec3(kx + kxy * u.y + kzx * u.z + kxyz * u.y * u.z,
                          ky + kxy * u.x + kyz * u.z + kxyz * u.x * u.z,
                          kz + kyz * u.y + kzx * u.x + kxyz * u.x * u.y);
    return vec4(val, grad);
}

float fbm3(vec3 p) {
    float s = 0.0, a = 0.5;
    for (int i = 0; i < 4; i++) {
        s += a * gradientNoise3D(p).x;
        p = p * 2.03 + vec3(17.1, -9.3, 5.7);
        a *= 0.5;
    }
    return s / 0.9375;
}

float ridged3(vec3 p) {
    float s = 0.0, a = 0.5, w = 1.0, norm = 0.0;
    for (int i = 0; i < 4; i++) {
        float g = gradientNoise3D(p).x * 1.32;
        float n = max(0.0, 1.0 - sqrt(g * g + 0.0055));
        n *= n;
        s += a * n * w;
        norm += a;
        w = clamp(n * 1.95, 0.0, 1.0);
        p = p * 2.07 + vec3(11.3, 7.1, -15.9);
        a *= 0.5;
    }
    return s / norm;
}

vec3 tonemapACES(vec3 c) {
    c = max(c, 0.0) * mat3(
        0.59719, 0.35458, 0.04823,
        0.07600, 0.90834, 0.01566,
        0.02840, 0.13383, 0.83777
    );
    c = (c * (c + 0.0245786) - 0.000090537) / (c * (0.983729 * c + 0.4329510) + 0.238081);
    c = c * mat3(
        1.60475, -0.53108, -0.07367,
        -0.10208, 1.10813, -0.00605,
        -0.00327, -0.07276, 1.07602
    );
    return clamp(c, 0.0, 1.0);
}

vec3 linearToSrgb(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    vec3 lo = 12.92 * c;
    vec3 hi = 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055;
    return mix(lo, hi, step(vec3(0.0031308), c));
}

vec3 lodPalette(int lvl) {
    vec3 c0 = vec3(0.16, 0.28, 0.65);
    vec3 c1 = vec3(0.14, 0.56, 0.78);
    vec3 c2 = vec3(0.18, 0.74, 0.54);
    vec3 c3 = vec3(0.62, 0.82, 0.24);
    vec3 c4 = vec3(0.95, 0.66, 0.16);
    vec3 c5 = vec3(0.92, 0.30, 0.20);
    vec3 c6 = vec3(0.84, 0.20, 0.62);
    vec3 c7 = vec3(0.95, 0.88, 0.96);
    if (lvl <= 0) return c0;
    if (lvl == 1) return c1;
    if (lvl == 2) return c2;
    if (lvl == 3) return c3;
    if (lvl == 4) return c4;
    if (lvl == 5) return c5;
    if (lvl == 6) return c6;
    return c7;
}

void main() {
    // Combine uSunDir (for preset/sweep overrides) with live SUN_AZIMUTH / SUN_ELEVATION slider uniforms.
    vec3 sliderSun = vec3(cos(SUN_ELEVATION) * cos(SUN_AZIMUTH), sin(SUN_ELEVATION), cos(SUN_ELEVATION) * sin(SUN_AZIMUTH));
    vec3 sunDir = normalize(uLightMode == 0 ? sliderSun : (uSunDir + 1e-6 * sliderSun));
    vec3 geomN = normalize(vNormal);
    vec3 upDir = (uMode == 1) ? normalize(vWorldPos) : vec3(0.0, 1.0, 0.0);
    float alt = (uMode == 1) ? (length(vWorldPos) - uPlanetRadius) : vWorldPos.y;
    float dist = length(vRelPos);
    vec3 V = -vRelPos / max(dist, 1e-5);

    // Canonical coordinate for footprint-filtered micro-detail (100% continuous across all boundaries)
    vec3 sampleCoord = (uMode == 1) ? normalize(vWorldPos) * uPlanetRadius : vWorldPos;
    float footprint = max(length(fwidth(sampleCoord)), 0.0005);

    // Neutral grayscale debug mode: strict R == G == B
    if (uDebugMode == 1) {
        float ndl = max(dot(geomN, sunDir), 0.0);
        float skyFill = 0.5 + 0.5 * dot(geomN, upDir);
        float shade = 0.68 * (0.22 * skyFill + 0.82 * ndl);
        vec3 col = linearToSrgb(tonemapACES(vec3(shade * EXPOSURE)));
        fragColor = vec4(vec3(col.r), 1.0);
        return;
    }

    // Normal debug mode
    if (uDebugMode == 2) {
        fragColor = vec4(geomN * 0.5 + 0.5, 1.0);
        return;
    }

    // Multi-band Nyquist-filtered isotropic 3D micro-normals (identical scale/orientation on all 6 faces, 12 edges, 8 corners).
    // Branch on fade > 0.001 so distant/orbit pixels skip unused fine octaves (cuts shader cost without aliasing).
    const mat3 isoRot = mat3(0.00, 0.80, 0.60, -0.80, 0.36, -0.48, -0.60, -0.48, 0.64);
    float fMacro = 0.52;
    float fMed   = 2.35;
    float fFine  = 9.80;
    float fadeMacro = 1.0 - smoothstep(0.16, 0.42, footprint * fMacro);
    float fadeMed   = 1.0 - smoothstep(0.16, 0.42, footprint * fMed);
    float fadeFine  = 1.0 - smoothstep(0.15, 0.40, footprint * fFine);

    vec4 dMacro = vec4(0.0);
    vec4 dMed   = vec4(0.0);
    vec4 dFine  = vec4(0.0);
    if (fadeMacro > 0.001) dMacro = gradientNoise3D(sampleCoord * fMacro);
    if (fadeMed   > 0.001) dMed   = gradientNoise3D((isoRot * sampleCoord) * fMed);
    if (fadeFine  > 0.001) dFine  = gradientNoise3D(sampleCoord * fFine);

    vec3 gMacro = dMacro.yzw * 0.58 * fadeMacro;
    vec3 gMed   = (transpose(isoRot) * dMed.yzw) * 0.38 * fadeMed;
    vec3 gFine  = dFine.yzw * 0.22 * fadeFine;

    float slopeUp = clamp(dot(geomN, upDir), -1.0, 1.0);
    float seaBasin = (uMode == 1 ? (1.0 - smoothstep(-1.1, 0.25, alt)) : 0.0) * smoothstep(0.76, 0.94, slopeUp);
    float valleyTundra = (1.0 - smoothstep(0.2, 3.8, alt)) * smoothstep(0.74, 0.94, slopeUp);
    float snowNoise = fbm3(sampleCoord * 0.14);
    float snowFactor = smoothstep(SNOW_LINE - 1.2, SNOW_LINE + 2.0, alt + 1.45 * snowNoise)
                     * smoothstep(0.73, 0.91, slopeUp);

    vec3 rockBump = gMacro * 0.80 + gMed * 0.76 + gFine * 0.62;
    vec3 snowBump = gMacro * 0.14 + gMed * 0.30 + gFine * 0.36;
    vec3 microGrad = mix(rockBump, snowBump, snowFactor) * (1.0 - 0.62 * valleyTundra) * (1.0 - seaBasin);
    microGrad -= geomN * dot(microGrad, geomN);
    vec3 N = normalize(geomN - microGrad);

    // Seam / LOD wireframe & diagnostic highlight mode
    if (uDebugMode == 3 || uDebugMode == 4) {
        float ndl = max(dot(geomN, sunDir), 0.0);
        float lit = 0.25 + 0.75 * ndl;
        vec3 baseCol = (uDebugMode == 4)
            ? lodPalette(uLevel) * (0.35 + 0.65 * lit)
            : mix(vec3(0.14, 0.17, 0.21), vec3(0.55, 0.62, 0.70), snowFactor) * lit * 0.65;

        // Wireframe quad grid inside patch
        vec2 gUV = vPatchUV * uGridSize;
        vec2 gDist = abs(fract(gUV - 0.5) - 0.5) / max(fwidth(gUV), vec2(1e-4));
        float gridLine = 1.0 - min(min(gDist.x, gDist.y), 1.0);
        baseCol = mix(baseCol, vec3(0.75, 0.85, 0.95), gridLine * 0.22);

        // Patch edge distances (W: x=0, E: x=1, S: y=0, N: y=1)
        vec2 fwUV = max(fwidth(vPatchUV), vec2(1e-4));
        float dW = vPatchUV.x / fwUV.x;
        float dE = (1.0 - vPatchUV.x) / fwUV.x;
        float dS = vPatchUV.y / fwUV.y;
        float dN = (1.0 - vPatchUV.y) / fwUV.y;

        float edgeThick = 2.0;
        float wMask = 1.0 - smoothstep(0.5, edgeThick, dW);
        float eMask = 1.0 - smoothstep(0.5, edgeThick, dE);
        float sMask = 1.0 - smoothstep(0.5, edgeThick, dS);
        float nMask = 1.0 - smoothstep(0.5, edgeThick, dN);

        int stW = (uStitchMask & 1);
        int stE = (uStitchMask & 2);
        int stS = (uStitchMask & 4);
        int stN = (uStitchMask & 8);

        int ceW = (uEdgeMasks.x & 1);
        int ceE = (uEdgeMasks.x & 2);
        int ceS = (uEdgeMasks.x & 4);
        int ceN = (uEdgeMasks.x & 8);

        // Same-LOD patch boundary = cyan, 2:1 stitched LOD transition = bright amber, cube-face edge = magenta
        vec3 colW = ceW != 0 ? vec3(1.0, 0.18, 0.82) : (stW != 0 ? vec3(1.0, 0.62, 0.08) : vec3(0.20, 0.88, 1.0));
        vec3 colE = ceE != 0 ? vec3(1.0, 0.18, 0.82) : (stE != 0 ? vec3(1.0, 0.62, 0.08) : vec3(0.20, 0.88, 1.0));
        vec3 colS = ceS != 0 ? vec3(1.0, 0.18, 0.82) : (stS != 0 ? vec3(1.0, 0.62, 0.08) : vec3(0.20, 0.88, 1.0));
        vec3 colN = ceN != 0 ? vec3(1.0, 0.18, 0.82) : (stN != 0 ? vec3(1.0, 0.62, 0.08) : vec3(0.20, 0.88, 1.0));

        // Emphasize stitched/cube edges slightly wider
        if (stW != 0 || ceW != 0) wMask = 1.0 - smoothstep(0.5, 3.2, dW);
        if (stE != 0 || ceE != 0) eMask = 1.0 - smoothstep(0.5, 3.2, dE);
        if (stS != 0 || ceS != 0) sMask = 1.0 - smoothstep(0.5, 3.2, dS);
        if (stN != 0 || ceN != 0) nMask = 1.0 - smoothstep(0.5, 3.2, dN);

        baseCol = mix(baseCol, colW, wMask * 0.92);
        baseCol = mix(baseCol, colE, eMask * 0.92);
        baseCol = mix(baseCol, colS, sMask * 0.92);
        baseCol = mix(baseCol, colN, nMask * 0.92);

        // Cube corner beacon (both intersecting edges are cube edges)
        float cSW = float(ceW != 0 && ceS != 0) * (1.0 - smoothstep(1.0, 6.0, length(vec2(dW, dS))));
        float cSE = float(ceE != 0 && ceS != 0) * (1.0 - smoothstep(1.0, 6.0, length(vec2(dE, dS))));
        float cNW = float(ceW != 0 && ceN != 0) * (1.0 - smoothstep(1.0, 6.0, length(vec2(dW, dN))));
        float cNE = float(ceE != 0 && ceN != 0) * (1.0 - smoothstep(1.0, 6.0, length(vec2(dE, dN))));
        float cornerGlow = max(max(cSW, cSE), max(cNW, cNE));
        baseCol = mix(baseCol, vec3(1.0, 0.94, 0.25), cornerGlow);

        fragColor = vec4(clamp(baseCol, 0.0, 1.0), 1.0);
        return;
    }

    // ---- Final procedural alpine snow-ridge / planetary shading ----
    float macroTex = 0.5 + 0.5 * fbm3(sampleCoord * 0.28);
    float rockStrata = 0.5 + 0.5 * sin(alt * 3.2 + 3.8 * macroTex + 1.4 * dMed.x * fadeMed);
    float macroVal = (0.5 + 0.5 * dMacro.x) * fadeMacro + 0.5 * (1.0 - fadeMacro);
    float medVal   = (0.5 + 0.5 * dMed.x) * fadeMed + 0.5 * (1.0 - fadeMed);
    float fineVal  = (0.5 + 0.5 * dFine.x) * fadeFine + 0.5 * (1.0 - fadeFine);
    float microGrain = macroVal * 0.42 + medVal * 0.34 + fineVal * 0.24;

    // Granite crags, alpine tundra/slate valleys, oceanic glacial basins, and crisp wind-sculpted snow
    vec3 graniteDark = vec3(0.038, 0.044, 0.060);
    vec3 graniteWarm = vec3(0.245, 0.210, 0.178);
    vec3 rockCol = mix(graniteDark, graniteWarm, 0.24 + 0.58 * microGrain) * (0.68 + 0.42 * rockStrata);

    vec3 basinLow = mix(vec3(0.018, 0.068, 0.155), vec3(0.042, 0.118, 0.172), macroTex);
    vec3 alpineTundra = mix(vec3(0.088, 0.126, 0.088), vec3(0.162, 0.158, 0.118), macroTex);
    vec3 groundCol = mix(rockCol, alpineTundra, valleyTundra * 0.88);
    groundCol = mix(groundCol, basinLow, seaBasin * 0.94);

    // Cohesive granite buttress ribs & wind-scoured couloir rock outcrops (steep rocky ledges stay continuous without snow speckles)
    float cragField = ridged3(sampleCoord * 0.28);
    float cragRibs = smoothstep(0.32, 0.56, cragField + 0.05 * (macroVal - 0.5)) * smoothstep(0.89, 0.66, slopeUp);
    float snowMask = clamp(snowFactor * (1.0 - cragRibs * 0.96) * (1.0 - seaBasin), 0.0, 1.0);
    vec3 snowCol = mix(vec3(0.76, 0.85, 0.94), vec3(0.96, 0.98, 1.00), 0.36 + 0.64 * microGrain);
    vec3 albedo = mix(groundCol, snowCol, snowMask);

    // Lighting rig: warm low winter alpine sun + deep cobalt sky fill + crevice AO + snow SSS/glints
    float NoL = max(dot(N, sunDir), 0.0);
    float wrap = max((dot(N, sunDir) + 0.16) / 1.3456, 0.0);

    // Crevice / couloir ambient occlusion from macro rock relief and slope
    float creviceAO = clamp(0.58 + 0.42 * smoothstep(-0.32, 0.32, dMacro.x * fadeMacro) * (0.45 + 0.55 * slopeUp), 0.50, 1.0);
    creviceAO = mix(creviceAO, 1.0, max(seaBasin, valleyTundra * 0.72));

    // Planetary terminator attenuation in cube-sphere mode so night side gently drops into blue starlight
    float planetDay = (uMode == 1) ? smoothstep(-0.18, 0.24, dot(upDir, sunDir)) : 1.0;
    float twilight = (uMode == 1) ? smoothstep(-0.22, 0.05, dot(upDir, sunDir)) * (1.0 - smoothstep(0.05, 0.35, dot(upDir, sunDir))) : 0.0;
    vec3 sunCol = mix(vec3(1.96, 1.58, 1.24), vec3(2.2, 1.05, 0.48), twilight * 0.85) * planetDay;
    if (uLightMode == 1 || uLightMode == 2) {
        // Grazing mode: crisp warm raking sunlight
        sunCol = mix(vec3(2.24, 1.54, 1.00), vec3(2.2, 0.95, 0.42), twilight * 0.8) * planetDay;
    }

    vec3 skyAmb = vec3(0.115, 0.255, 0.525) * (0.12 + 0.88 * planetDay);
    vec3 bounceCol = vec3(0.14, 0.18, 0.26) * (0.10 + 0.90 * planetDay);
    float skyHemi = 0.5 + 0.5 * dot(N, upDir);

    // Cornice/crest wrap & glacial blue SSS glow at grazing sun
    float sss = pow(clamp(dot(V, -sunDir) * 0.5 + 0.5, 0.0, 1.0), 3.0) * snowMask * (0.25 + 0.75 * wrap) * planetDay;
    vec3 direct = sunCol * mix(NoL, wrap, snowMask * 0.14);
    vec3 ambient = mix(bounceCol, skyAmb, skyHemi) * creviceAO;
    vec3 lit = albedo * (direct + ambient) + vec3(0.12, 0.38, 0.65) * sss * 0.34;

    // Crystalline snow sheen + grazing snow catchlight glints + smooth oceanic specular
    vec3 H = normalize(sunDir + V);
    float NoH = max(dot(N, H), 0.0);
    float specPow = mix(mix(22.0, 56.0, snowMask), 110.0, seaBasin);
    float specAmp = mix(mix(0.05, 0.38, snowMask), 0.60, seaBasin) * NoL * planetDay;
    float glint = pow(NoH, 120.0) * (0.5 + 0.9 * max(dFine.x, 0.0)) * fadeFine * snowMask * NoL * planetDay * 0.45;
    lit += sunCol * (pow(NoH, specPow) * specAmp + glint);

    // Aerial perspective / horizon haze (orbit-to-ground continuous)
    float mu = dot(-V, sunDir);
    if (uMode == 1) {
        float camAlt = max(length(uCamPos) - uPlanetRadius, 0.0);
        float viewCos = max(dot(upDir, V), 0.05);
        float orbitFactor = smoothstep(25.0, 120.0, camAlt);
        float groundHaze = 1.0 - exp(-dist * 0.0046 * (0.35 + 0.65 * exp(-max(alt, 0.0) / 14.0)));
        float limbScatter = pow(1.0 - viewCos, 2.8) * 0.72 + 0.06;
        float hazeAmt = mix(groundHaze, clamp(limbScatter, 0.0, 0.78), orbitFactor);
        vec3 scatterCol = mix(vec3(0.26, 0.48, 0.80), vec3(0.76, 0.66, 0.56), pow(max(mu, 0.0), 4.0) * 0.65);
        scatterCol *= (0.10 + 0.90 * planetDay);
        lit = mix(lit, scatterCol, hazeAmt);
    } else {
        float heightFade = exp(-max(alt, 0.0) * 0.045);
        float expFog = 1.0 - exp(-dist * 0.0022 * (0.55 + 0.45 * heightFade));
        float farFade = smoothstep(230.0, 360.0, dist);
        float hazeAmt = max(expFog, farFade);
        vec3 fogCol = mix(vec3(0.46, 0.60, 0.78), vec3(0.84, 0.72, 0.58), pow(max(mu, 0.0), 5.0) * 0.55);
        lit = mix(lit, fogCol, clamp(hazeAmt, 0.0, 1.0));
    }

    vec3 outCol = linearToSrgb(tonemapACES(lit * EXPOSURE));
    fragColor = vec4(outCol, 1.0);
}
