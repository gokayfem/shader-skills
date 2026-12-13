// Sparse volumetric transport: a sun shaft crossing two narrow fog strands separated by a wide empty gap.
// Compares brick-DDA ratio tracking, naive global-majorant ratio tracking, and deterministic fine-step quadrature.
// @render time=1.2
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6

#define DEBUG_MODE 0 // 0 final | 4 traversal cost | 5 optical depth | 6 estimator diff vs quadrature

const float TRANSPORT_MODE = 0.0; // 0 brick-DDA ratio tracking, 1 naive majorant ratio tracking, 2 quadrature
const float WORK_CAP = 64.0;      // finite step cap per tracking or quadrature ray
const float SIGMA_SCALE = 1.0;    // extinction scale multiplier
const float SHAFT_GAIN = 1.0;     // sun shaft intensity multiplier

const vec3  VOL_MIN = vec3(-2.4, -0.8, -1.2);
const vec3  VOL_MAX = vec3(2.4, 1.6, 1.2);
const ivec3 BRICK_DIMS = ivec3(16, 8, 8);
const float SIGMA_T_MAX = 6.5;
const vec3  SUN_DIR = normalize(vec3(-0.96, 0.25, -0.08));
const vec3  SHAFT_ORIGIN = vec3(-1.42, 0.62, -0.04);
const float SHAFT_RADIUS = 0.52;
const vec3  SUN_COLOR = vec3(8.5, 4.65, 1.95);
const float FLOOR_Y = -1.12;

// The sticks lean inward. Pin the base of each plume to its glowing tip.
vec2 tip(float side) { return vec2(side * 1.42, 0.04 + side * 0.12); }

vec2 plumeCenter(float h, float side, float ang) {
    float a = h * (4.65 - 0.55*side) - ang + side * 1.7;
    return tip(side) + smoothstep(0.0, 0.85, h) *
        vec2(0.134 * sin(a) + 0.030, 0.094 * cos(a + h));
}

float plumeWidth(float h) {
    return 0.022 + 0.431 * smoothstep(-0.15, 1.64, h);
}

float sparseFogDensityExact(vec3 p, float t) {
    if (any(lessThan(p, VOL_MIN)) || any(greaterThan(p, VOL_MAX))) return 0.0;
    if (abs(p.x) <= 0.82) return 0.0;
    float h = p.y + 0.30;
    float side = sign(p.x);
    float ang = TAU * fract(t / 3.0);
    vec2 d = p.xz - plumeCenter(h, side, ang);
    float width = plumeWidth(h)*(0.88 + 0.12*side);
    float env = (1.0 - smoothstep(0.44, 1.0, length(d) / width)) *
                smoothstep(0.0, 0.04, h) * (1.0 - smoothstep(1.18, 1.81, h));
    if (env <= 0.0) return 0.0;

    // Lift turbulence with the smoke. Crossfade two overlapping translations at rest.
    float u = fract(t / 3.0 + side * 0.22);
    vec3 q = vec3(d.x * 5.2 + side * 13.0, h * 3.3 - u * 4.6, d.y * 5.2);
    vec3 lift = vec3(0.0, 4.6, 0.0);
    float blend = smoothstep(0.0, 1.0, u);
    float w = mix(fbm(q, 3, 2.03, 0.48), fbm(q + lift, 3, 2.03, 0.48), blend);
    q = q.zxy * 1.47 + 1.8 * w;
    float n = mix(fbm(q, 3, 2.01, 0.5), fbm(q + lift.zxy * 1.47, 3, 2.01, 0.5), blend);
    float a = h * 9.0 - 2.0 * ang + 3.1 * w + side;
    vec2 curl = vec2(sin(a), cos(a));
    vec2 r = d / width;
    float spread = smoothstep(0.09, 0.67, h);
    float fold = length(r - spread * (0.40 * curl + vec2(w, n) * 0.53));
    // A thin rolled sheet breaks into filaments as it entrains the surrounding air.
    float sheet = abs(fold - 0.36 * spread - 0.56 * n);
    float veil = exp(-185.0 * sheet * sheet);
    float core = exp(-8.0 * fold * fold);
    float ridge = abs(r.x + 0.49*sin(3.5*r.y + a) + 1.22*w + 0.25*n);
    float silk = exp(-105.0 * ridge * ridge);
    float density = mix(core, 0.51*veil + 0.93*silk + 0.045*core, spread);
    return SIGMA_T_MAX * env * clamp(density * (1.0 - 0.4*spread + 1.57*w),0.0,1.0);
}

float sparseFogDensity(vec3 p) {
    return sparseFogDensityExact(p, iTime) * SIGMA_SCALE;
}

// Conservative analytical majorant for a 0.30^3 brick around the animated curling strand envelopes.
float sparseBrickMajorant(ivec3 brick) {
    vec3 brickSize = (VOL_MAX - VOL_MIN) / vec3(BRICK_DIMS);
    vec3 bMin = VOL_MIN + vec3(brick) * brickSize;
    vec3 bMax = bMin + brickSize;
    if (bMax.y < -0.30 || bMin.y > 1.58) return 0.0;
    if (bMin.x >= -0.82 && bMax.x <= 0.82) return 0.0;
    vec3 c = 0.5 * (bMin + bMax);
    float h = bMax.y + 0.30;
    // Bound both sine excursions over the whole brick, including the rising ramp.
    vec2 delta = abs(c.xz - tip(sign(c.x))) - 0.5 * brickSize.xz;
    delta -= vec2(0.1651, 0.0941) * smoothstep(0.0, 0.85, h);
    float radial = length(max(delta, vec2(0.0))) / plumeWidth(h);
    float envMax = (1.0 - smoothstep(0.44, 1.0, radial)) * smoothstep(0.0, 0.04, h)
                 * (1.0 - smoothstep(1.18, 1.81, bMin.y + 0.30));
    return SIGMA_T_MAX * SIGMA_SCALE * envMax;
}

float sparseBrickDensity(vec3 p, ivec3 brick) {
    return sparseFogDensity(p);
}

// Radial beam profile around the sun shaft axis passing through SHAFT_ORIGIN along -SUN_DIR.
float sunShaftProfile(vec3 p) {
    vec3 rel = p - SHAFT_ORIGIN;
    float axial = dot(rel, -SUN_DIR);
    vec3 perp = rel + axial * SUN_DIR;
    float r = length(perp);
    float radial = 1.0 - smoothstep(0.10 * SHAFT_RADIUS, SHAFT_RADIUS, r);
    float v = perp.y + 0.11*perp.z;
    float slit = smoothstep(-0.23, -0.18, v) * (1.0 - smoothstep(0.14, 0.18, v));
    slit += 0.53 * smoothstep(0.19, 0.21, v) * (1.0 - smoothstep(0.245, 0.26, v));
    slit *= 0.88 + 0.12 * sin(v * 72.0 + 0.8 * sin(v * 120.0));
    return radial * (0.14 + slit * (0.54 + 0.40*cos(17.0*v+0.8))) * (1.0 - smoothstep(3.2, 6.2, axial));
}

// Ray intersection against the infinite sun shaft cylinder around (SHAFT_ORIGIN, -SUN_DIR).
vec2 shaftCylinderBounds(vec3 ro, vec3 rd) {
    vec3 oc = ro - SHAFT_ORIGIN;
    vec3 dPerp = rd - dot(rd, SUN_DIR) * SUN_DIR;
    vec3 oPerp = oc - dot(oc, SUN_DIR) * SUN_DIR;
    float a = dot(dPerp, dPerp);
    if (a < 1e-8) return vec2(-1.0);
    float b = dot(oPerp, dPerp);
    float c = dot(oPerp, oPerp) - SHAFT_RADIUS * SHAFT_RADIUS;
    float disc = b * b - a * c;
    if (disc <= 0.0) return vec2(-1.0);
    float s = sqrt(disc);
    return vec2((-b - s) / a, (-b + s) / a);
}

// Independent event dimensions with a fixed pixel scramble for repeatable comparisons.
float stratifiedTrackSample(vec2 seed, int stepIdx) {
    return fract(hash13(vec3(floor(seed), float(stepIdx))) + hash12(seed));
}

// Deterministic fine-step quadrature reference for shadow or view transmittance.
float traceQuadrature(vec3 ro, vec3 rd, float tMax, int steps, out float opticalDepth, out int evals) {
    opticalDepth = 0.0;
    evals = 0;
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tMax);
    if (span.y <= span.x) return 1.0;
    int nSteps = clamp(steps, 1, 256);
    float ds = (span.y - span.x) / float(nSteps);
    float T = 1.0;
    int zero = min(iFrame, 0);
    for (int i = zero; i < 256; i++) {
        if (i >= nSteps) break;
        float t = span.x + (float(i) + 0.5) * ds;
        float sigma = sparseFogDensity(ro + rd * t);
        T = quadratureStep(opticalDepth, sigma, ds);
        evals += 1;
    }
    return T;
}

// Ratio tracking using a single global majorant (no empty-brick skipping).
float traceNaiveRatio(vec3 ro, vec3 rd, float tMax, int cap, vec2 seed,
                      out int evals, out int randomEvents, out int boundViolations, out int capExits) {
    evals = 0;
    randomEvents = 0;
    boundViolations = 0;
    capExits = 0;
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tMax);
    if (span.y <= span.x) return 1.0;
    float maj = max(SIGMA_T_MAX * SIGMA_SCALE, 1e-4);
    float t = span.x;
    float T = 1.0;
    int maxCap = clamp(cap, 1, 256);
    int zero = min(iFrame, 0);
    for (int i = zero; i < 256; i++) {
        if (i >= maxCap) break;
        float u = stratifiedTrackSample(seed, i);
        t += deltaTrackFreeFlight(maj, u);
        if (t >= span.y) break;
        float sigma = sparseFogDensity(ro + rd * t);
        evals += 1;
        ratioTrackStep(T, sigma, maj, randomEvents, boundViolations);
        if (T <= 0.0) {
            T = 0.0;
            break;
        }
    }
    if (evals == maxCap && T > 0.0) capExits += 1;
    return T;
}

// Ratio tracking accelerated with 3D DDA traversal and per-brick majorants.
float traceBrickRatio(vec3 ro, vec3 rd, float tMax, int cap, vec2 seed,
                      out int evals, out int randomEvents, out int boundViolations, out int capExits, out int skippedBricks) {
    evals = 0;
    randomEvents = 0;
    boundViolations = 0;
    capExits = 0;
    skippedBricks = 0;
    vec2 span = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tMax);
    if (span.y <= span.x) return 1.0;

    ivec3 brick, stepDir;
    vec3 tNext, tDelta;
    brickDdaInit(ro, rd, span.x, VOL_MIN, VOL_MAX, BRICK_DIMS, brick, stepDir, tNext, tDelta);

    float t = span.x;
    float T = 1.0;
    int budget = clamp(cap, 1, 256);
    int zero = min(iFrame, 0);
    for (int iter = zero; iter < 32; iter++) {
        if (!brickInBounds(brick, BRICK_DIMS) || t >= span.y) break;
        float tExit = min(brickDdaNextT(tNext), span.y);
        float maj = sparseBrickMajorant(brick);
        if (maj <= 1e-6) {
            skippedBricks += 1;
            t = tExit;
        } else {
            for (int k = zero; k < 256; k++) {
                if (budget <= 0) {
                    capExits += 1;
                    return T;
                }
                budget -= 1;
                float u = stratifiedTrackSample(seed, iter * 256 + k);
                t += deltaTrackFreeFlight(maj, u);
                if (t >= tExit) {
                    t = tExit;
                    break;
                }
                float sigma = sparseBrickDensity(ro + rd * t, brick);
                evals += 1;
                ratioTrackStep(T, sigma, maj, randomEvents, boundViolations);
                if (T <= 0.0) return 0.0;
            }
            if (t < tExit) { capExits += 1; return T; }
        }
        brickDdaStep(brick, stepDir, tNext, tDelta);
    }
    return T;
}

float estimateShadow(vec3 p, vec2 seed, int mode, int cap,
                     inout int evals, inout int randomEvents, inout int boundViolations, inout int capExits, inout int skippedBricks) {
    int e = 0, r = 0, b = 0, c = 0, s = 0;
    float T = 1.0;
    if (mode == 2) {
        float od = 0.0;
        T = traceQuadrature(p, SUN_DIR, 12.0, cap, od, e);
    } else if (mode == 1) {
        T = traceNaiveRatio(p, SUN_DIR, 12.0, cap, seed, e, r, b, c);
    } else {
        T = traceBrickRatio(p, SUN_DIR, 12.0, cap, seed, e, r, b, c, s);
    }
    evals += e;
    randomEvents += r;
    boundViolations += b;
    capExits += c;
    skippedBricks += s;
    return T;
}

// A foot ring, clay body and open lip share a slightly eccentric turning axis.
float rimLift(vec3 p, float side) {
    return 0.007*sin(8.0*p.x+side)*cos(6.0*p.z) + 0.005*sin(5.0*p.z);
}

vec2 vessel(vec3 p, float side) {
    float r = length(p.xz);
    float y = p.y - rimLift(p, side)*smoothstep(0.09,0.49,p.y);
    vec2 q = vec2(r,y);
    float base = sdBox(q-vec2(0.352,0.057),vec2(0.023,0.035))-0.022;
    float curve = length(vec2(r, (y-0.59)*1.38)) - 0.742;
    float shell = max(abs(curve+0.037)-0.037,y-0.504)*0.71;
    float clay = smin(shell,base,0.034);
    clay = min(clay, length(q-vec2(0.695,0.504))-0.037);
    float sand = max(0.31-p.y,max(curve+0.032,p.y-0.478+0.044*r*r));
    vec2 hit = sand < clay ? vec2(sand,1.0) : vec2(clay,0.0);
    float stick = sdSegment(vec2(length(p.xz+vec2(side*0.49*(p.y-0.82),0.0)),p.y),
                           vec2(0.0,0.41),vec2(0.0,0.811))-0.016;
    if (stick < hit.x) hit = vec2(stick,2.0);
    return hit;
}

vec3 glaze(vec3 p, float side, vec3 rd, float id) {
    vec2 k = vec2(0.0015,0.0);
    vec3 n = normalize(vec3(vessel(p+k.xyy,side).x-vessel(p-k.xyy,side).x,
                            vessel(p+k.yxy,side).x-vessel(p-k.yxy,side).x,
                            vessel(p+k.yyx,side).x-vessel(p-k.yyx,side).x));
    float cloud = fbm(p*8.0+side*12.0,4,2.13,0.57);
    float grain = gradientNoise(p*152.0);
    float r = length(p.xz);
    if (id > 1.5) {
        float ember = 1.0-smoothstep(0.003,0.014,abs(p.y-0.799+grain*0.01));
        return vec3(0.095,0.028,0.008)*(0.32+max(dot(n,SUN_DIR),0.0))*(1.0+grain) +
               vec3(0.24)*(1.0+grain)*smoothstep(0.801,0.815,p.y) +
               vec3(10.0,0.86,0.039)*ember*(0.85+0.15*sin(TAU*iTime/3.0+side));
    }
    if (id > 0.5) {
        vec2 d = p.xz-vec2(side*0.169,0.0);
        float contact = smoothstep(0.014,0.077,length(d));
        float shadow = max(1.0-smoothstep(-0.06,0.0,d.x),smoothstep(0.01,0.042,abs(d.y-0.08*d.x)))+smoothstep(0.0,0.42,d.x);
        float furrow = cos(80.0*length(p.xz+vec2(0.06,0.01)*side)+cloud*1.9);
        furrow *= smoothstep(0.03,0.24,length(d));
        float ash = 0.79 + grain*0.61 + cloud*0.49 + 0.14*furrow;
        return vec3(0.26,0.192,0.116)*ash*(0.33+0.67*min(1.0,shadow))*
              (1.0-smoothstep(0.47,0.67,r))*contact;
    }

    float y = p.y-rimLift(p,side);
    float a = atan(p.z,p.x+1e-7);
    vec2 uv = vec2(a*0.68,y)+vec2(side*1.7,side*2.05);
    // Broken glaze and broad gold seams follow the same local surface chart.
    vec2 warp = vec2(cloud,gradientNoise(p*13.0));
    float crackle = voronoiBorder(uv*16.0+0.62*warp,1.0).x;
    float seam = voronoiBorder(uv*1.64+0.11*warp+0.014*grain,1.0).x;
    float repair = 1.0-smoothstep(0.004,0.018,seam);
    float band = smoothstep(0.533,0.539,y+0.006*cloud);
    float metal = max(repair*smoothstep(0.11,0.13,y),band);
    float wheel = sin(196.0*y+cloud*1.4) + 0.46*sin(335.0*y);
    n = normalize(n+vec3(0.011*warp.x,0.011*wheel+0.013*cloud,0.011*warp.y)+grain*0.004);
    vec3 v = reflect(rd,n);
    float ndl = max(0.0,dot(n,normalize(vec3(-0.78,0.52,0.4))));
    float fres = pow(1.0-clamp(dot(-rd,n),0.0,1.0),5.0);
    float ao = 0.22+0.78*smoothstep(0.10,0.31,p.y);
    float kiln = smoothstep(-0.33,0.45,cloud+0.08*wheel+0.08*grain);
    vec3 pigment = side<0.0 ? mix(vec3(0.21,0.31,0.30),vec3(0.72,0.81,0.62),kiln)
                            : mix(vec3(0.004,0.012,0.039),vec3(0.024,0.162,0.208),kiln);
    pigment *= 0.77+0.23*smoothstep(0.0,0.074,crackle);
    // Unglazed stoneware foot. Occlude its underside against the tabletop.
    if (p.y<0.102) {
        float contact = smoothstep(0.001,0.031,p.y);
        float turn = 0.92+0.12*wheel+0.34*grain;
        return vec3(0.142,0.074,0.032)*turn*contact*(0.13+0.46*ndl);
    }
    vec3 diffuse = pigment*(vec3(0.17,0.23,0.29)+vec3(1.1,0.75,0.45)*ndl);
    float window = smoothstep(-0.78,-0.56,v.y)*smoothstep(0.12,0.41,-v.x);
    float frame = smoothstep(0.02,0.16,abs(fract(2.6*v.z+0.5)-0.5));
    vec3 env = vec3(0.024,0.033,0.039) + vec3(1.4,0.96,0.56)*window*(0.29+0.71*frame)
             + vec3(0.52,0.74,0.93)*smoothstep(0.02,0.58,v.y)
             + vec3(4.8,3.85,2.62)*exp(-52.0*abs(v.x+0.88))*smoothstep(-0.62,0.0,v.y)
             + vec3(0.81,0.44,0.18)*exp(-22.0*abs(v.y+0.69));
    // Long narrow reflections from the edge of the screen and the cool open doorway.
    float panel = exp(-43.0*abs(v.z-0.44))*smoothstep(0.22,0.6,-v.x);
    float door = exp(-22.0*abs(v.z-0.14))*smoothstep(0.24,0.57,v.x);
    env += (vec3(18.0,13.0,8.0)*panel+vec3(1.8,3.0,4.2)*door)*smoothstep(-0.93,-0.67,v.y);
    vec3 enamel = diffuse + env*(0.055+0.52*fres);
    vec3 gold = vec3(0.94,0.51,0.119)*(env+0.13+ndl*0.57)*(1.0+0.21*grain);
    return ao * mix(enamel,gold,metal);
}

// Sparse airborne dust on three depth slices. Keep the entire orbit inside its cell.
float dustGlints(vec3 ro, vec3 rd, float limit) {
    float sum = 0.0;
    for (int j = 0; j < 3; j++) {
        float t = (0.31 - float(j)*0.26 - ro.z)/rd.z;
        if (t >= limit) continue;
        vec3 p = ro + rd*t;
        vec2 grid = p.xy*6.3 + float(j)*17.3;
        vec2 id = floor(grid);
        vec2 seed = hash22(id);
        vec2 optics = hash22(id + vec2(135.0, 29.0));
        float a = TAU*(fract(iTime/3.0) + seed.y);
        vec2 center = 0.5 + 0.61*(seed-0.5) + vec2(0.09*cos(a),0.125*sin(a));
        vec2 delta = fract(grid)-center;
        float size = 0.014 + 0.026*optics.y;
        float glint = exp(-dot(delta,delta)/(size*size));
        sum += glint*sunShaftProfile(p)*smoothstep(0.65,1.0,optics.x);
    }
    return sum;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    vec3 ro = vec3(1.62, 0.64, 4.95);
    mat3 cam = cameraMatrix(ro, vec3(0.18, 0.14, 0.0), 0.0);
    vec3 rd = cameraRay(cam, uv, 3.04);

    int mode = int(floor(TRANSPORT_MODE + 0.5));
    int cap = clamp(int(floor(WORK_CAP + 0.5)), 8, 256);
    int zero = min(iFrame, 0);

    // Twilight fill behind the screen.
    float bgGrad = saturate(0.5 + 0.5 * rd.y);
    float sunGlow = pow(max(dot(rd, SUN_DIR), 0.0), 6.0);
    vec3 col = mix(vec3(0.001, 0.003, 0.006), vec3(0.009, 0.021, 0.031), bgGrad)
             + vec3(0.12, 0.08, 0.04) * sunGlow;
    // Out-of-focus timber screen beyond the smoke.
    vec2 wall = ro.xy + rd.xy * ((-4.5-ro.z)/rd.z);
    // Backlit lattice beyond the focus plane.
    vec2 screen = wall*vec2(0.8,1.35);
    vec2 bars = abs(fract(screen)-0.5);
    float leak = exp(-0.31*pow(abs(wall.x+7.4),2.0));
    float paper = smoothstep(0.04,0.24,bars.x)*smoothstep(0.0,0.31,bars.y);
    float sun = smoothstep(-0.4,2.4,wall.y);
    float shadow = smoothstep(-0.25,0.28,fbm(wall*0.81,3,2.1,0.53));
    col *= 0.76+0.24*shadow;
    col += vec3(1.0,0.48,0.15) * leak * (0.019 + sun*(0.03 + 0.39*paper)*(0.13+shadow));
    // Distant votive lamps, blurred by the finite aperture.
    for (int i=zero;i<11;i++) {
        float fi = float(i);
        vec2 seed = hash22(vec2(fi,71.0));
        vec2 lamp = vec2(-4.15 + fi*0.41+seed.x*0.27,-0.64+0.29*seed.y+0.027*fi);
        float dist = length(wall-lamp);
        float intensity = 0.003+0.055*pow(seed.y,3.0);
        float bokeh = 1.0-smoothstep(0.032+0.07*seed.x,0.10+0.07*seed.x,dist);
        col += vec3(1.0,0.43,0.106)*intensity*(bokeh+0.8*exp(-7.0*dist));
    }
    float tFloor = iPlane(ro, rd, vec3(0.0, 1.0, 0.0), -FLOOR_Y);
    float tSceneMax = 30.0;

    int evals = 0, randomEvents = 0, boundViolations = 0, capExits = 0, skippedBricks = 0;

    if (tFloor > 0.0 && tFloor < (-4.5-ro.z)/rd.z) {
        tSceneMax = tFloor;
        vec3 fp = ro + rd * tFloor;
        float distFade = slabTransmittance(0.014, tFloor) * (1.0-smoothstep(5.9,8.7,tFloor));
        vec2 fw = vec2(tFloor * 0.002 / max(abs(rd.y), 0.12));
        vec2 tile = fp.xz / vec2(6.1,1.54) + vec2(0.49,0.55);
        float checker = filteredChecker(tile, fw);
        float gridLine = filteredGrid(tile, fw, 122.0);
        float rock = fbm(fp*4.0,4,2.13,0.55);
        float scuff = fbm(fp.xz*vec2(1.3,63.0)+rock*0.46,3,2.1,0.57);
        scuff += 0.33*sin(fp.z*128.0+rock*8.0+scuff*3.0);
        vec3 floorAlbedo = vec3(0.055,0.032,0.021) * (0.85+0.16*checker+0.56*rock+0.21*scuff) * (1.0-0.32*gridLine);
        float beam = sunShaftProfile(fp) * SHAFT_GAIN;
        float shadowT = 1.0;
        #if DEBUG_MODE != 5 && DEBUG_MODE != 6
        if (beam > 0.002) {
            float sSum = 0.0;
            for (int k = 0; k < 2; k++) {
                sSum += estimateShadow(fp + vec3(0.0, 0.01, 0.0), fragCoord + vec2(37.0 + 19.0 * float(k), 91.0 + 23.0 * float(k)),
                                       mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
            }
            shadowT = 0.5 * sSum;
        }
        #endif
        vec2 foot = fp.xz - tip(fp.x < 0.0 ? -1.0 : 1.0);
        float ao = smoothstep(0.37,0.78,length(foot));
        float shade = 1.0;
        for (int j=0;j<2;j++) {
            vec2 d = fp.xz-tip(float(j)*2.0-1.0);
            shade *= smoothstep(0.42,1.07,length((d-vec2(0.81,0.07))*vec2(0.57,1.0)));
        }
        float glint = exp(-4.0*abs(foot.x+0.13+0.11*rock)) * smoothstep(0.0,0.42,foot.y);
        vec3 bounce = mix(vec3(0.17,0.125,0.069),vec3(0.029,0.068,0.076),step(0.0,fp.x))*glint*max(0.0,0.55+scuff+rock);
        vec3 floorDirect = SUN_COLOR * max(SUN_DIR.y, 0.0) * (0.48 + 3.2 * beam * shadowT);
        vec3 floorAmbient = vec3(0.10, 0.18, 0.28);
        col = mix(col, (floorAlbedo * (floorDirect*shade + floorAmbient)+bounce)*ao, distFade);
    }

    float side = ro.x - ro.z*rd.x/rd.z < 0.0 ? -1.0 : 1.0;
    vec3 origin = ro - vec3(tip(side).x,FLOOR_Y,tip(side).y);
    vec2 span = volumeBoxBounds(origin,rd,vec3(-0.79,0.0,-0.79),vec3(0.79,0.87,0.79),tSceneMax);
    if (span.y > span.x) {
        float t = span.x;
        for (int i=zero; i<96; i++) {
            vec3 p = origin + t*rd;
            vec2 hit = vessel(p,side);
            if (hit.x < 0.0007) {
                col = glaze(p,side,rd,hit.y);
                tSceneMax = t;
                break;
            }
            t += hit.x*0.82;
            if (t>span.y) break;
        }
    }
    vec3 coal = origin - vec3(0.008*side,0.803,0.0);
    float halo = length(cross(coal,rd));
    col += vec3(1.45,0.126,0.008)*exp(-halo*43.0);

    vec2 boxSpan = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, tSceneMax);
    vec3 radiance = vec3(0.0);
    vec3 transmittance = vec3(1.0);
    float viewOpticalDepth = 0.0;
    float tFogFirst = 1e9;
    float tFogLast = -1.0;

    if (boxSpan.y > boxSpan.x) {
        ivec3 brick, stepDir;
        vec3 tNext, tDelta;
        brickDdaInit(ro, rd, boxSpan.x, VOL_MIN, VOL_MAX, BRICK_DIMS, brick, stepDir, tNext, tDelta);

        float mu = dot(rd, SUN_DIR);
        float phase = 4.0 * PI * phaseDualHG(mu, 0.72, -0.20, 0.78);
        float jitter = interleavedGradientNoise(floor(fragCoord), 0);
        float t = boxSpan.x;
        const float DS = 0.010;

        for (int bIter = zero; bIter < 32; bIter++) {
            if (!brickInBounds(brick, BRICK_DIMS) || t >= boxSpan.y) break;
            float tExit = min(brickDdaNextT(tNext), boxSpan.y);
            float maj = sparseBrickMajorant(brick);
            if (maj <= 1e-6) {
                skippedBricks += 1;
                t = tExit;
            } else {
                float tCur = t;
                for (int sIter = zero; sIter < 54; sIter++) {
                    if (tCur >= tExit) break;
                    float stepLen = min(DS, tExit - tCur);
                    float tMid = tCur + (0.37 + 0.26 * jitter) * stepLen;
                    vec3 p = ro + rd * tMid;
                    float sigma = sparseBrickDensity(p, brick);
                    evals += 1;
                    #if DEBUG_MODE == 5 || DEBUG_MODE == 6
                    viewOpticalDepth += sigma * stepLen;
                    #else
                    if (sigma > 0.0) {
                        tFogFirst = min(tFogFirst, tMid);
                        tFogLast = max(tFogLast, tMid);
                        viewOpticalDepth += sigma * stepLen;
                        float shaft = sunShaftProfile(p) * SHAFT_GAIN;
                        vec2 fSeed = fragCoord + vec2(float(bIter * 29 + sIter * 7), 19.0);
                        float shadowT = estimateShadow(p, fSeed, mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                        if (mode != 2 && shaft > 0.05) {
                            shadowT = 0.5 * (shadowT + estimateShadow(p, fSeed + vec2(17.0, 31.0),
                                                                      mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks));
                        }
                        vec3 sunTerm = SUN_COLOR * phase * (0.014 + 3.25 * shaft) * shadowT;
                        vec3 ambientTerm = mix(vec3(0.24, 0.42, 0.64), vec3(0.32, 0.57, 0.85),
                                               saturate((p.y - VOL_MIN.y) / (VOL_MAX.y - VOL_MIN.y)));
                        volumeStep(radiance, transmittance, vec3(sigma), sigma * (sunTerm + ambientTerm), stepLen);
                        if (transmittance.x < 0.015) break;
                    }
                    #endif
                    tCur += stepLen;
                }
                t = tExit;
                if (transmittance.x < 0.015) break;
            }
            brickDdaStep(brick, stepDir, tNext, tDelta);
        }
    }

#if DEBUG_MODE == 0 || DEBUG_MODE == 4
    // Decoupled smooth multi-substep crepuscular sun shaft across the beam cylinder (zero brick-grid lines).
    vec2 cylSpan = shaftCylinderBounds(ro, rd);
    if (cylSpan.y > cylSpan.x) {
        float tB0 = max(cylSpan.x, 0.0);
        float tB1 = min(cylSpan.y, tSceneMax);
        if (tB1 > tB0) {
            const int BEAM_STEPS = 16;
            float dsBeam = (tB1 - tB0) / float(BEAM_STEPS);
            float beamJitter = interleavedGradientNoise(floor(fragCoord) + vec2(11.0, 29.0), 0);
            float mu = dot(rd, SUN_DIR);
            float beamPhase = 4.0 * PI * phaseDualHG(mu, 0.72, -0.20, 0.78);

            for (int k = zero; k < BEAM_STEPS; k++) {
                float tb = tB0 + (float(k) + 0.5 + 0.25 * (beamJitter - 0.5)) * dsBeam;
                vec3 pb = ro + rd * tb;
                float shaft = sunShaftProfile(pb) * SHAFT_GAIN;
                if (shaft > 0.004) {
                    vec2 bSeed = fragCoord + vec2(float(k) * 23.0 + 71.0, 13.0);
                    float s0 = estimateShadow(pb, bSeed, mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                    float s1 = (mode == 2) ? s0 : estimateShadow(pb, bSeed + vec2(17.0, 31.0), mode, cap, evals, randomEvents, boundViolations, capExits, skippedBricks);
                    float beamShadow = 0.5 * (s0 + s1);
                    float viewT = (tFogLast > tFogFirst)
                        ? mix(1.0, transmittance.x, smoothstep(tFogFirst, tFogLast, tb))
                        : 1.0;
                    vec3 airScatter = SUN_COLOR * (0.041 * shaft * beamShadow * (0.4 + 0.6 * beamPhase));
                    radiance += viewT * airScatter * dsBeam;
                }
            }
        }
    }
    radiance += SUN_COLOR * SHAFT_GAIN * 0.19 * dustGlints(ro,rd,tSceneMax) * transmittance;
#endif
#if DEBUG_MODE == 4
    vec3 heat = debugHeat(log2(1.0 + float(evals)) / 11.0);
    if (boundViolations > 0) heat = vec3(1.0, 0.0, 0.2);
    else if (capExits > 0) heat = mix(heat, vec3(0.2, 0.9, 1.0), 0.55);
    return heat;
#elif DEBUG_MODE == 5
    float opacity = 1.0 - exp(-viewOpticalDepth);
    float depthNorm = 1.0 - exp(-0.45 * viewOpticalDepth);
    vec3 backdrop = mix(vec3(0.03, 0.045, 0.07), vec3(0.05, 0.08, 0.12), saturate(0.5 + 0.5 * rd.y));
    if (boxSpan.y > boxSpan.x) backdrop += vec3(0.03, 0.04, 0.06);
    vec3 odColor = mix(vec3(0.08, 0.45, 0.78), vec3(1.0, 0.88, 0.55), depthNorm);
    return mix(backdrop, odColor, opacity);
#elif DEBUG_MODE == 6
    vec2 shaftHit = volumeBoxBounds(ro, rd, VOL_MIN, VOL_MAX, 30.0);
    if (shaftHit.y <= shaftHit.x) return vec3(0.04, 0.05, 0.08);
    float odRef = 0.0;
    int eRef = 0;
    float tRef = traceQuadrature(ro, rd, 30.0, 192, odRef, eRef);
    float tEst = 1.0;
    if (mode != 2) {
        int eEst = 0, rEst = 0, bEst = 0, cEst = 0, sEst = 0;
        if (mode == 1) tEst = traceNaiveRatio(ro, rd, 30.0, cap, fragCoord + vec2(3.0, 11.0), eEst, rEst, bEst, cEst);
        else tEst = traceBrickRatio(ro, rd, 30.0, cap, fragCoord + vec2(3.0, 11.0), eEst, rEst, bEst, cEst, sEst);
        boundViolations += bEst;
        capExits += cEst;
    } else {
        tEst = traceQuadrature(ro, rd, 30.0, cap, odRef, eRef);
    }
    float diff = abs(tEst - tRef);
    vec3 vis = mix(vec3(0.05, 0.07, 0.11), vec3(0.95, 0.72, 0.15), saturate(diff * 8.0));
    if (boundViolations > 0) vis = vec3(1.0, 0.05, 0.15);
    return vis;
#endif

    return col * transmittance + radiance;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
#if DEBUG_MODE == 0
    // Concentrate subpixel coverage on the fine rim, stick and reflected highlights.
    vec2 uv = (2.0*fragCoord-iResolution.xy)/iResolution.y;
    vec3 col = vec3(0.0);
    if (uv.y < -0.20) {
        for (int i = 0; i < 4; i++) {
            vec2 offset = vec2(float(i%2),float(i/2))*0.5-0.25;
            col += 0.25*tonemapAgX(renderScene(fragCoord+offset)*1.15);
        }
    } else {
        col = tonemapAgX(renderScene(fragCoord)*1.15);
    }
    col = linearToSrgb(col) + ditherTPDF(fragCoord, 0);
#else
    vec3 col = renderScene(fragCoord);
#endif
    fragColor = vec4(col, 1.0);
}
