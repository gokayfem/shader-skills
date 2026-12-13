// Relightable transfer for a curled botanical leaf with rolled margins, 3-tier sculpted venation,
// self-shadowing, chlorophyll green crease bounce, and thin-leaf front/back translucent transmission.
// @render time=1.2
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=2
// @variant DEBUG_MODE=3
// @variant DEBUG_MODE=4
// @variant DEBUG_MODE=5
// @variant DEBUG_MODE=6
#define DEBUG_MODE 0 // 1 direct-only, 2 indirect-only, 3 reference, 4 coarse proxy, 5 order-3 SH, 6 error heatmap

const float LAMP_ANGLE = 0.0;
const float LAMP_POWER = 2.2;
const float CAMERA_ARC = 0.72;
const float SH_WINDOW = 1.0;

// ---- Blade in material coordinates. The atlas, when supplied, uses a rest pose ----

float breeze(float u) {
    float t = TAU * (iTime - 1.2) / 3.0 - 2.7 * u;
    return sin(t) + 0.32 * sin(2.0 * t + 1.3);
}

float leafXMid(float u) {
    return 0.063 * sin(u * PI * 1.48 - 0.25) + 0.029*u*u*breeze(u);
}

float leafYArch(float u) {
    return -0.124 + 0.115 * exp(-u*12.0) + 0.039*pow(abs(2.0*u-0.72),2.0)
        + pow(u,5.0)*(0.473+0.062*breeze(u));
}

float leafHalfWidth(float u) {
    float uc = clamp(u, 0.0, 1.0);
    float s = max(sin(pow(max(uc, 1e-6), 0.78) * PI), 0.0);
    return 0.471 * pow(s, 0.75) * (1.0 + 0.037 * sin(uc * 12.0) + 0.014*sin(uc*54.0)+0.004*sin(uc*137.0));
}

float leafCurlFactor(float u) {
    return 0.58 + 0.42 * sin(clamp(u, 0.0, 1.0) * PI);
}

float leafYFold(float lx, float u, float v) {
    const float rc = 0.048;
    float curl = leafCurlFactor(u);
    float ax = abs(lx);
    float q = abs(v);
    float roll = smoothstep(0.74, 1.0, q);
    float crease = 0.98 * (sqrt(lx * lx + rc * rc) - rc);
    float involute = 0.34 * pow(max(ax / 0.48, 1e-6), 2.7);
    float asym = 0.045 * (lx / 0.48) * smoothstep(0.0, 0.35, ax);
    float rimRoll = 0.057 * roll * roll * (1.0 - 0.35 * roll);
    float sgn = lx >= 0.0 ? 1.0 : -1.0;
    float wave = 0.025*sin(17.0*u + sgn) + 0.008*sin(46.0*u - 2.0*sgn);
    float twist = lx * (0.18*sin(8.0*u + 1.6) + 0.089*breeze(u));
    float taper = smoothstep(0.0, 0.15, leafHalfWidth(u));
    return curl*(0.47*crease + 0.41*involute - 1.82*asym) + twist
        + taper*(rimRoll + wave*q*q + roll*0.003*sin(u*121.0 + sgn));
}

// Compress the sheet horizontally with height. This invertible warp
// lets both the lip and the terminal hook turn back over the blade.
vec2 unroll(vec3 p) {
    float h = max(p.y+0.075,0.0);
    return p.xz + vec2(p.x*(p.x<0.0 ? 2.45 : 1.8),5.4*max(p.z-0.16,0.0))*h*h;
}

float leafSheetY(vec2 xz, out float u, out float v, out bool inside) {
    u = clamp((xz.y + 0.80) / 1.60, 0.0, 1.0);
    float w = leafHalfWidth(u);
    float lx = xz.x - leafXMid(u);
    v = clamp(lx / max(w, 1e-4), -1.0, 1.0);
    inside = (xz.y >= -0.80) && (xz.y <= 0.80) && (abs(lx) <= w) && (w > 1e-4);
    return leafYArch(u) + leafYFold(lx, u, v);
}

vec3 leafPos(float u, float v) {
    float w = leafHalfWidth(u);
    float lx = v * w;
    float y = leafYArch(u)+leafYFold(lx,u,v);
    float h = max(y+0.075,0.0);
    float z = 1.60*u - 0.80;
    float x = leafXMid(u)+lx;
    x /= 1.0+(x<0.0 ? 2.45 : 1.8)*h*h;
    z -= max(z-0.16,0.0)*(1.0-1.0/(1.0+5.4*h*h));
    return vec3(x,y,z);
}

vec3 leafNormal(float u, float v) {
    const float e = 1e-3;
    vec3 du = leafPos(min(u + e, 1.0), v) - leafPos(max(u - e, 0.0), v);
    vec3 dv = leafPos(u, min(v + e, 1.0)) - leafPos(u, max(v - e, -1.0));
    du *= inversesqrt(max(dot(du, du), 1e-12));
    dv *= inversesqrt(max(dot(dv, dv), 1e-12));
    vec3 n = cross(du, dv);
    return n * inversesqrt(max(dot(n, n), 1e-12));
}

// Alternate the branch origins and sweep each rib into the marginal loop.
float veinPhase(float u, float q, float side) {
    return 9.4*u + 0.18*sin(11.0*u + side) - 0.12*side
        - q*(1.23 + 0.23*sin(25.0*u + side) + 0.54*q*q)
        + 0.024*sin(68.0*u + 16.0*q);
}

// Fast venation & optics for indirect bounce rays and GPU baker (no Voronoi cell loops)
void leafOpticsBounce(float u, float v, out vec3 rhoFront, out vec3 rhoBack, out vec3 tau) {
    float w = leafHalfWidth(u);
    float lx = v * w;
    float q = abs(v);
    float sgnV = v >= 0.0 ? 1.0 : -1.0;
    float bladeEnv = smoothstep(0.02, 0.11, u) * (1.0 - smoothstep(0.89, 0.99, u));
    float midW = mix(0.016, 0.0025, pow(clamp(u, 0.0, 1.0), 0.85));
    float midrib = exp(-(lx * lx) / max(midW * midW, 1e-7)) * smoothstep(-0.01, 0.04, u) * (1.0 - smoothstep(0.94, 1.01, u));
    float archPhase = veinPhase(u,q,sgnV);
    float secDist = abs(fract(archPhase) - 0.5);
    float secW = mix(0.033, 0.015, q);
    float secVein = exp(-(secDist * secDist) / max(secW * secW, 1e-7))
        * bladeEnv * smoothstep(0.002, 0.018, q) * (1.0 - smoothstep(0.84, 0.97, q));
    float rimBead = exp(-pow((1.0 - q) / 0.072, 2.0)) * smoothstep(0.01, 0.08, u) * (1.0 - smoothstep(0.94, 1.0, u));
    float veinMask = clamp(max(midrib, 0.68 * secVein), 0.0, 1.0);
    float veinOpt = clamp(midrib * 1.15 + secVein * 0.68 + rimBead * 0.32, 0.0, 1.45);
    float marginShade = 1.0 - 0.12 * smoothstep(0.62, 0.96, q);
    float mottle = 0.965 + 0.035 * sin(u * 23.0 + v * 17.0) * cos(u * 13.0 - v * 19.0);
    float tint = marginShade * mottle;
    vec3 fBase = mix(vec3(0.088, 0.39, 0.044), vec3(0.22, 0.45, 0.082), veinMask);
    rhoFront = mix(fBase, vec3(0.15, 0.41, 0.062), 0.32 * rimBead) * tint;
    vec3 bBase = mix(vec3(0.15, 0.39, 0.105), vec3(0.25, 0.46, 0.135), veinMask);
    rhoBack = mix(bBase, vec3(0.19, 0.41, 0.095), 0.28 * rimBead) * tint;
    tau = leafBeerTransmittance(vec3(0.17, 0.44, 0.042), vec3(2.1, 1.55, 2.7), veinOpt);
}

// Smooth macro/meso vein + C-infinity bullate pillow + rolled rim height (zero Voronoi; cheap to differentiate)
float leafMacroRelief(float u, float v, bool isFront, out float midrib, out float secVein, out float loopVein, out float rimBead) {
    float w = leafHalfWidth(u);
    float lx = v * w;
    float q = abs(v);
    float sgnV = v >= 0.0 ? 1.0 : -1.0;
    float bladeEnv = smoothstep(0.02, 0.11, u) * (1.0 - smoothstep(0.89, 0.99, u));

    float midW = mix(0.016, 0.0025, pow(clamp(u, 0.0, 1.0), 0.85));
    midrib = exp(-(lx * lx) / max(midW * midW, 1e-7)) * smoothstep(-0.01, 0.04, u) * (1.0 - smoothstep(0.94, 1.01, u));
    float dGroove = abs(lx) - midW * 1.18;
    float midGroove = exp(-(dGroove * dGroove) / max(0.30 * midW * midW, 1e-7)) * bladeEnv;

    float archPhase = veinPhase(u,q,sgnV);
    float fPhase = fract(archPhase);
    float secDist = abs(fPhase - 0.5);
    float secW = mix(0.033, 0.015, q);
    float secEnv = bladeEnv * smoothstep(0.002, 0.018, q) * (1.0 - smoothstep(0.84, 0.97, q));
    secVein = exp(-(secDist * secDist) / max(secW * secW, 1e-7)) * secEnv;
    float loopDist = abs(q - 0.86 - 0.018 * sin(archPhase * TAU));
    loopVein = exp(-(loopDist * loopDist) / 0.00075) * bladeEnv * 0.24;
    float pillow = (0.5 + 0.5 * cos(fPhase * TAU)) * secEnv;

    rimBead = exp(-pow((1.0 - q) / 0.072, 2.0)) * smoothstep(0.01, 0.08, u) * (1.0 - smoothstep(0.94, 1.0, u));
    float rimTuck = exp(-pow(abs(q - 0.885) / 0.042, 2.0)) * bladeEnv;

    float hFront = 0.005 * midrib - 0.0015 * midGroove + 0.009 * pillow - 0.0021 * secVein - 0.0012 * loopVein
        + 0.004 * rimBead - 0.0030 * rimTuck;
    float hBack = 0.008 * midrib + 0.0025 * secVein + 0.0020 * loopVein - 0.0020 * pillow + 0.004 * rimBead;
    return isFront ? hFront : hBack;
}

// Primary-hit 3-tier botanical optics + single-pass Voronoi tertiary/areole gradient (1 Voronoi call per tier)
void leafOpticsPrimary(
    float u, float v, bool isFront,
    out vec3 rhoFront, out vec3 rhoBack, out vec3 tau, out float veinMask, out float rimMask, out float hMacro, out vec2 areoleGrad
) {
    float midrib, secVein, loopVein, rimBead;
    hMacro = leafMacroRelief(u, v, isFront, midrib, secVein, loopVein, rimBead);
    float q = abs(v);
    float bladeEnv = smoothstep(0.02, 0.11, u) * (1.0 - smoothstep(0.89, 0.99, u));
    float tertEnv = bladeEnv * smoothstep(0.05, 0.16, q) * (1.0 - smoothstep(0.86, 0.98, q));

    // Single voronoiBorder call per tier returns both edge distance (.x) and cell center vector (.yz)
    vec2 st = vec2(1.6*u, v*leafHalfWidth(u));
    vec2 net = st + 0.004*vec2(gradientNoise(st*54.0),gradientNoise(st*63.0+1.4));
    vec3 c1 = voronoiBorder(net*vec2(26.0,21.0), 0.94);
    vec3 c2 = voronoiBorder(net*62.0 + 3.7, 0.91);
    float tertVein = (1.0 - smoothstep(0.0, 0.095, c1.x)) * tertEnv;
    float areoleVein = (1.0 - smoothstep(0.0, 0.085, c2.x)) * tertEnv * 0.38;
    // Analytic micro-dome tilt directly from cell vector c1.yz (zero extra Voronoi calls!)
    areoleGrad = c1.yz * (smoothstep(0.02, 0.25, c1.x) * (1.0 - smoothstep(0.30, 0.70, c1.x)) * tertEnv * (isFront ? 0.25 : -0.13));

    veinMask = clamp(max(midrib, max(0.68 * secVein, loopVein)), 0.0, 1.0);
    rimMask = rimBead;
    float veinOpt = clamp(midrib * 1.15 + secVein * 0.68 + loopVein * 0.38 + tertVein * 0.19 + areoleVein * 0.10 + rimBead * 0.32, 0.0, 1.45);

    float tissue = gradientNoise(st*6.0) + 0.48*gradientNoise(st*19.0)
                 + 0.29*gradientNoise(st*52.0) + 0.17*gradientNoise(st*140.0);
    float sun = smoothstep(0.05,1.25,0.59*q + 0.31*u + tissue*0.38 + 0.10*gradientNoise(st*2.5));
    // Forks diverge from the parent then disappear in its areoles.
    float branch = veinPhase(u,q,sign(v));
    float fork = abs(fract(branch + 0.67*(q-0.34) + 0.034*tissue) - 0.5);
    float twig = (1.0-smoothstep(0.0,0.034,fork))*smoothstep(0.27,0.4,q)
               * (1.0-smoothstep(0.67,0.94,q))*bladeEnv;
    veinOpt += 0.42*twig;
    veinMask = max(veinMask,twig*0.42);
    float lace = (tertVein + areoleVein)*(1.0-veinMask);
    float age = q + tissue*0.10 + 0.17*pow(u,5.0)+0.028*gradientNoise(st*136.0);
    float dry = smoothstep(0.94,1.03,age);
    float rust = smoothstep(1.0,1.08,age);
    // Each necrotic spot has a dry core and a yellow ring. Concentrate
    // them at the stressed margin and spare the vascular tissue.
    vec2 spotCell = net*28.0;
    float pick = hash12(floor(spotCell));
    vec2 center = 0.5+0.37*(hash22(floor(spotCell)+12.3)-0.5);
    float spot = length(fract(spotCell)-center) + 0.137*gradientNoise(st*145.0)
               + 0.16*hash12(floor(spotCell)-7.5);
    float stress = smoothstep(0.48,0.83,q)*(1.0-veinMask)*smoothstep(0.82,0.99,pick);
    float halo = (1.0-smoothstep(0.115,0.295,spot))*stress;
    float lesion = (1.0-smoothstep(0.08,0.19,spot))*stress;
    float freckles = smoothstep(0.30,0.47,gradientNoise(st*74.0)+0.34*tissue);
    vec3 green = mix(vec3(0.005,0.048,0.013),vec3(0.178,0.296,0.016),sun*sun);
    green *= max(0.28,1.0 + 0.47*tissue + 0.10*lace - 0.46*freckles);
    green += vec3(0.014,0.024,0.003)*lace;
    float fiber = gradientNoise(vec2(u*35.0,st.y*390.0));
    float core = smoothstep(0.35,0.96,midrib);
    vec3 rib = vec3(0.156,0.239,0.035)*(0.88+0.32*fiber+0.22*tissue);
    rib += vec3(0.15,0.096,0.018)*core;
    rhoFront = mix(green,rib,max(veinMask,core));
    rhoFront = mix(rhoFront,mix(vec3(0.58,0.23,0.026),vec3(0.108,0.026,0.006),rust),dry);
    rhoFront = mix(rhoFront,vec3(0.36,0.156,0.01),halo*0.63);
    rhoFront = mix(rhoFront,vec3(0.042,0.009,0.002),lesion);
    veinOpt += lesion;
    rhoBack = rhoFront*0.84 + vec3(0.02,0.035,0.024);
    tau = leafBeerTransmittance(mix(vec3(0.034,0.18,0.009),vec3(0.42,0.46,0.019),sun)
        * (1.0+0.26*tissue-0.27*dry-0.34*rust), vec3(2.1,1.55,2.7),veinOpt);
}

// ---- AABB-bounded ray-sheet intersection + bisection ----

vec2 leafAABB(vec3 ro, vec3 rd) {
    vec3 inv = mix(vec3(-1.0),vec3(1.0),step(vec3(0.0),rd))/max(abs(rd),vec3(1e-7));
    vec3 t0 = (vec3(-0.56, -0.18, -0.81) - ro) * inv;
    vec3 t1 = (vec3(0.59, 0.92, 0.81) - ro) * inv;
    vec3 tsm = min(t0, t1);
    vec3 tbg = max(t0, t1);
    return vec2(max(max(tsm.x, tsm.y), tsm.z), min(min(tbg.x, tbg.y), tbg.z));
}

bool intersectLeaf(vec3 ro, vec3 rd, float tMin, int steps, out float tHit, out float uHit, out float vHit, out bool isFront) {
    vec2 box = leafAABB(ro, rd);
    float tStart = max(box.x, tMin);
    if (box.y <= tStart + 1e-5) return false;
    float dt = (box.y - tStart) / float(steps);
    float u0, v0;
    bool ins0;
    vec3 pPrev = ro + rd * tStart;
    float gPrev = pPrev.y - leafSheetY(unroll(pPrev), u0, v0, ins0);
    float tPrev = tStart;
    for (int i = 1; i <= 144; i++) {
        if (i > steps) break;
        float tCur = tStart + dt * float(i);
        vec3 pCur = ro + rd * tCur;
        float uc, vc;
        bool insc;
        float gCur = pCur.y - leafSheetY(unroll(pCur), uc, vc, insc);
        if (gPrev * gCur <= 0.0 || abs(gCur) < 1e-5) {
            float a = tPrev, b = tCur, ga = gPrev;
            float um = uc, vm = vc;
            bool insm = insc;
            for (int k = 0; k < 9; k++) {
                float m = 0.5 * (a + b);
                vec3 pm = ro + rd * m;
                float gm = pm.y - leafSheetY(unroll(pm), um, vm, insm);
                if (ga * gm <= 0.0) {
                    b = m;
                } else {
                    a = m;
                    ga = gm;
                }
            }
            float tm = 0.5 * (a + b);
            vec3 pm = ro + rd * tm;
            leafSheetY(unroll(pm), um, vm, insm);
            if (insm) {
                tHit = tm;
                uHit = um;
                vHit = vm;
                isFront = dot(rd, leafNormal(um, vm)) < 0.0;
                return true;
            }
        }
        tPrev = tCur;
        gPrev = gCur;
    }
    return false;
}

float leafVisibility(vec3 p, vec3 n, vec3 lDir, int steps) {
    float th, uh, vh;
    bool fr;
    return intersectLeaf(p + n * 0.011, lDir, 0.008, steps, th, uh, vh, fr) ? 0.0 : 1.0;
}

// Graceful curved petiole stem joining the leaf base at z = -0.80
float sdPetiole(vec3 p) {
    vec3 a = vec3(leafXMid(0.01), leafYArch(0.01) - 0.009, -0.786);
    vec3 b = vec3(leafXMid(0.0) - 0.025, -0.109, -1.10);
    float s = clamp((-0.78 - p.z) / 0.32, 0.0, 1.0);
    float rad = mix(0.014, 0.012, s) + 0.004 * smoothstep(0.75, 1.0, s);
    p.xy += vec2(0.054,-0.021)*sin(PI*s);
    return sdCapsule(p, a, b, rad);
}

bool tracePetiole(vec3 ro, vec3 rd, float maxT, out float tHit, out vec3 nHit) {
    float t = 0.05;
    for (int i = 0; i < 84; i++) {
        vec3 p = ro + rd * t;
        float d = sdPetiole(p);
        if (d < 0.00045) {
            tHit = t;
            vec2 e = vec2(0.002, -0.002);
            nHit = normalize(
                e.xyy * sdPetiole(p + e.xyy) + e.yyx * sdPetiole(p + e.yyx) +
                e.yxy * sdPetiole(p + e.yxy) + e.xxx * sdPetiole(p + e.xxx)
            );
            return true;
        }
        t += 0.69*d;
        if (t > maxT) break;
    }
    return false;
}

vec3 leafLampDir(float phi) {
    return normalize(vec3(sin(phi) * 0.92, 0.54 * cos(phi) + 0.37, 0.38 * cos(phi - 0.85)));
}

void leafTangentBasis(vec3 n, out vec3 t, out vec3 b) {
    vec3 up = abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    t = normalize(cross(up, n));
    b = cross(n, t);
}

// Compute surface tangents along leaf UV for physically oriented vein/rim bump mapping
void leafUVFrame(float u, float v, out vec3 tU, out vec3 tV, out vec3 nFront) {
    const float e = 1e-3;
    vec3 du = leafPos(min(u + e, 1.0), v) - leafPos(max(u - e, 0.0), v);
    vec3 dv = leafPos(u, min(v + e, 1.0)) - leafPos(u, max(v - e, -1.0));
    tU = normalize(du);
    nFront = normalize(cross(du, dv));
    tV = normalize(cross(nFront, tU));
}

// A small area source for primary lighting. Rotate samples in a fixed lamp frame.
float penumbra(vec3 p,vec3 n,vec3 light) {
    vec3 x = normalize(cross(light,vec3(0,0,1)));
    vec3 y = cross(light,x);
    float value = 0.0;
    for(int i=0;i<12;i++) {
        float a = float(i)*2.4;
        vec3 l = normalize(light + (x*cos(a)+y*sin(a))*sqrt(float(i))*0.038);
        value += leafVisibility(p,n,l,40);
    }
    return value/12.0;
}

// Stratified 24-ray cosine-hemisphere directly integrated physical transport
void leafReferenceTransport(
    vec3 p, vec3 nFront, vec3 rhoFront, vec3 rhoBack, vec3 tau, bool isFront, vec3 lDir, float seed,
    out vec3 directRefl, out vec3 indirectAndTrans
) {
    vec3 nBack = -nFront;
    float ndlF = max(dot(nFront, lDir), 0.0);
    float ndlB = max(dot(nBack, lDir), 0.0);
    float visF = ndlF > 1e-4 ? penumbra(p,nFront,lDir) : 0.0;
    float visB = ndlB > 1e-4 ? penumbra(p,nBack,lDir) : 0.0;
    float eF0 = ndlF * visF;
    float eB0 = ndlB * visB;

    vec3 dirF = rhoFront * eF0;
    vec3 dirB = rhoBack * eB0;
    vec3 transF = tau * eB0;
    vec3 transB = tau * eF0;

    // Stratified 24-ray cosine-weighted hemisphere integration across the fold
    vec3 tF, bF;
    leafTangentBasis(nFront, tF, bF);
    float ang = TAU * seed;
    float ca = cos(ang), sa = sin(ang);
    vec3 tr = tF * ca + bF * sa;
    vec3 br = -tF * sa + bF * ca;

    vec3 eBounceF = vec3(0.0);
    const int N_HEMI = 24;
    const float GOLDEN = 2.39996323;
    for (int i = 0; i < N_HEMI; i++) {
        float u1 = (float(i) + 0.5) / float(N_HEMI);
        float phiH = float(i) * GOLDEN;
        float r = sqrt(u1);
        vec3 rdH = tr * (r * cos(phiH)) + br * (r * sin(phiH)) + nFront * sqrt(max(1.0 - u1, 0.0));
        float th, uh, vh;
        bool hFront;
        if (intersectLeaf(p + nFront * 0.011, rdH, 0.012, 24, th, uh, vh, hFront)) {
            vec3 ph = p + nFront * 0.011 + rdH * th;
            vec3 nh = leafNormal(uh, vh);
            vec3 rfH, rbH, tauH;
            leafOpticsBounce(uh, vh, rfH, rbH, tauH);
            float hNdlF = max(dot(nh, lDir), 0.0);
            float hNdlB = max(dot(-nh, lDir), 0.0);
            float hVisF = hNdlF > 1e-4 ? leafVisibility(ph, nh, lDir, 20) : 0.0;
            float hVisB = hNdlB > 1e-4 ? leafVisibility(ph, -nh, lDir, 20) : 0.0;
            vec3 bOut = hFront
                ? (rfH * (hNdlF * hVisF) + tauH * (hNdlB * hVisB))
                : (rbH * (hNdlB * hVisB) + tauH * (hNdlF * hVisF));
            // 2nd+3rd bounce Neumann series in deep chlorophyll fold (~1.20)
            eBounceF += bOut * 1.20;
        }
    }
    eBounceF /= float(N_HEMI);

    directRefl = isFront ? dirF : dirB;
    indirectAndTrans = isFront
        ? (transF + rhoFront * eBounceF)
        : (transB + tau * eBounceF);
}

// Small pinned droplets. Intersect a spherical cap in the local tangent
// plane and approximate its focused transmitted light on the cuticle.
vec3 dew(vec3 col, vec3 p, vec3 view, vec3 light, vec3 lamp, vec3 anchor,
         vec3 base, vec3 trans) {
    vec3 foot = leafPos(anchor.x,anchor.y);
    float r = anchor.z;
    vec3 d = (p-foot)/r;
    if(dot(d,d)>7.0) return col;
    vec3 n = leafNormal(anchor.x,anchor.y);
    float nv = max(dot(n,view),0.18);
    d -= view*(dot(n,d)/nv);
    vec3 c = d + n*0.28;
    float b = dot(c,view);
    float disc = b*b - dot(c,c) + 1.0;
    float t = sqrt(max(0.0,disc)) - b;
    float aa = clamp(1.4/(r*iResolution.y),0.014,0.34);
    float cover = smoothstep(-aa,aa,disc)*smoothstep(-aa,aa,t);
    float nl = max(dot(n,light),0.0);
    vec3 along = light - n*dot(n,light);
    float shadow = length(d+along*0.64);
    col *= 0.53 + 0.47*smoothstep(0.77,1.24,shadow);
    col += lamp*nl*vec3(0.22,0.32,0.046)*exp(-12.0*shadow*shadow);
    if(cover<=0.0) return col;
    vec3 h = normalize(c + view*t);
    vec3 ref = reflect(-view,h);
    float fr = fresnelSchlick(max(dot(h,view),0.0),vec3(0.022)).x;
    // Refract into water, intersect the tangent plane, then map that
    // new point back to the same vein and pigment model as the blade.
    vec3 ray = refract(-view,h,1.0/1.333);
    vec3 sampleP = p + r*t*(view + ray*nv/max(-dot(ray,n),0.15));
    float u,v; bool valid;
    leafSheetY(unroll(sampleP),u,v,valid);
    vec3 f,bk,tr;
    float vein,rim,height;
    vec2 grad;
    leafOpticsPrimary(u,v,true,f,bk,tr,vein,rim,height,grad);
    float back = max(-dot(n,light),0.0);
    vec3 ratio = (f*(0.22+nl)+tr*back+0.014)/(base*(0.22+nl)+trans*back+0.014);
    vec3 lens = col*clamp(ratio,0.25,3.2)*(0.18+0.95*smoothstep(0.01,0.82,disc));
    lens += lamp*vec3(0.44,0.56,0.14)*nl*exp(-17.0*dot(d+0.58*along,d+0.58*along));
    float glint = pow(max(dot(ref,light),0.0),87.0);
    float window = smoothstep(0.48,0.61,ref.y)*smoothstep(0.61,0.74,-ref.x);
    float strip = exp(-128.0*pow(abs(ref.z+0.18),2.0))*smoothstep(0.65,0.89,ref.y);
    vec3 sky = vec3(0.54,0.77,1.0)*(0.063+1.9*smoothstep(0.32,0.85,ref.y)+64.0*window+28.0*strip);
    return mix(col,mix(lens,sky,fr) + lamp*glint*3.2,cover);
}

// On the slate water spreads out. Use a lower cap with a broader
// footprint, and a narrow caustic on its far side.
vec3 wetSlate(vec3 base,vec2 x,vec3 rd,vec3 l,vec3 energy,vec3 bead) {
    vec2 offset = (x-bead.xy)/bead.z;
    if(dot(offset,offset)>6.25) return base;
    vec3 c = vec3(offset.x,0.63,offset.y);
    float b = dot(rd,c);
    float h = 1.0-dot(c,c)+b*b;
    float dist = b+sqrt(max(h,0.0));
    float aa = clamp(1.3/(bead.z*iResolution.y),0.02,0.35);
    float cover = smoothstep(-aa,aa,h)*smoothstep(-aa,aa,dist);
    float d = length(offset+0.5*l.xz);
    base *= mix(0.34,1.0,smoothstep(0.53,1.05,d));
    base += energy*0.07*exp(-15.0*d*d);
    if(cover<=0.0) return base;
    vec3 n = normalize(c-rd*dist);
    vec3 r = reflect(rd,n);
    float f = fresnelSchlick(max(dot(n,-rd),0.0),vec3(0.022)).x;
    float window = smoothstep(0.54,0.68,r.y)*smoothstep(0.59,0.72,-r.x);
    vec3 light = vec3(0.52,0.74,1.0)*(0.015+0.86*smoothstep(0.15,0.78,r.y)+16.0*window);
    vec3 glint = energy*1.8*pow(max(dot(r,l),0.0),58.0);
    return mix(base,mix(base*0.44,light,f)+glint,cover);
}

vec3 photograph(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;

    // Camera orbit: slider CAMERA_ARC + pointer drag
    float az = CAMERA_ARC + 0.72;
    float elev = 0.395;
    if (iMouse.z > 0.0) {
        vec2 m = iMouse.xy / max(iResolution.xy, vec2(1.0));
        az = (m.x - 0.5) * TAU + az;
        elev = mix(-0.42, 1.15, clamp(m.y, 0.0, 1.0));
    }
    float dist = 3.3;
    vec3 target = vec3(0.012, 0.136, -0.208);
    vec3 ro = target + dist * vec3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az));
    vec3 rd = cameraRay(cameraMatrix(ro, target, 0.0), uv, 5.68);

    // Rotating lamp across the fold: 3.0s seamless loop, hero oblique pose at t = 1.2
    float phi = (iTime - 1.2) * (TAU / 3.0) + 0.68 + LAMP_ANGLE;
    vec3 lDir = leafLampDir(phi);
    vec3 lampCol = vec3(1.22, 1.01, 0.76) * LAMP_POWER;
    vec3 skyFill = vec3(0.22, 0.31, 0.42);

    // Clean botanical studio gradient with subtle directional lamp glow
    float vig = vignette(uv, 1.85);
    float lampGlow = pow(max(dot(rd, lDir), 0.0), 18.0);
    vec3 bg = mix(vec3(0.015, 0.021, 0.019), vec3(0.030, 0.042, 0.036), clamp(rd.y * 0.5 + 0.5, 0.0, 1.0)) * (0.55 + 0.45 * vig);
    bg += vec3(0.14, 0.12, 0.09) * lampGlow * (0.20 + 0.08 * LAMP_POWER);

    // Subtle dark slate studio surface below the leaf with soft projected shadow
    float tFloor = (-0.125 - ro.y) / min(rd.y,-1e-5);
    if (rd.y < -1e-4 && tFloor > 0.0 && tFloor < 10.0) {
        vec3 pf = ro + rd*tFloor;
        vec2 x = pf.xz;
        float u = clamp((x.y+0.8)/1.6,0.0,1.0);
        float dx = x.x-leafXMid(u);
        float gap = max(0.0,leafYArch(u)+0.125);
        float ao = exp(-6.0*abs(dx)-8.0*gap-12.0*max(abs(x.y)-0.8,0.0));
        ao = max(ao,0.63*exp(-3.7*abs(dx)-3.1*gap-12.0*max(abs(x.y)-0.8,0.0)));
        float contact = exp(-28.0*max(sdPetiole(pf),0.0));
        float petioleU = clamp((-x.y-0.78)/0.32,0.0,1.0);
        vec2 stalk = vec2(leafXMid(0.0)-0.025*petioleU-0.054*sin(PI*petioleU),-0.78-0.32*petioleU);
        float reach = 0.018+0.061*(1.0-petioleU);
        contact = max(contact,(0.49+0.51*petioleU)*exp(-length(stalk-x)/reach));
        vec3 projected = pf + lDir*max(0.0,0.085*(1.0-smoothstep(0.78,1.10,-x.y)));
        contact = max(contact,0.74*exp(-46.0*max(sdPetiole(projected),0.0)));
        float sh = 0.0;
        for(int k=0;k<12;k++) {
            float a = 2.4*float(k);
            vec3 l = normalize(lDir + vec3(cos(a),0.0,sin(a))*0.11*sqrt(float(k)));
            sh += leafVisibility(pf,vec3(0,1,0),l,32)/12.0;
        }
        vec2 stone = mat2(0.94,0.34,-0.34,0.94)*x;
        stone.x += 0.055*gradientNoise(stone*4.0)+0.006*gradientNoise(stone*27.0);
        float grain = gradientNoise(stone*5.0)+0.57*gradientNoise(stone*vec2(64,19))
            + 0.45*gradientNoise(stone*103.0)+0.52*gradientNoise(stone*182.0);
        float cleavage = gradientNoise(stone*vec2(42,5))+0.34*gradientNoise(stone*vec2(94,20));
        float flake = smoothstep(0.18,0.24,cleavage);
        float edge = exp(-46.0*abs(cleavage-0.187));
        float quartz = exp(-120.0*abs(stone.x - 0.33*stone.y + 0.59));
        vec3 slate = vec3(0.021,0.031,0.041)*max(0.18,0.82+0.38*grain+0.19*flake+edge*0.23+quartz*0.52);
        float pool = exp(-2.1*dot(x+vec2(0.8,0.0),x+vec2(0.8,0.0)));
        slate += vec3(0.075,0.11,0.127)*pool*(1.0+0.67*grain+0.51*edge);
        vec3 floorCol = slate * (skyFill + lampCol*max(lDir.y,0.0)*sh*0.49)
            * (1.0-0.97*ao)*(1.0-0.99*contact)*(0.15+0.85*vig);
        vec3 energy = lampCol*max(lDir.y,0.0)*sh;
        floorCol = wetSlate(floorCol,x,rd,lDir,energy,vec3(0.345,0.455,0.046));
        floorCol = wetSlate(floorCol,x,rd,lDir,energy,vec3(0.411,0.408,0.018));
        floorCol = wetSlate(floorCol,x,rd,lDir,energy,vec3(0.307,0.572,0.012));
        floorCol = wetSlate(floorCol,x,rd,lDir,energy,vec3(0.26,-0.90,0.033));
        floorCol = wetSlate(floorCol,x,rd,lDir,energy,vec3(0.30,-0.94,0.014));
        bg = mix(bg,floorCol,1.0-smoothstep(5.0,10.0,tFloor));
    }

    float tLeaf = 1e9, uHit = 0.0, vHit = 0.0;
    bool isFront = true;
    bool hitLeaf = intersectLeaf(ro, rd, 0.05, 132, tLeaf, uHit, vHit, isFront);

    float tStem = 1e9;
    vec3 nStem = vec3(0.0, 1.0, 0.0);
    bool hitStem = tracePetiole(ro, rd, hitLeaf ? tLeaf : 6.0, tStem, nStem);

    vec3 col = bg;

    if (hitStem && (!hitLeaf || tStem < tLeaf)) {
        vec3 p = ro + rd * tStem;
        float vis = leafVisibility(p, nStem, lDir, 24);
        float fiber = gradientNoise(vec2(nStem.x*22.0,p.z*21.0));
        float cap = smoothstep(1.075,1.113,-p.z);
        vec3 stemAlb = mix(vec3(0.235,0.32,0.042),vec3(0.26,0.074,0.018),cap);
        stemAlb *= 0.91 + 0.34*fiber + 0.2*gradientNoise(p.xz*87.0);
        float ndl = max(dot(nStem, lDir), 0.0) * vis;
        vec3 spec = specularGGX(nStem, -rd, lDir, 0.50, vec3(0.03)) * vis;
        col = stemAlb * (skyFill + lampCol * ndl) + lampCol * spec;
#if DEBUG_MODE == 1
        col = lampCol*(stemAlb*ndl+spec);
#endif
#if DEBUG_MODE == 2
        col = stemAlb * skyFill;
#elif DEBUG_MODE == 6
        col = vec3(0.0);
#endif
    } else if (hitLeaf) {
        vec3 p = ro + rd * tLeaf;
        vec3 tU, tV, nFront;
        leafUVFrame(uHit, vHit, tU, tV, nFront);
        vec3 rhoFront, rhoBack, tau;
        float veinMask, rimMask, hC;
        vec2 areoleGrad;
        leafOpticsPrimary(uHit, vHit, isFront, rhoFront, rhoBack, tau, veinMask, rimMask, hC, areoleGrad);

        // Sculpted macro/meso vein + C-infinity pillow + rolled rim bevel + analytic single-pass Voronoi micro-relief
        float du = 0.0026;
        float dv = 0.0044;
        float d1, d2, d3, d4;
        float hU = leafMacroRelief(min(uHit + du, 1.0), vHit, isFront, d1, d2, d3, d4);
        float hV = leafMacroRelief(uHit, min(vHit + dv, 1.0), isFront, d1, d2, d3, d4);
        float gradU = (hU - hC) / (du * 1.60);
        float gradV = (hV - hC) / max(dv * leafHalfWidth(uHit), 0.0025);

        // Involute rolled-margin bead cylindrical normal bevel near q -> 1.0
        float q = abs(vHit);
        float sgnV = vHit >= 0.0 ? 1.0 : -1.0;
        float rimRoll = smoothstep(0.80, 1.0, q);
        float rimTilt = sgnV * rimRoll * rimRoll * (isFront ? 0.28 : -0.26);

        // Fine cellular cuticle micro-undulation
        float cellMicroU = (gradientNoise(vec2(uHit * 157.0, vHit * 62.0))) * 0.066;
        float cellMicroV = (gradientNoise(vec2(uHit * 157.0 + 7.3, vHit * 62.0 - 5.1))) * 0.066;

        vec2 bumpG = vec2(gradU * 0.85 + areoleGrad.x + cellMicroU, gradV * 0.85 + areoleGrad.y + cellMicroV);
        vec3 nBase = isFront ? nFront : -nFront;
        vec3 nSide = normalize(nBase - tU * bumpG.x - tV * (bumpG.y + rimTilt));
        vec3 vDir = -rd;

        // Silky waxy botanical cuticle roughness contrast with Toksvig-style gradient broadening
        float baseRough = isFront
            ? mix(mix(0.34, 0.48, veinMask), 0.34, 0.74 * rimMask)
            : mix(0.56, 0.44, rimMask);
        float roughness = sqrt(baseRough * baseRough + clamp(dot(bumpG, bumpG) * 0.16, 0.0, 0.15));
        vec3 f0 = isFront ? vec3(mix(0.030, 0.046, rimMask)) : vec3(0.020);
        float visSpec = max(dot(isFront ? nFront : -nFront, lDir), 0.0) > 1e-4
            ? penumbra(p,nBase,lDir)
            : 0.0;
        vec3 spec = specularGGX(nSide, vDir, lDir, roughness, f0) * visSpec * lampCol;
        spec *= 0.54 / (1.0+0.58*spec.g);
        // Grazing rolled-margin cuticle catchlight (energy-conservative Fresnel grazing highlight)
        float rimFres = fresnelSchlick(max(dot(nSide, vDir), 0.0), f0).x;
        vec3 refl = reflect(rd,nSide);
        float strip = exp(-12.0*pow(abs(refl.z+0.36),2.0))*smoothstep(-0.3,0.85,refl.y);
        spec += vec3(0.76,0.90,1.0)*strip*(0.012+0.12*rimFres)*(1.0-0.68*veinMask);
        vec3 rim = vec3(rimFres) * (skyFill * 0.13 + lampCol * 0.095 * rimMask * visSpec * max(dot(nSide, lDir) + 0.45, 0.0));

        // Anchor the hemisphere rotation in blade space so it follows the flex.
        float seed = hash12(floor(vec2(uHit*660.0,vHit*190.0)));
        vec3 directRefl = vec3(0.0);
        vec3 indirectAndTrans = vec3(0.0);
        vec3 leafCol = bg;

#ifdef LEAF_TRANSFER_ATLAS
        // Split direct-shadow (.a) and colored indirect bounce (.rgb) SH reconstruction:
        // Clamping direct-shadow ringing separately prevents negative direct lobes from erasing
        // chlorophyll-green indirect bounce deep inside the shadowed fold under bright grazing light.
        vec4 spF2 = evalLeafAtlasSplitSH2(uHit, vHit, 0, lDir, SH_WINDOW);
        vec4 spB2 = evalLeafAtlasSplitSH2(uHit, vHit, 1, lDir, SH_WINDOW);
        vec3 iFront2 = vec3(max(spF2.a, 0.0)) + max(spF2.rgb, vec3(0.0));
        vec3 iBack2 = vec3(max(spB2.a, 0.0)) + max(spB2.rgb, vec3(0.0));
        vec3 sh2Transfer = shThinLeafTransfer(
            rhoFront * iFront2 + tau * iBack2,
            rhoBack * iBack2 + tau * iFront2,
            isFront, 0.0
        );
        // Track raw direct+bounce before clamping for Mode 6 negative-lobe ringing inspection
        vec3 sh2RawFront = rhoFront * (vec3(spF2.a) + spF2.rgb) + tau * (vec3(spB2.a) + spB2.rgb);
        vec3 sh2RawBack = rhoBack * (vec3(spB2.a) + spB2.rgb) + tau * (vec3(spF2.a) + spF2.rgb);
        vec3 sh2Raw = isFront ? sh2RawFront : sh2RawBack;
#if DEBUG_MODE == 0
        leafCol = sh2Transfer * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 1
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        leafCol = directRefl * lampCol + spec;
#elif DEBUG_MODE == 2
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        leafCol = indirectAndTrans * lampCol;
#elif DEBUG_MODE == 3
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        leafCol = (directRefl + indirectAndTrans) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 4
        vec4 spFC = evalLeafAtlasSplitCoarse(uHit, vHit, 0, lDir, SH_WINDOW);
        vec4 spBC = evalLeafAtlasSplitCoarse(uHit, vHit, 1, lDir, SH_WINDOW);
        vec3 iFrontC = vec3(max(spFC.a, 0.0)) + max(spFC.rgb, vec3(0.0));
        vec3 iBackC = vec3(max(spBC.a, 0.0)) + max(spBC.rgb, vec3(0.0));
        vec3 coarseTransfer = shThinLeafTransfer(rhoFront * iFrontC + tau * iBackC, rhoBack * iBackC + tau * iFrontC, isFront, 0.0);
        leafCol = coarseTransfer * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 5
        vec4 spF3 = evalLeafAtlasSplitSH3(uHit, vHit, 0, lDir);
        vec4 spB3 = evalLeafAtlasSplitSH3(uHit, vHit, 1, lDir);
        vec3 iFront3 = vec3(max(spF3.a, 0.0)) + max(spF3.rgb, vec3(0.0));
        vec3 iBack3 = vec3(max(spB3.a, 0.0)) + max(spB3.rgb, vec3(0.0));
        vec3 sh3Transfer = shThinLeafTransfer(rhoFront * iFront3 + tau * iBack3, rhoBack * iBack3 + tau * iFront3, isFront, 0.0);
        leafCol = sh3Transfer * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 6
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        vec3 refTotal = directRefl + indirectAndTrans;
        vec3 diff = abs(sh2Transfer - refTotal) * LAMP_POWER;
        float errMag = length(diff) * 4.5;
        float negLobe = max(-min(min(sh2Raw.r, sh2Raw.g), sh2Raw.b), 0.0) * LAMP_POWER * 12.0;
        leafCol = mix(vec3(0.02, 0.08, 0.16), vec3(1.0, 0.72, 0.12), clamp(errMag, 0.0, 1.0));
        leafCol = mix(leafCol, vec3(1.0, 0.12, 0.65), clamp(negLobe, 0.0, 1.0));
#endif
#else
        leafReferenceTransport(p, nFront, rhoFront, rhoBack, tau, isFront, lDir, seed, directRefl, indirectAndTrans);
        vec4 c0F, c1F, c0B, c1B;
        float c2F, c2B;
        shProjectLambertL2(nFront, c0F, c1F, c2F);
        shProjectLambertL2(-nFront, c0B, c1B, c2B);
        float shF = max(shEvalL2Windowed(lDir, c0F, c1F, c2F, SH_WINDOW), 0.0);
        float shB = max(shEvalL2Windowed(lDir, c0B, c1B, c2B, SH_WINDOW), 0.0);
        // The reference already includes transmission. Retain just its bounce
        // when replacing the incident Lambert lobes with their SH projections.
        float nl = dot(nFront,lDir);
        float visible = penumbra(p,nl > 0.0 ? nFront : -nFront,lDir);
        shF *= visible;
        shB *= visible;
        vec3 bounce = max(vec3(0.0),indirectAndTrans - tau*max(isFront ? -nl : nl,0.0)*visible);
        vec3 frontResp = rhoFront * shF + tau * shB + bounce;
        vec3 backResp = rhoBack * shB + tau * shF + bounce;
        vec3 transferEst = shThinLeafTransfer(frontResp, backResp, isFront, 0.0);
#if DEBUG_MODE == 0
        leafCol = (directRefl + indirectAndTrans) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 1
        leafCol = directRefl * lampCol + spec;
#elif DEBUG_MODE == 2
        leafCol = indirectAndTrans * lampCol;
#elif DEBUG_MODE == 3
        leafCol = (directRefl + indirectAndTrans) * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 4
        leafCol = transferEst * lampCol + (isFront ? rhoFront : rhoBack) * skyFill + spec + rim;
#elif DEBUG_MODE == 5
        leafCol = vec3(0.5 + 0.5 * nSide.x, 0.5 + 0.5 * nSide.y, 0.25 + 0.75 * veinMask);
#elif DEBUG_MODE == 6
        vec3 diff = abs(transferEst - (directRefl + indirectAndTrans)) * LAMP_POWER * 5.0;
        leafCol = vec3(diff.r + diff.g * 0.5, length(indirectAndTrans) * LAMP_POWER * 2.2, diff.b + 0.15 * veinMask);
#endif
#endif
#if DEBUG_MODE == 0 || DEBUG_MODE == 3 || DEBUG_MODE == 4
        if(isFront) {
            vec3 lit = lampCol*visSpec;
            leafCol = dew(leafCol,p,vDir,lDir,lit,vec3(0.459,-0.54,0.056),rhoFront,tau);
            leafCol = dew(leafCol,p,vDir,lDir,lit,vec3(0.51,-0.69,0.019),rhoFront,tau);
            leafCol = dew(leafCol,p,vDir,lDir,lit,vec3(0.391,-0.49,0.012),rhoFront,tau);
            leafCol = dew(leafCol,p,vDir,lDir,lit,vec3(0.63,-0.39,0.028),rhoFront,tau);
            leafCol = dew(leafCol,p,vDir,lDir,lit,vec3(0.721,0.36,0.012),rhoFront,tau);
            leafCol = dew(leafCol,p,vDir,lDir,lit,vec3(0.228,0.59,0.016),rhoFront,tau);
        }
#endif
        // Subtle smooth silhouette antialiasing along the rolled leaf perimeter
        float edgeDist = min(1.0 - q, min(uHit, 1.0 - uHit));
        float edgeAA = smoothstep(0.0, 0.005, edgeDist);
        col = mix(bg, leafCol, 0.25 + 0.75 * edgeAA);
    }

    return tonemapAgX(max(col,vec3(0.0))*1.02);
}

// Fixed spatial quadrature keeps the silhouette and narrow glints stable.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 sum = vec3(0.0);
    for (int j=0; j<4; ++j) {
        vec2 offset = vec2(float(j),float((j*2+j/2+1)%4))*0.25-0.375;
        sum += photograph(fragCoord+offset);
    }
    vec3 outCol = linearToSrgb(sum*0.25)+ditherTPDF(fragCoord,0);
    fragColor = vec4(clamp(outCol,0.0,1.0),1.0);
}
