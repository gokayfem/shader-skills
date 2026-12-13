#version 300 es
precision highp float;
precision highp int;

in vec2 vNdc;
out vec4 fragColor;

uniform mat4 uInvViewProjRot;
uniform vec3 uCamPos;
uniform vec3 uSunDir;
uniform float uPlanetRadius;
uniform float uTime;
uniform float EXPOSURE;
uniform int uMode;       // 0 = flat, 1 = sphere
uniform int uDebugMode;  // 0 final, 1 grayscale, 2 normals, 3 seam/LOD, 4 LOD heatmap
uniform int uLightMode;  // 0 default, 1 grazing, 2 sweep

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

float valueNoise3(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    return mix(
        mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), u.x),
            mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x), u.y),
        mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x),
            mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x), u.y),
        u.z
    );
}

float fbm3(vec3 p) {
    float sum = 0.0, amp = 0.5;
    for (int i = 0; i < 4; i++) {
        sum += amp * valueNoise3(p);
        p = p * 2.03 + vec3(13.7, -7.1, 5.3);
        amp *= 0.5;
    }
    return sum / 0.9375;
}

vec2 intersectSphere(vec3 ro, vec3 rd, float r) {
    float b = dot(ro, rd);
    float c = dot(ro, ro) - r * r;
    float disc = b * b - c;
    if (disc < 0.0) return vec2(-1.0);
    float s = sqrt(max(disc, 0.0));
    return vec2(-b - s, -b + s);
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

vec3 starField(vec3 rd) {
    vec3 grid = rd * 190.0;
    vec3 cell = floor(grid);
    vec3 f = fract(grid) - 0.5;
    vec3 rnd = hash33(cell);
    vec3 offset = (rnd - 0.5) * 0.65;
    float d = length(f - offset);
    float spark = (1.0 - smoothstep(0.01, 0.16, d)) * smoothstep(0.84, 0.995, rnd.x);
    vec3 tint = mix(vec3(0.75, 0.86, 1.0), vec3(1.0, 0.88, 0.72), rnd.y);
    return tint * spark * (0.45 + 1.8 * rnd.z * rnd.z);
}

vec3 sphereAtmosphereSky(vec3 ro, vec3 rd, vec3 sunDir) {
    float rGround = uPlanetRadius - 3.5;
    float rAtmo = uPlanetRadius + 54.0;
    float alt = max(length(ro) - uPlanetRadius, 0.0);

    vec2 atmoHit = intersectSphere(ro, rd, rAtmo);
    float starVis = smoothstep(38.0, 95.0, alt);
    vec3 spaceCol = vec3(0.014, 0.018, 0.026) + starField(rd) * starVis;

    float mu = dot(rd, sunDir);
    float sunDisc = smoothstep(0.99935, 0.99982, mu);

    spaceCol += vec3(0.32, 0.22, 0.14) * pow(max(mu, 0.0), 14.0) * 0.35;

    if (atmoHit.y <= 0.0) {
        return spaceCol + vec3(18.0, 14.5, 10.5) * sunDisc;
    }

    vec2 groundHit = intersectSphere(ro, rd, rGround);
    float tStart = max(atmoHit.x, 0.0);
    float tEnd = (groundHit.x > 0.0) ? min(atmoHit.y, groundHit.x) : atmoHit.y;
    if (tEnd <= tStart) {
        return spaceCol + vec3(18.0, 14.5, 10.5) * sunDisc;
    }

    const int STEPS = 14;
    float dt = (tEnd - tStart) / float(STEPS);
    float H = 5.6;
    vec3 betaR = vec3(0.014, 0.038, 0.096);
    float betaM = 0.011;

    float phaseR = 0.75 * (1.0 + mu * mu);
    float g = 0.76;
    float g2 = g * g;
    float phaseM = 1.5 * ((1.0 - g2) / (2.0 + g2)) * ((1.0 + mu * mu) / pow(max(1.0 + g2 - 2.0 * g * mu, 0.01), 1.5));

    vec3 scatter = vec3(0.0);
    vec3 trans = vec3(1.0);
    for (int i = 0; i < STEPS; i++) {
        float t = tStart + (float(i) + 0.5) * dt;
        vec3 p = ro + rd * t;
        float h = max(length(p) - rGround, 0.0);
        float dens = exp(-h / H);

        // Sun transmittance along limb
        float sunDot = dot(normalize(p), sunDir);
        // A shell sample can see past the ground tangent at altitude.
        float ratio = clamp(rGround / length(p), 0.0, 1.0);
        float horizon = -sqrt(max(0.0, 1.0 - ratio * ratio));
        float shadow = smoothstep(-0.035, 0.035, sunDot - horizon);
        float opticalSun = exp(-max(0.0, 0.55 - sunDot) * 2.1 * exp(-h / (H * 1.4)));
        vec3 sunT = shadow * mix(vec3(1.0, 0.52, 0.24), vec3(1.0, 0.96, 0.90), opticalSun);

        vec3 stepExt = (betaR + vec3(betaM * 1.15)) * dens * dt;
        vec3 stepTrans = exp(-stepExt);
        vec3 stepScatter = sunT * (betaR * phaseR + vec3(betaM) * phaseM) * 1.72;
        vec3 integ = (stepScatter / max(betaR + vec3(betaM * 1.15), vec3(1e-5))) * (1.0 - stepTrans);
        scatter += trans * integ;
        trans *= stepTrans;
    }

    // Fade stars behind bright daylight atmosphere
    float skyBright = clamp(dot(scatter, vec3(0.25, 0.55, 0.2)), 0.0, 1.0);
    vec3 bg = mix(spaceCol, vec3(0.0), smoothstep(0.015, 0.35, skyBright) * (1.0 - smoothstep(25.0, 180.0, alt)));
    // Re-add sun disk through atmospheric transmittance
    vec3 sunGlow = vec3(18.0, 14.5, 10.5) * sunDisc * trans;
    return bg * trans + scatter + sunGlow * (1.0 - smoothstep(0.0, 0.5, skyBright) * 0.25);
}

// Two differently sheared cloud decks. Horizon color shared with flat terrain.
vec3 flatSky(vec3 rd, vec3 sunDir) {
    float y = max(rd.y, 0.0);
    float mu = max(dot(rd, sunDir), 0.0);
    float dawn = 1.0 - smoothstep(0.12, 0.54, sunDir.y);
    vec3 horizon = mix(vec3(0.50, 0.64, 0.81), vec3(0.91, 0.52, 0.36), dawn)
                 + vec3(1.65, 0.86, 0.32) * pow(mu, 4.0);
    vec3 col = mix(horizon, vec3(0.019, 0.091, 0.245), 1.0 - exp(-8.6*y));
    vec2 q = rd.xz / (y + 0.055);
    q += vec2(0.012, -0.006) * uTime;
    float wind = fbm3(vec3(q * 0.72, 4.3));
    vec3 p = vec3(q * vec2(0.87, 1.6) + vec2(0.0, wind), 2.4);
    float deck = fbm3(p);
    float lace = fbm3(p * 4.35 + vec3(1.0, wind, 3.1));
    float vapor = smoothstep(0.41, 0.72, deck + 0.28 * (lace - 0.5));
    float silver = smoothstep(-0.09, 0.17, deck - fbm3(p + vec3(sunDir.xz * 0.16, 0.0)));
    vec3 ice = mix(vec3(0.96, 1.04, 1.18), vec3(1.74, 0.73, 0.33), dawn);
    vec3 cloud = mix(vec3(0.22, 0.21, 0.27), ice, 0.28 + 0.72 * silver);
    col = mix(col, cloud, 0.74 * vapor * smoothstep(0.01, 0.16, y));
    col += vec3(1.35, 0.70, 0.27) * pow(mu, 26.0);
    return col + vec3(8.5, 6.2, 4.2) * smoothstep(0.99968, 0.99991, mu);
}

void main() {
    vec4 rayClip = vec4(vNdc, 1.0, 1.0);
    vec4 rayWorld = uInvViewProjRot * rayClip;
    vec3 rd = normalize(rayWorld.xyz / max(abs(rayWorld.w), 1e-6));
    vec3 sunDir = normalize(uSunDir);

    if (uDebugMode == 1) {
        // Neutral grayscale sky background (strict R == G == B)
        float g = (uMode == 1) ? 0.16 : 0.34 + 0.14 * clamp(rd.y, 0.0, 1.0);
        fragColor = vec4(vec3(g), 1.0);
        return;
    }
    if (uDebugMode == 2) {
        // Neutral dark slate behind normal debug mesh
        fragColor = vec4(0.06, 0.07, 0.09, 1.0);
        return;
    }
    if (uDebugMode == 3 || uDebugMode == 4) {
        fragColor = vec4(0.04, 0.055, 0.075, 1.0);
        return;
    }

    vec3 col = (uMode == 1)
        ? sphereAtmosphereSky(uCamPos, rd, sunDir)
        : flatSky(rd, sunDir);

    col = linearToSrgb(tonemapACES(col * EXPOSURE));
    fragColor = vec4(col, 1.0);
}
