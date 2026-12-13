// Open ocean at golden hour under a physically based sky.
// Shows: a sum of dispersive exp-sine waves with analytic slope and curvature (normals and foam with no extra samples),
// a heightfield tracer clipped to the wave slab, distance filtering that hands the slope of vanished waves to GGX
// roughness (the glitter path widens with distance), simplex flow-noise ripples, Fresnel sky reflection, a sun glint,
// light glowing through thin crests, curvature foam broken up by billow noise, aerial perspective, AgX.
// Units are meters; the atmosphere functions take kilometers.
// A passing cutter sets the scale. Its heel, silhouette and reflection follow the swell.
// @render time=12.5

#define DEBUG_MODE 0   // 0 final | 1 height | 2 normals | 3 foam mask | 4 trace steps | 5 fresnel | 6 light terms

// ---- art controls ----
const vec3  SUN_DIR = normalize(vec3(0.288, 0.145, -1.0));    // low sun ahead of the camera, a little to the right
const float SUN_INTENSITY = 20.0;
const float WIND_ANGLE = 2.07;         // direction the waves travel, radians from +X toward +Z (camera looks down -Z)
const float SWELL_LENGTH = 34.0;       // longest wavelength, meters
const float SWELL_HEIGHT = 1.06;       // amplitude of the longest wave, meters
const float CHOP = 0.743;                // amplitude ratio between successive waves: higher = choppier
const float CREST_SHARPNESS = 2.4;     // 1 rolling swell .. 3 peaky crests
const float RIPPLE = 0.0065;           // capillary ripple amplitude, meters
const float FOAM_AMOUNT = 1.0;
const vec3  WATER_DEEP = vec3(0.005, 0.064, 0.082);      // linear albedo of the deep body
const vec3  WATER_GLOW = vec3(0.014, 0.35, 0.42);       // color of sunlight scattered through thin crests
const float HAZE = 15.0;               // aerial perspective strength (multiplies sea-level air extinction)
const float CAMERA_HEIGHT = 3.03;      // meters above mean sea level
const float EXPOSURE = 1.12;
const float FOCAL = 2.24;

const float BOAT_RANGE = 96.0;        // meters along -Z
const float BOAT_SPEED = 1.65;         // meters per second toward +X

vec2 boatTrack() {
    return vec2(-49.0 + BOAT_SPEED * iTime, -BOAT_RANGE);
}

const float GRAVITY = 9.81;
const float WAVELENGTH_RATIO = 0.8;    // wavelength ratio between successive waves
const int   TRACE_WAVES = 15;          // waves in the traced surface
const int   SHADE_WAVES = 28;          // waves in the shading normal (adds fine chop)
const int   FOAM_WAVES = 6;            // waves whose crests make foam
const float TRACE_FAR = 400.0;         // beyond this, intersect the mean plane and rely on filtering

// Wave i of the sum: unit direction, wavenumber, amplitude and phase. Wavelengths fall geometrically from the swell;
// long waves run with the wind, short chop spreads wider around it.
void wave(int i, out vec2 dir, out float k, out float amp, out float phase) {
    float fi = float(i);
    vec3 h = hash32(vec2(fi, 17.0));
    float a = WIND_ANGLE + mix(0.35, 1.3, min(fi / 12.0, 1.0)) * (2.0 * h.x - 1.0);
    dir = vec2(cos(a), sin(a));
    k = TAU / (SWELL_LENGTH * pow(WAVELENGTH_RATIO, fi) * mix(0.85, 1.15, h.y));
    amp = SWELL_HEIGHT * pow(CHOP, fi);
    phase = TAU * h.z;
}

// Deep-water dispersion: a wave of wavenumber k moves at angular frequency sqrt(g k), so long swell outruns chop.
float wavePhase(vec2 dir, float k, float phase, vec2 xz) {
    return k * dot(dir, xz) - sqrt(GRAVITY * k) * iTime + phase;
}

// How much of a wave survives filtering: 1 while its wavelength spans 6+ pixel footprints, 0 below 2.
// A pixel covers an ellipse on the water: fp.zw = its size across and along the view, fp.xy = the unit view
// direction projected on the water. At grazing angles it is far longer along the view, which is where waves alias.
float waveKeep(vec2 dir, float k, vec4 fp) {
    float footprint = length(vec2(dot(dir, vec2(-fp.y, fp.x)) * fp.z, dot(dir, fp.xy) * fp.w));
    return smoothstep(2.0, 6.0, TAU / (k * footprint));
}

// Exp-sine profile: sharp crests, broad troughs. exp(s (sin - 1)) - 0.3 keeps the mean level near 0.
// Waves too small for the footprint are faded out, so distant geometry does not alias into streaks.
float oceanHeight(vec2 xz, int count, vec4 fp) {
    float h = 0.0;
    for (int i = ZERO; i < SHADE_WAVES; i++) {
        if (i >= count) break;
        vec2 dir; float k, amp, phase;
        wave(i, dir, k, amp, phase);
        h += waveKeep(dir, k, fp) * amp * (exp(CREST_SHARPNESS * (sin(wavePhase(dir, k, phase, xz)) - 1.0)) - 0.3);
    }
    return h;
}

// Steepest slope one wave of amplitude a and wavenumber k can reach: a k max|s cos(t) e^(s (sin(t) - 1))|.
float profileMaxSlope() {
    float s = CREST_SHARPNESS;
    float sn = (sqrt(1.0 + 4.0 * s * s) - 1.0) / (2.0 * s);
    return s * sqrt(1.0 - sn * sn) * exp(s * (sn - 1.0));
}

// Bounds of the traced surface: vec3(lowest height, highest height, steepest slope).
vec3 oceanBounds() {
    float ampSum = 0.0, slopeSum = 0.0;
    for (int i = ZERO; i < TRACE_WAVES; i++) {
        vec2 dir; float k, amp, phase;
        wave(i, dir, k, amp, phase);
        ampSum += amp;
        slopeSum += amp * k;
    }
    return vec3(-0.3 * ampSum, 0.7 * ampSum, slopeSum * profileMaxSlope());
}

// Ray vs the traced wave surface. The surface lies inside the slab bounds.x <= y <= bounds.y, so clip the ray to it,
// then step by the height gap over the fastest rate the gap can close (the ray's descent plus the steepest slope times
// its horizontal speed). The slope bound is relaxed by 0.6 for speed; a secant step refines the crossing.
// Returns vec2(t, steps); t < 0 when the ray reaches TRACE_FAR first.
vec2 traceOcean(vec3 ro, vec3 rd, vec3 bounds, vec4 pixelSpread) {
    if (rd.y >= 0.0) return vec2(-1.0, 0.0);
    float t = max((ro.y - bounds.y) / -rd.y, 0.0);
    float tEnd = min((ro.y - bounds.x) / -rd.y, TRACE_FAR);
    if (t >= tEnd) return vec2(-1.0, 0.0);
    float closing = -rd.y + 0.6 * bounds.z * length(rd.xz);
    float tPrev = t, gapPrev = 1e10;
    for (int i = ZERO; i < 200; i++) {
        vec3 p = ro + rd * t;
        float gap = p.y - oceanHeight(p.xz, TRACE_WAVES, pixelSpread * vec4(1.0, 1.0, t, t));
        if (gap < 0.0) return vec2(mix(tPrev, t, gapPrev / (gapPrev - gap)), float(i));
        if (t >= tEnd) return vec2(-1.0, float(i + 1));
        tPrev = t;
        gapPrev = gap;
        t = min(t + max(gap / closing, max(0.0012 * t, 0.002)), tEnd);
    }
    return vec2(-1.0, 200.0);
}

// Shading detail at xz: height, slope and Laplacian of all SHADE_WAVES, each wave faded out as its wavelength nears
// the pixel footprint. Returns vec4(height, dh/dx, dh/dz, laplacian). lostSlope2 collects the slope variance of the
// faded waves (it becomes roughness); crest is the convexity of the big waves, 1 where all their crests meet (foam).
vec4 oceanDetail(vec2 xz, vec4 fp, out float lostSlope2, out float crest, out vec2 orbit, out float trail) {
    const float slopeRms = 0.3 + 0.06 * CREST_SHARPNESS;   // RMS of the profile's slope per unit a k
    vec4 s = vec4(0.0);
    lostSlope2 = 0.0;
    crest = 0.0;
    trail = 0.0;
    orbit = vec2(0.0);
    float crestMax = 0.0;
    for (int i = ZERO; i < SHADE_WAVES; i++) {
        vec2 dir; float k, amp, phase;
        wave(i, dir, k, amp, phase);
        float keep = waveKeep(dir, k, fp);
        float theta = wavePhase(dir, k, phase, xz);
        float sn = sin(theta), cs = cos(theta);
        float e = exp(CREST_SHARPNESS * (sn - 1.0));
        float d1 = CREST_SHARPNESS * cs * e;                                      // dW/dtheta
        float d2 = CREST_SHARPNESS * (CREST_SHARPNESS * cs * cs - sn) * e;        // d2W/dtheta2
        s += keep * amp * vec4(e - 0.3, k * d1 * dir, k * k * d2);
        lostSlope2 += (1.0 - keep) * (amp * k * slopeRms) * (amp * k * slopeRms);
        if (i < FOAM_WAVES) {
            // Inverse horizontal orbital excursion of a surface parcel.
            orbit += amp * keep * cs * dir;
            // Reconstruct recent compression behind a travelling crest.
            float old = theta + 0.46*(sqrt(GRAVITY*k)-k*0.58);
            float snOld = sin(old);
            trail += keep*amp*k*k*CREST_SHARPNESS*max(snOld,0.0)
                   * exp(6.0*(snOld-1.0));
            crest -= keep * amp * k * k * d2;
            crestMax += amp * k * k * CREST_SHARPNESS;   // a crest's curvature: -W'' = s at the top
        }
    }
    trail /= max(crestMax, 1e-6);
    crest /= max(crestMax, 1e-6);
    return s;
}

// Transmittance from a point at heightKm toward dir, through the atmosphere (colors the sunlight).
vec3 sunTransmittance(float heightKm, vec3 dir) {
    vec3 ro = vec3(0.0, ATMOSPHERE_GROUND_KM + heightKm, 0.0);
    if (iSphere(ro, dir, vec3(0.0), ATMOSPHERE_GROUND_KM).x > 0.0) return vec3(0.0);
    float tl = iSphere(ro, dir, vec3(0.0), ATMOSPHERE_TOP_KM).y;
    vec3 depth = vec3(0.0);
    for (int i = 0; i < 12; i++) {
        vec3 q = ro + dir * ((float(i) + 0.5) * tl / 12.0);
        depth += atmosphereExtinction(atmosphereDensity(length(q) - ATMOSPHERE_GROUND_KM)) * tl / 12.0;
    }
    return exp(-depth);
}

// Three receding headlands. Each has its own angular profile and a
// progressively thicker veil of sea mist. Use the same skyline in reflection.
vec3 headlands(vec3 sky, vec3 d, float aa) {
    float x = d.x / max(-d.z, 0.3);
    float y = d.y / max(-d.z, 0.3);
    if (y > 0.21) return sky;
    float sunDist = length(d.xz-SUN_DIR.xz);
    vec3 haze = (vec3(0.27,0.33,0.39)+vec3(1.64,0.75,0.26)*exp(-4.0*sunDist))*SUN_INTENSITY/20.0;
    for (int i=0; i<3; ++i) {
        float j = float(i);
        vec2 q = vec2(7.0*x,17.3*j+5.2);
        float massif = max(0.0,abs(x-0.09)-0.235*j);
        float h = -0.019 + 0.175*massif - j*0.025
                + 0.048*fbm(q,7,2.13,0.53) + 0.011*fbm(q*4.0,4);
        float ridge = smoothstep(-aa,aa,h-y);
        // Light catches spurs between shadowed gullies. Follow each
        // ridge downhill with a different lateral drift and fog depth.
        float mist = 0.34*exp(-1.36*j) + 0.32*exp(-38.0*max(y,0.0));
        vec3 rock = vec3(0.017,0.033,0.059) * (1.4-0.46*j) * SUN_INTENSITY/20.0;
        if (ridge>0.0 && aa<0.012) {
            vec2 uv = vec2(x+0.48*y*sign(x-0.1), y);
            float fold = fbm(uv*vec2(21.0,7.0)+j*35.0,5);
            vec2 g = uv*vec2(62.0,18.0)+j*71.2 + 1.9*fold;
            float spur = fbm(g,5);
            float face = smoothstep(-0.06,0.38,spur+0.68*fold);
            float rim = exp(-30.0*max(h-y,0.0));
            float snow = smoothstep(0.072,0.105,y+0.043*spur-0.03*j);
            rock += vec3(0.44,0.33,0.25)*(0.08+0.32*snow)*face*rim*SUN_INTENSITY/20.0;
            mist += 0.063*fold + 0.052*fbm(uv*vec2(6,62),4);
        }
        sky = mix(sky,rock + haze*mist,ridge);
    }
    return sky;
}

// A cloud shelf in a finite slab. Integrate the illuminated rims and
// shaded cores front to back. Skip fine erosion for rough reflections.
float vapor(vec3 p, int octaves) {
    float f = 0.0, a = 0.53;
    for (int i=0; i<7; ++i) {
        if (i>=octaves) break;
        f += a*(valueNoise(p)-0.5);
        p.xy = mat2(0.8,0.6,-0.6,0.8)*p.xy;
        p = p*2.08 + 13.7;
        a *= 0.54;
    }
    return f;
}

vec3 evening(vec3 d, float viewKm, bool reflected) {
    float r = length(d - SUN_DIR);
    float high = smoothstep(0.0, 0.39, d.y);
    vec3 clear = atmosphereSky(d, SUN_DIR, viewKm, SUN_INTENSITY);
    clear *= mix(vec3(0.88, 0.74, 0.64), vec3(0.29, 0.55, 0.96), high);
    float light = SUN_INTENSITY / 20.0;
    vec3 gold = vec3(1.0, 0.49, 0.17) * light;
    clear += gold * (0.015 / (r*r + 0.001) + 1.2 * exp(-6.0*r));
    vec3 sum = vec3(0.0);
    float trans = 1.0;
    int steps = reflected ? 5 : 24;
    vec3 wind = vec3(0.009*iTime,0.0,-0.003*iTime);
    float bank = 0.16*smoothstep(0.018,0.21,d.y) - 0.003 - 0.43*exp(-25.0*r*r);
    for (int i=0; i<24; ++i) {
        if (i>=steps || trans < 0.012) break;
        float u = (float(i)+0.5)/float(steps);
        vec3 p = d*(2.6+u*2.3)*vec3(1.2,2.85,0.85) + vec3(12.6,4.1,3.6) + wind;
        float f = vapor(p, reflected ? 3 : 7)+bank-0.28*abs(u-0.5);
        if (f<=0.0) continue;
        float blocker = vapor(p + SUN_DIR*0.25,4)+bank-0.28*abs(u-0.5);
        float sun = exp(-13.0*max(0.0,blocker) - 3.0*f);
        vec3 c = light*mix(vec3(0.139,0.169,0.204),vec3(0.021,0.039,0.067),high)
               + gold*(0.056+3.1*exp(-5.0*r))*sun;
        float opacity = 1.0-exp(-82.0*f*smoothstep(0.005,0.086,d.y)/float(steps));
        sum += trans*opacity*c;
        trans *= 1.0-opacity;
    }
    if (!reflected) {
        vec2 shear = vec2(6.0*d.x+0.018*iTime,39.0*d.y);
        shear.y += 2.4*fbm(shear*0.27,4);
        float veil = smoothstep(-0.04,0.54,fbm(shear,6));
        clear += veil*gold*(0.14+0.62*exp(-7.0*r))*smoothstep(0.02,0.26,d.y);
    }
    return headlands(sum + trans*clear,d,reflected ? 0.017 : 1.2/(FOCAL*iResolution.y));
}

// The low sun grazes successive ridges. Estimate its visible fraction from
// the highest elevation sampled along the light ray, widening for distant hits.
float waveLight(vec3 p, vec4 fp) {
    float mask = 1.0;
    float dist = 0.38;
    for (int i=0; i<7; ++i) {
        vec3 q = p + dist * SUN_DIR;
        float gap = q.y - oceanHeight(q.xz, TRACE_WAVES, fp);
        mask = min(mask, smoothstep(-0.055, 0.055, (gap + 0.018)/dist));
        dist *= 1.94;
    }
    return mask;
}

// A distant cutter in a vertical plane. Its waterline follows the long
// waves. Roll follows their cross-slope, while the sails stay filled.
vec4 cutter(vec3 ro, vec3 rd, float pixelAngle) {
    float t = (BOAT_RANGE + ro.z)/max(-rd.z, 0.001);
    vec2 at = boatTrack();
    vec2 q = (ro + t*rd).xy - vec2(at.x,0.0);
    if (abs(q.x)>16.0 || abs(q.y)>28.0) return vec4(0.0);
    vec4 fine = vec4(1.0,0.0,0.01,0.01);
    float port = oceanHeight(at-vec2(4,0), 6, fine);
    float starboard = oceanHeight(at+vec2(4,0), 6, fine);
    q.y -= 0.5*(port+starboard);
    q.x += q.y * (0.115 + (starboard-port)*0.09);
    float aa = pixelAngle*t*0.67;
    float h = clamp((q.y-3.0)/19.0,0.0,1.0);
    float belly = 4.0*h*(1.0-h);
    float leech = -8.6*(1.0-h)-0.95*belly;
    float luff = 0.32+1.25*(1.0-h)-0.85*belly;
    float jib = 10.2*(1.0-h)+0.15*belly;
    float mainSail = min(min(q.x-leech,-q.x-0.22), q.y-3.0+0.08*q.x);
    float fore = min(min(q.x-luff,jib-q.x),q.y-2.2-0.1*q.x);
    float cloth = smoothstep(-aa,aa,min(22.0-q.y,max(mainSail,fore)));
    float spar = max(0.12-abs(q.x),0.055-abs(q.x-10.6*(1.0-h)));
    spar = min(spar,min(q.y-1.0,22.7-q.y));
    float deck = 1.35+0.007*q.x*q.x;
    float hull = min(deck-q.y,min(q.y+1.9,7.1+1.5*q.y-abs(q.x)));
    float cabin = min(2.28-q.y,3.6-abs(q.x+1.8)-max(q.y-1.5,0.0));
    float boom = min(0.11-abs(q.y-3.0+0.08*q.x),4.4-abs(q.x+4.2));
    float frame = smoothstep(-aa,aa,max(boom,max(spar,max(hull,min(cabin,q.y)))));
    // Tensioned cloth. Seams sag with the draft and narrow toward the head.
    float chord = max(0.12,fore>mainSail ? jib-luff : -0.22-leech);
    float u = clamp((q.x-(fore>mainSail ? luff : leech))/chord,0.0,1.0);
    float draft = 4.0*u*(1.0-u);
    float panel = (q.y + 0.13*q.x - 0.42*draft)*(0.63+0.008*q.y);
    float seam = exp(-22.0*abs(fract(panel+0.5)-0.5));
    float flutter = sin(5.0*q.y-4.0*iTime+3.1*u)*exp(-9.0*u);
    float incidence = clamp(0.24 + 0.67*u + 0.07*flutter + 0.09*fract(panel),0.0,1.0);
    vec3 canvas = mix(vec3(0.090,0.028,0.017),vec3(2.1,1.04,0.42),incidence*incidence);
    canvas *= (1.0-0.28*seam)*(1.0-0.46*exp(-16.0*min(u,1.0-u)));
    if (fore>mainSail) canvas *= vec3(1.24,1.43,1.76);
    else canvas *= vec3(0.52,0.31,0.25);
    // The forward sail shadows the lower main. A reinforced foot and
    // radial tack patches carry the load at the corners of both sails.
    float sailShade = smoothstep(0.35,1.2, q.x+3.8-0.22*q.y+0.6*draft);
    if (mainSail>fore) canvas *= 1.0-0.64*sailShade;
    float tack = length(vec2(min(u,1.0-u)*chord,q.y-3.0));
    canvas *= 0.62+0.38*smoothstep(0.84,1.04,tack);
    canvas *= 0.61+0.39*smoothstep(0.02,0.31,max(mainSail,fore));
    // Windward shrouds, spreader bars and a streaming burgee.
    float rail = min(8.1-abs(q.x),0.029-abs(q.y-deck-0.64));
    float posts = min(min(8.1-abs(q.x),0.32-abs(q.y-deck-0.32)),
                      0.023-abs(fract(q.x*0.66)-0.5));
    float backstay = min(0.027-abs(q.x+8.65*(1.0-h)),min(q.y-2.0,22.0-q.y));
    float rig = min(0.034-abs(abs(q.x)-3.3*(1.0-q.y/16.0)),min(q.y-1.25,16.0-q.y));
    rig = max(rig,max(backstay,max(rail,posts)));
    float bar = min(1.53-abs(q.x),0.06-min(abs(q.y-9.6),abs(q.y-15.8)));
    float flag = min(min(-q.x,2.6+q.x),0.19*(2.6+q.x)-abs(q.y-22.2+0.13*sin(q.x*3.0+6.0*iTime)));
    frame = max(frame,smoothstep(-aa,aa,max(rig,max(bar,flag))));
    vec3 trim = vec3(0.018,0.023,0.034) + vec3(0.72,0.36,0.112)
              * (1.0-smoothstep(0.04,0.19,abs(q.y-deck+0.33)));
    if (q.y>21.6 && q.x < -0.2) trim = vec3(0.48,0.023,0.004);
    if (q.y<deck) {
        // Curved topsides and small bright reflections along the gunwale.
        trim += vec3(0.075,0.102,0.13)*exp(-2.6*(deck-q.y))*(0.7+0.3*sin(0.77*q.x));
        trim += vec3(0.41,0.22,0.09)*exp(-16.0*abs(q.y-deck));
    }
    float panes = smoothstep(0.05,0.18,abs(fract(0.94*q.x)-0.5));
    trim += vec3(0.54,0.28,0.064)*panes*(1.0-smoothstep(0.09,0.23,abs(q.y-1.84)));
    return vec4(mix(canvas,trim,frame)*SUN_INTENSITY/20.0,
                max(cloth,frame));
}

vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float pixelAngle = 2.0 / (iResolution.y * FOCAL);
    float viewKm = CAMERA_HEIGHT * 0.001;

#if DEBUG_MODE == 1
    return vec3(0.5 + 0.5 * oceanHeight(uv * 30.0, SHADE_WAVES, vec4(1.0, 0.0, 1e-4, 1e-4)) / max(SWELL_HEIGHT, 1e-5));
#endif

    vec3 ro = vec3(0.0, CAMERA_HEIGHT, 0.0);
    mat3 cam = cameraMatrix(ro, ro + vec3(0.0, -0.063, -1.0), 0.0);
    vec3 rd = cameraRay(cam, uv, FOCAL);

    vec3 sunColor = SUN_INTENSITY * 0.12 * sunTransmittance(viewKm, SUN_DIR);
    if (rd.y >= 0.0) {
#if DEBUG_MODE != 0
        return vec3(0.0);
#endif
        vec3 sky = evening(rd, viewKm, false);
        sky += sunColor * 40.0 * sunDisk(rd, SUN_DIR, 0.011, pixelAngle);
        vec4 boat = cutter(ro,rd,pixelAngle);
        return mix(sky,boat.rgb,boat.a);
    }

    // pixel footprint on the water per meter of distance: pixelAngle across the view, stretched by 1/sin(grazing
    // angle) along it. Cap the stretch at a typical swell slope so raised
    // faces survive near the horizon.
    vec4 pixelSpread = vec4(normalize(rd.xz), pixelAngle, pixelAngle / max(-rd.y, 0.095));
    vec3 bounds = oceanBounds();
    vec2 hit = traceOcean(ro, rd, bounds, pixelSpread);
#if DEBUG_MODE == 4
    return debugHeat(hit.y / 200.0);
#endif
    // past TRACE_FAR the waves are below pixel size anyway: use the mean plane and let filtering do the rest
    float t = (hit.x > 0.0) ? hit.x : ro.y / -rd.y;
    vec3 p = ro + rd * t;

    vec4 fp = pixelSpread * vec4(1.0, 1.0, t, t);
    float lostSlope2, crest, trail;
    vec2 orbit;
    vec4 wv = oceanDetail(p.xz, fp, lostSlope2, crest, orbit, trail);
    vec2 slope = wv.yz;

    // capillary ripples: two octaves of simplex flow noise whose gradients spin, so they churn instead of sliding
    float footprint = sqrt(fp.z * fp.w);   // ripples are isotropic: use the ellipse's mean size
    float keepRipple = smoothstep(2.0, 6.0, 0.48 / footprint);
    float keepFine = smoothstep(2.0, 6.0, 0.18 / footprint);
    if (keepRipple > 0.0) {
        vec3 r1 = simplexNoiseD(p.xz * 1.3 + vec2(0.3, 0.9) * iTime, 1.3 * iTime);
        slope += RIPPLE * keepRipple * 1.3 * r1.yz;
        if (keepFine > 0.0) {
            vec3 r2 = simplexNoiseD(p.xz * 3.7 - vec2(0.6, 0.2) * iTime, -2.1 * iTime);
            slope += RIPPLE * keepRipple * 0.5 * 3.7 * keepFine * r2.yz;
        }
    }
    lostSlope2 += RIPPLE * RIPPLE * 4.0 * (1.0 - keepRipple);
    vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));

    // foam: the convexity of the big waves' crests sets how much of a billow-noise lace is covered, so patches
    // grow from crisp filaments on mild crests to solid caps on the sharpest ones
    vec2 wind = vec2(cos(WIND_ANGLE), sin(WIND_ANGLE));
    vec2 drift = p.xz - wind*(0.58*iTime) + orbit;
    vec2 foamUV = vec2(dot(drift,wind.yx*vec2(1,-1)),dot(drift,wind));
    foamUV *= vec2(0.62,1.26);
    foamUV += 0.36*vec2(fbm(foamUV,4),fbm(foamUV+12.7,4));
    // Wind tears the breaking line into patches. Filter the small
    // cells separately from the wide streaks that persist in the distance.
    float clump = fbm(foamUV*1.6,4) * smoothstep(0.0,4.0,0.66/footprint);
    float pinch = smoothstep(0.53,1.09,wv.x+0.62*clump) * smoothstep(-0.04,0.17,crest);
    float coverage = max(pinch, smoothstep(0.092,0.33,crest));
    float wash = smoothstep(0.23,0.61,trail);
    float foam = 0.0;
    float lace = mix(0.43,billowFbm(foamUV*2.5,5),smoothstep(0.0,3.0,0.45/footprint));
    if (coverage+wash>0.0) {
        float border = voronoiBorder(foamUV*8.2,1.0).x;
        float bubbles = mix(0.38,1.0-smoothstep(0.018,0.18,border),keepFine);
        float density = 0.62*coverage + 0.34*wash + 0.63*lace
                      + 0.51*fbm(foamUV*2.3,4) + 0.16*bubbles;
        float sheet = smoothstep(0.69,1.08,density);
        float fresh = max(coverage,0.74*wash);
        float froth = sheet*(0.44+0.56*bubbles);
        foam = clamp(FOAM_AMOUNT*fresh*mix((0.45+0.56*clump)*fresh,froth,keepRipple),0.0,1.0);
    }

    // A widening ribbon of churned water trails the transom.
    vec2 wake = p.xz - boatTrack();
    float wakeWidth = 1.2 + 0.115*abs(wake.x);
    foam = max(foam,clamp(FOAM_AMOUNT,0.0,1.0) * 0.7 *
        (1.0-smoothstep(0.0,wakeWidth,abs(wake.y))) *
        smoothstep(-34.0,-7.0,wake.x)*(1.0-smoothstep(7.0,12.0,wake.x)));

    vec3 v = -rd;
    // Microfacets tipped away from the eye are masked by adjacent facets.
    // Fade their contribution toward a water-facing normal at grazing angles.
    float facing = dot(n,v);
    n = normalize(n + v * max(0.0, 0.035 - facing));
    float NoV = max(dot(n, v), 1e-3);
    vec3 F = fresnelSchlick(NoV, vec3(0.02));
    vec3 refl = reflect(rd, n);
    // Downward reflections see the dark flank of the next swell.
    float visible = smoothstep(-0.135, 0.155, refl.y);
    float horizonMask = smoothstep(-0.10,0.11,facing);
    F *= 0.60+0.40*horizonMask;
    refl.y = abs(refl.y);
    vec3 skyRefl = evening(refl, viewKm, true);
    vec3 skyAmbient = atmosphereSky(vec3(0.0, 1.0, 0.0), SUN_DIR, viewKm, SUN_INTENSITY);

    // sun glint: GGX whose roughness absorbs the slope variance of the waves filtered away at this distance
    float alpha = sqrt(0.022 * 0.022 + 1.35 * lostSlope2);
    vec3 glint = specularGGX(n, v, SUN_DIR, sqrt(alpha), vec3(0.02)) * sunColor;
    float sunlit = waveLight(p, fp);
    glint *= sunlit * visible * 0.64;
    // Broken silhouette in the facets that see the sail plane.
    if (p.z > -BOAT_RANGE && refl.z < -0.1) {
        vec4 mirrorBoat = cutter(p, refl, pixelAngle + 0.006);
        skyRefl = mix(skyRefl,mirrorBoat.rgb,0.78 * mirrorBoat.a);
    }
    vec3 reflection = F * mix(vec3(0.021,0.062,0.093)*SUN_INTENSITY/20.0, skyRefl, visible);

    // body: refracted light scattered back out, plus sunlight glowing through thin crests seen against the sun
    float backlit = pow(clamp(dot(rd, SUN_DIR), 0.0, 1.0), 4.0);
    float thin = smoothstep(0.27, 0.66, (wv.x - bounds.x) / max(bounds.y - bounds.x, 1e-5));   // crest tops only
    // Light travels farther through thick shoulders than through a
    // breaking lip. Local convergence also entrains bright microbubbles.
    float shoulder = clamp(0.36+0.82*dot(slope,wind),0.0,1.0);
    float entrained = FOAM_AMOUNT*(0.18*lace+0.52*coverage+0.44*wash)*thin;
    thin *= (0.25 + 0.72*shoulder + 0.28*lace);
    vec3 body = (1.0 - F) * (WATER_DEEP * (3.7 * skyAmbient + sunlit * sunColor * max(dot(n, SUN_DIR), 0.0))
                             + WATER_GLOW * sunColor * backlit * thin * (0.58 + 0.42*sunlit));

    body += entrained * vec3(0.022,0.084,0.092)*SUN_INTENSITY/20.0;

    // foam is a thin white scatterer: diffuse sun and sky light, plus sunlight shining through it from behind
    vec3 foamColor = vec3(0.9) * (sunlit * sunColor * (max(dot(n, SUN_DIR), 0.0) + 0.5 * backlit) + 4.8 * skyAmbient);

#if DEBUG_MODE == 2
    return debugNormal(n);
#elif DEBUG_MODE == 3
    return vec3(foam, clamp(crest, 0.0, 1.0), lace);
#elif DEBUG_MODE == 5
    return sqrt(F);
#elif DEBUG_MODE == 6
    return vec3(luminance(reflection), luminance(glint) * 0.1, luminance(body) * 10.0);
#endif

    vec3 col = mix(reflection + glint + body, foamColor, foam);
    // aerial perspective, with the haze color taken from the sky just above the horizon so the two meet without a seam
    vec3 fogColor = evening(normalize(vec3(rd.x, 0.0, rd.z)), viewKm, true);
    vec3 airT = exp(-t * 0.001 * HAZE * atmosphereExtinction(atmosphereDensity(0.0)));
    col = mix(fogColor, mix(fogColor, col, airT), smoothstep(0.0, 0.011, -rd.y));
    if (p.z < -BOAT_RANGE) {
        vec4 boat = cutter(ro,rd,pixelAngle);
        col = mix(col,boat.rgb,boat.a);
    }
    return col;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 col = vec3(0.0);
#if DEBUG_MODE == 0
    // Fixed rotated-grid sampling resolves slender rigging and sun glitter.
    vec2 offset = vec2(0.375,0.125);
    for (int i=ZERO; i<4; ++i) {
        col += 0.25*tonemapAgXPunchy(render(fragCoord+offset)*EXPOSURE);
        offset = vec2(-offset.y,offset.x);
    }
    col = linearToSrgb(col) + ditherTPDF(fragCoord, 0);
#else
    col = render(fragCoord);
#endif
    fragColor = vec4(col, 1.0);
}
