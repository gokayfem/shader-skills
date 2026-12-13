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

// Match terrain-lod.js gradDot3 on signed cells via modulo-2^32 arithmetic.
vec3 meshHash(vec3 p) {
    uvec3 v = uvec3(ivec3(p)) * 1664525u + 1013904223u;
    v.x += v.y*v.z;
    v.y += v.z*v.x;
    v.z += v.x*v.y;
    v ^= v >> 16u;
    v.x += v.y*v.z;
    v.y += v.z*v.x;
    v.z += v.x*v.y;
    return vec3(v >> 8u) * (1.0/16777216.0);
}

float meshNoise(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    vec3 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);

    vec3 g000 = meshHash(i) * 2.0 - 1.0;
    vec3 g100 = meshHash(i + vec3(1, 0, 0)) * 2.0 - 1.0;
    vec3 g010 = meshHash(i + vec3(0, 1, 0)) * 2.0 - 1.0;
    vec3 g110 = meshHash(i + vec3(1, 1, 0)) * 2.0 - 1.0;
    vec3 g001 = meshHash(i + vec3(0, 0, 1)) * 2.0 - 1.0;
    vec3 g101 = meshHash(i + vec3(1, 0, 1)) * 2.0 - 1.0;
    vec3 g011 = meshHash(i + vec3(0, 1, 1)) * 2.0 - 1.0;
    vec3 g111 = meshHash(i + vec3(1, 1, 1)) * 2.0 - 1.0;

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
    return val;
}

float reliefRibs(vec3 p, int count) {
    const mat3 rot = mat3(0.0,-0.8,-0.6, 0.8,0.36,-0.48, 0.6,-0.48,0.64);
    float amp=0.5, total=0.0, w=1.0, norm=0.0;
    for(int i=0; i<4; ++i) {
        if(i>=count) break;
        float g=meshNoise(p)*1.32;
        float r=max(0.0,1.0-sqrt(g*g+0.0055));
        r*=r;
        total+=amp*r*w;
        norm+=amp;
        w=min(1.0,r*1.95);
        amp*=0.5;
        p=rot*p*2.07+vec3(11.31,7.19,-15.93);
    }
    return total/norm;
}

// Dominant relief from sampleHeightFlat / sampleHeightSphere. Omit distant
// valley and continental residuals, cancel the local error at the receiver.
float divideHeight(vec3 p) {
    if(uMode==1) {
        vec3 d=normalize(p);
        float plane=(d.x-d.y)*0.70710678+0.091*meshNoise(d*5.8);
        float mask=smoothstep(0.20,0.78,d.z*0.6+0.55*(d.x+d.y)*0.7071);
        return mask*exp(-plane*plane/0.0065)*(5.6+4.4*reliefRibs(d*8.2,3));
    }
    float d=p.x-14.0*sin(0.032*p.z)-5.5*sin(0.079*p.z);
    float flank=exp(-(sqrt(d*d+2.2)-1.48324)/(34.0-11.0*smoothstep(-4.0,4.0,d)));
    float crest=10.2+2.8*sin(p.z*0.025)+2.2*meshNoise(vec3(p.z*0.048,1.3,4.7));
    float ribs=reliefRibs(vec3(p.x*0.058,1.15,p.z*0.058),4);
    float buttress=reliefRibs(vec3(p.x*0.13-2.3,0.42,p.z*0.13+1.7),3);
    return crest*flank+(0.65+2.2*flank)*ribs+(0.35+0.9*flank)*buttress;
}

float divideVisibility(vec3 p, vec3 sun, float alt, float footprint) {
    float h=divideHeight(p);
    float vis=1.0;
    float d=max(0.65,1.4*footprint);
    for(int i=0;i<11;i++){
        vec3 q=p+sun*d;
        float rise=uMode==1 ? length(q)-uPlanetRadius-alt : q.y-alt;
        float gap=rise+h-divideHeight(q);
        vis=min(vis,smoothstep(-0.085,0.055,(gap+0.18)/d));
        if(vis<0.01 || d>42.0) break;
        d*=1.54;
    }
    return vis;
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
    // Geometric mean of the two projected pixel spans keeps cross-slope
    // detail at grazing angles while bounding anisotropy to four to one.
    float dx = length(dFdx(sampleCoord)), dy = length(dFdy(sampleCoord));
    float footprint = max(0.0005,max(sqrt(dx*dy),0.5*max(dx,dy)));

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

    // Folded strata use altitude and world coordinates even on the cube.
    // Fade the bed perturbation before the compressed axis undersamples.
    vec3 dip = vec3(0.32, 0.0, -0.16);
    float bed = alt + dot(sampleCoord,dip);
    float cutFade = 1.0 - smoothstep(0.20,0.72,footprint*4.8);
    vec4 cut = vec4(0.0);
    if(cutFade>0.001)
        cut = gradientNoise3D(1.45*sampleCoord + vec3(0.0,4.6*bed,0.0));
    vec3 bedGrad = (1.45*cut.yzw + 4.6*cut.z*(upDir+dip))*0.10*cutFade;
    float grain = 0.65*dMacro.x*fadeMacro + 0.52*dMed.x*fadeMed
                + 0.37*dFine.x*fadeFine + 0.55*cut.x*cutFade;
    float joint = 1.0 - smoothstep(0.01,0.14,abs(cut.x));
    float fissure = joint*cutFade*smoothstep(-0.13,0.24,dMacro.x*fadeMacro);
    // Wind-packed ripples and chips, projected in world space. Retain
    // their contribution to roughness when the normal map fades.
    float chipsFade = 1.0 - smoothstep(0.18,0.57,footprint*18.0);
    vec4 chips = vec4(0.0);
    if(chipsFade>0.001) chips = gradientNoise3D(isoRot*sampleCoord*18.0);
    grain += 0.33*chips.x*chipsFade;
    // Angular rock ribs. Differentiate a rounded absolute value to turn
    // the gradients across the crest, then project onto the mesh tangent.
    vec3 ribs = vec3(0.0);
    float ravine = 0.0;
    vec3 rp = sampleCoord*0.87 + vec3(1.5,2.7,1.6);
    mat3 basis = mat3(1.0);
    float weight = 0.44;
    float cell = footprint*0.87;
    for(int j=0;j<5;j++){
        float keep = 1.0-smoothstep(0.28,0.86,cell);
        if(keep<=0.001) break;
        vec4 field = gradientNoise3D(rp);
        float folded = sqrt(field.x*field.x+0.0007);
        ravine += (folded-0.147)*weight*keep;
        ribs -= (transpose(basis)*field.yzw)*(field.x/folded)*keep*0.39;
        rp = isoRot*rp*2.07 + vec3(11.31,7.19,-15.93);
        basis = isoRot*basis;
        weight *= 0.67;
        cell *= 2.07;
    }
    grain -= 1.25*ravine;
    float mineral = smoothstep(-0.34,0.34,grain + 0.44*snowNoise);
    vec3 rock = mix(vec3(0.023,0.022,0.030),vec3(0.23,0.174,0.133),mineral)
              * (1.0-0.51*fissure);
    vec3 tundra = mix(vec3(0.046,0.072,0.052),vec3(0.174,0.138,0.064),mineral);
    vec3 ground = mix(rock,tundra,valleyTundra);
    ground = mix(ground,vec3(0.013,0.081,0.124),seaBasin);

    // Wind exposure is fixed to the world. More sheltered ledges keep snow.
    float lee = dot(geomN-upDir,vec3(0.72,0.16,-0.48));
    float hold = slopeUp+0.11*grain+0.27*lee+0.39*snowNoise+0.18*cut.x*cutFade+0.79*ravine;
    float frost = smoothstep(SNOW_LINE-1.1,SNOW_LINE+1.2,alt+1.6*snowNoise+grain);
    float snow = frost*smoothstep(0.76,0.89,hold)*(1.0-seaBasin);
    vec3 albedo = mix(ground,vec3(0.84,0.92,1.0)*(0.96+0.11*mineral),snow);
    vec3 relief = ribs + gMacro*0.37 + gMed*0.97 + gFine*1.35 + bedGrad + 0.23*chipsFade*(transpose(isoRot)*chips.yzw);
    vec3 powder = ribs*0.31 + gMacro*0.08 + gMed*0.32 + gFine*0.65 + 0.09*chipsFade*(transpose(isoRot)*chips.yzw);
    vec3 slope = mix(relief,powder,snow)*(1.0-0.62*valleyTundra)*(1.0-seaBasin);
    vec3 N = normalize(geomN - slope + geomN*dot(geomN,slope));

    float elevation = dot(upDir,sunDir);
    float day = uMode==1 ? smoothstep(-0.16,0.20,elevation) : 1.0;
    float dawn = 1.0-smoothstep(0.12,0.54,elevation);
    vec3 sunlight = mix(vec3(2.52,2.24,1.88),vec3(4.05,1.42,0.42),dawn)*day;
    float ndl = max(0.0,dot(N,sunDir));
    float visible = 1.0;
    float local = 1.0-smoothstep(0.55,1.6,footprint);
    if(local>0.001 && ndl>0.0 && day>0.0 && elevation<0.9)
        visible = mix(1.0,divideVisibility(vWorldPos,sunDir,alt,footprint),
                      local*(1.0-smoothstep(0.66,0.9,elevation)));
    float occlusion = (0.66+0.34*mineral)*(0.41+0.59*max(slopeUp,0.0));
    vec3 skyFill = mix(vec3(0.064,0.133,0.31),vec3(0.085,0.18,0.39),day)
                 * (0.04+0.96*day)*mix(occlusion,1.0,seaBasin);
    vec3 lit = albedo*(skyFill+sunlight*visible*ndl);
    vec3 halfSum = sunDir+V;
    float nh = clamp(dot(N,halfSum)/max(1e-5,length(halfSum)),0.0,1.0);
    float sheen = mix(0.034,0.18+0.06*chipsFade,snow)*pow(nh,46.0)+0.75*seaBasin*pow(nh,128.0);
    lit += sunlight*visible*ndl*sheen;

    float mu = clamp(dot(-V,sunDir),0.0,1.0);
    if(uMode==1){
        float orbit = smoothstep(22.0,125.0,length(uCamPos)-uPlanetRadius);
        float limb = pow(1.0-clamp(dot(upDir,V),0.0,1.0),2.8);
        float haze = mix(1.0-exp(-dist*0.0046),0.055+0.73*limb,orbit);
        vec3 air = mix(vec3(0.18,0.35,0.72),vec3(1.16,0.46,0.16),dawn*0.55+0.4*pow(mu,5.0));
        lit = mix(lit,air*(0.025+0.975*day),haze);
    }else{
        // Midpoint quadrature through an inversion with a wind-sheared top.
        float tau = 0.0024*dist;
        for(int i=0;i<6;i++){
            vec3 p = vWorldPos + V*dist*((float(i)+0.5)/6.0);
            float h = p.y+2.8*gradientNoise3D(p*0.074+vec3(0.012*uTime,0.0,0.0)).x;
            tau += 0.009*dist*exp(-0.44*max(0.0,h-3.5));
        }
        vec3 horizon = mix(vec3(0.50,0.64,0.81),vec3(0.91,0.52,0.36),dawn)
                     + vec3(1.65,0.86,0.32)*pow(mu,4.0);
        vec3 mist = mix(vec3(0.235,0.324,0.51),horizon,0.18+0.62*pow(mu,3.0));
        lit = mix(lit,mist,1.0-exp(-tau));
        lit = mix(lit,horizon,smoothstep(145.0,300.0,dist));
    }

    vec3 outCol = linearToSrgb(tonemapACES(lit * EXPOSURE));
    fragColor = vec4(outCol, 1.0);
}
