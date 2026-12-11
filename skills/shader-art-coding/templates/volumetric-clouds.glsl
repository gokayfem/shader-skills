// Cumulus at golden hour. Trace a finite slab with footprint-filtered density,
// a short march toward the sun and Beer-Powder lighting above layered ridges.
// @render time=4.0
// @variant QUALITY=1
// @variant QUALITY=3
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6
#define QUALITY 2      // 1 interactive | 2 balanced | 3 still
#define DEBUG_MODE 0   // 0 final | 4 march cost | 5 opacity / density | 6 direct / ambient

// ---- art controls ----
const vec3  SUN_DIR = normalize(vec3(0.63, 0.23, -0.80));
const vec3  SUN_COLOR = vec3(1.6, 0.80, 0.33);
const float CLOUD_BOTTOM = 1.5;
const float CLOUD_TOP = 3.2;
const float COVERAGE = 0.48;       // 0 = clear, 1 = overcast
const float DENSITY = 18.0;
const float WIND = 0.06;
const float EXPOSURE = 1.0;

#if QUALITY == 1
const int STEPS = 30;
const int LIGHT_STEPS = 2;
const int OCTAVES = 4;
#elif QUALITY == 3
const int STEPS = 96;
const int LIGHT_STEPS = 6;
const int OCTAVES = 6;
#else
const int STEPS = 52;
const int LIGHT_STEPS = 3;
const int OCTAVES = 5;
#endif

float cloudDensity(vec3 p, int octaves, float footprint) {
    float h = (p.y - CLOUD_BOTTOM) / (CLOUD_TOP - CLOUD_BOTTOM);
    float profile = smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.38, 1.0, h));
    if (profile <= 1.0 - COVERAGE) return 0.0;
    vec3 q = p * 0.74 + vec3(iTime * WIND, 0.0, 0.0);
    float n = saturate(0.5 + 0.9 * fbmVolumeLod(q, octaves, footprint * 0.74));
    return saturate((n * profile - (1.0 - COVERAGE)) / max(COVERAGE, 1e-4)) * DENSITY;
}

vec3 horizon(vec3 rd, float pixelAngle) {
    float mu = max(dot(rd, SUN_DIR), 0.0);
    vec3 sky = mix(vec3(1.2, 0.44, 0.15), vec3(0.028, 0.11, 0.3), smoothstep(0.0, 0.68, rd.y));
    sky += SUN_COLOR * (0.14 * pow(mu, 8.0) + 0.6 * pow(mu, 96.0) + 2.5 * pow(mu, 750.0));
    sky += SUN_COLOR * 12.0 * sunDisk(rd, SUN_DIR, 0.027, pixelAngle);
    if (rd.y < 0.13) {
        float az = atan(rd.x, -rd.z);
        for (int i = 0; i < 3; i++) {
            float layer = float(i);
            float ridge = 0.005 - 0.055 * layer + 0.11 * fbmLod(vec2(az * 5.0, 2.5 + 7.0 * layer), 7, 5.0 * pixelAngle);
            vec3 haze = mix(vec3(0.41, 0.21, 0.20), vec3(0.015, 0.023, 0.052), 0.49 * layer);
            haze *= 0.65 + 0.35 * smoothstep(-0.24, ridge, rd.y);
            haze += SUN_COLOR * pow(mu, 12.0) * (0.18 - 0.08 * layer);
            sky = mix(sky, haze, 1.0 - smoothstep(ridge - pixelAngle, ridge + pixelAngle, rd.y));
        }
    }
    return sky;
}

vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(0.0, 0.3, 0.0);
    mat3 cam = cameraMatrix(ro, ro + vec3(0.35, 0.32, -1.0), 0.0);
    vec3 rd = cameraRay(cam, uv, 1.6);
    float pixelAngle = 2.0 / (iResolution.y * 1.6);
#if DEBUG_MODE == 0
    vec3 sky = horizon(rd, pixelAngle);
#else
    vec3 sky = vec3(0.0);
#endif
    if (rd.y <= 0.0 || COVERAGE <= 0.0 || DENSITY <= 0.0) return sky;
    float t0 = (CLOUD_BOTTOM - ro.y) / rd.y;
    float t1 = min((CLOUD_TOP - ro.y) / rd.y, 30.0);
    if (t1 <= t0 || t0 >= 27.0) return sky;
    float dt = (t1 - t0) / float(STEPS);
    // Keep the sub-step offset fixed in screen space. There is no history pass to resolve animated noise.
    float t = t0 + dt * mix(0.44, 0.56, hash12(floor(fragCoord)));
    float mu = dot(rd, SUN_DIR);
    // Balance detail against aliasing along long, grazing rays. Shade the same
    // spectrum in both marches, with a coarser footprint for the light.
    float viewWidth = dt * mix(0.44, 0.75, rd.y);
    float phase = 4.0 * PI * phaseDualHG(mu, 0.67, -0.25, 0.65);
    vec3 radiance = vec3(0.0), transmittance = vec3(1.0);
    float lightAcc = 0.0, ambientAcc = 0.0;
    int steps = 0;
    const float lightDt = 1.55 / float(LIGHT_STEPS);
    for (int i = 0; i < STEPS; i++) {
        vec3 p = ro + rd * t;
        // Above the descending profile, even noise at its maximum cannot reach the threshold.
        float h = (p.y - CLOUD_BOTTOM) / (CLOUD_TOP - CLOUD_BOTTOM);
        if (smoothstep(0.38, 1.0, h) >= COVERAGE) break;
        float sigma = cloudDensity(p, OCTAVES, max(viewWidth, t * pixelAngle));
        if (sigma > 0.001) {
            float depth = 0.0;
            for (int j = 0; j < LIGHT_STEPS; j++) {
                vec3 q = p + SUN_DIR * ((float(j) + 0.5) * lightDt);
                depth += cloudDensity(q, 3, lightDt * 0.45) * lightDt;
            }
            vec3 sunlight = SUN_COLOR * phase * mix(exp(-depth), beerPowder(depth), 0.5 - 0.5 * mu);
            vec3 ambient = vec3(0.14, 0.17, 0.31) * (0.52 + 0.48 * h);
            float before = transmittance.x;
            volumeStep(radiance, transmittance, vec3(sigma), sigma * (sunlight + ambient), dt);
            lightAcc += luminance(sunlight) * (before - transmittance.x);
            ambientAcc += luminance(ambient) * (before - transmittance.x);
        }
        steps++;
        if (transmittance.x < 0.01) break;
        t += dt;
    }

#if DEBUG_MODE == 4
    return debugHeat(float(steps) / float(STEPS));
#elif DEBUG_MODE == 5
    float middle = cloudDensity(ro + rd * (t0 + 0.5 * (t1 - t0)), OCTAVES, max(viewWidth, 0.5 * (t0 + t1) * pixelAngle));
    return vec3(1.0 - transmittance.x, middle / max(DENSITY, 1e-4), 0.0);
#elif DEBUG_MODE == 6
    return vec3(lightAcc, 4.0 * ambientAcc, 0.0);
#else
    float fade = exp(-0.045 * t0) * (1.0 - smoothstep(12.0, 27.0, t0));
    return mix(sky, sky * transmittance + radiance, fade);
#endif
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = render(fragCoord);
#if DEBUG_MODE == 0
    col = linearToSrgb(tonemapAgX(col * EXPOSURE)) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
