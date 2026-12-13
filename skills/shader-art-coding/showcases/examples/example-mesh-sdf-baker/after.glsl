// Mesh-to-distance-field baking study with an error budget:
// Compares a trilinearly sampled 3D SDF grid (closed torus + hollow thin-walled seed capsule) against exact
// analytic SDFs, alongside an exact closed oriented triangle-mesh calibration octahedron (udTriangle +
// triangleSolidAngle generalized winding number). Supports conservative stepping with zero-crossing bisection
// refinement vs naive sphere tracing, cutaway inspection, and world-space error / missed-wall diagnostics.
// Paste-ready version: python3 scripts/glsl_tools.py bundle templates/mesh-sdf-baker.glsl -o scene.glsl
// @render time=0.0
// @variant DEBUG_MODE=1
// @variant DEBUG_MODE=5

#define DEBUG_MODE 0   // 0 final | 1 distance slice | 2 normals | 3 analytic vs sampled & sign | 4 steps | 5 world error & missed wall | 6 lighting terms
#define AA 4           // samples per pixel (4 for stills)

// ---- art and metrology controls (exposed as live sliders in the offline viewer) ----
const float GRID_RES = 64.0;         // discrete 3D SDF grid resolution per axis (16..96)
const float WALL_THICKNESS = 0.068;  // hollow seed-capsule wall thickness in world units (sub-voxel fails!)
const float STEP_MODE = 1.0;         // 1 conservative + bisection refinement | 0 naive unrefined forward trace
const float CUTAWAY = 0.57;          // 0 closed capsule | >0 split-shell cutaway revealing inner wall
const float CAMERA_AZIMUTH = 0.115;   // camera orbit angle (radians)
const float CAMERA_ELEV = 0.745;      // camera elevation angle (radians)
const float LIGHT_ANGLE = -2.16;      // key sun azimuth (radians)
const float EXPOSURE = 1.05;
const float FOCAL = 3.65;

// Tight world-space AABB hugging both the closed torus and hollow seed capsule for finer isotropic voxels.
const vec3 VOL_MIN = vec3(-1.22, -0.02, -0.66);
const vec3 VOL_MAX = vec3(1.22, 1.26, 0.66);

// Subject transforms and dimensions (cleanly separated across x = 0)
const vec3  TORUS_POS = vec3(-0.565, 0.186, -0.005);
const vec2  TORUS_RAD = vec2(0.40, 0.145);
const vec3  CAPSULE_POS = vec3(0.54, 0.655, 0.045);
const float CAPSULE_HALF_H = 0.22;
const float CAPSULE_MID_R = 0.36;
const float CAPSULE_CUT_Y = 0.18;
const vec3  OCTA_POS = vec3(0.01, 0.267, 0.611);
const float OCTA_RAD = 0.14;

const float MAT_FLOOR = 1.0;
const float MAT_PLINTH = 2.0;
const float MAT_TORUS = 3.0;
const float MAT_CAPSULE = 4.0;
const float MAT_OCTA = 5.0;

// Exact analytic SDF of the open-mouthed hollow seed capsule (matches scripts/bake_mesh_sdf.py).
float sdHollowCapsuleExact(vec3 p, float halfH, float midR, float cutY, float wallThick) {
    vec2 q = vec2(length(p.xz), p.y);
    float dRim = length(q - vec2(midR, cutY));
    float dSide = abs(q.x - midR);
    float dBot = abs(length(vec2(q.x, q.y + halfH)) - midR);
    float dCenter = (q.y >= cutY) ? dRim : ((q.y >= -halfH) ? dSide : dBot);
    return dCenter - 0.5 * wallThick;
}

// Exact signed distance to a closed outward-oriented 8-triangle octahedron via udTriangle + triangleSolidAngle.
float sdOctahedronMesh(vec3 p, float r) {
    float bound = length(p) - r * 1.15;
    if (bound > 0.22) return bound;
    vec3 xp = vec3(r, 0.0, 0.0), xn = vec3(-r, 0.0, 0.0);
    vec3 yp = vec3(0.0, r, 0.0), yn = vec3(0.0, -r, 0.0);
    vec3 zp = vec3(0.0, 0.0, r), zn = vec3(0.0, 0.0, -r);

    float d = 1e9;
    float w = 0.0;
    d = min(d, udTriangle(p, xp, yp, zp)); w += triangleSolidAngle(p, xp, yp, zp);
    d = min(d, udTriangle(p, yp, xn, zp)); w += triangleSolidAngle(p, yp, xn, zp);
    d = min(d, udTriangle(p, xn, yn, zp)); w += triangleSolidAngle(p, xn, yn, zp);
    d = min(d, udTriangle(p, yn, xp, zp)); w += triangleSolidAngle(p, yn, xp, zp);
    d = min(d, udTriangle(p, yp, xp, zn)); w += triangleSolidAngle(p, yp, xp, zn);
    d = min(d, udTriangle(p, xn, yp, zn)); w += triangleSolidAngle(p, xn, yp, zn);
    d = min(d, udTriangle(p, yn, xn, zn)); w += triangleSolidAngle(p, yn, xn, zn);
    d = min(d, udTriangle(p, xp, yn, zn)); w += triangleSolidAngle(p, xp, yn, zn);

    float s = (w / (4.0 * PI) >= 0.5) ? -1.0 : 1.0;
    return s * d;
}

// Smooth maximum for clean slightly-beveled split-shell cutaway edges (avoids C0 trilinear corner collapse).
float smaxCut(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / max(k, 1e-5);
    return max(a, b) + h * h * k * 0.25;
}

// A driven linear slide carries the winding-number reference under a
// pivoting light sheet. Use continuous travel and ease at each reversal.
float sweep() { return sin(iTime*1.14-0.85); }
vec3 carriage() { return OCTA_POS+vec3(0.204*sweep(),0.0,0.0); }
vec3 torusLocal(vec3 p) { return p-TORUS_POS; }

// Exact analytic field of the two baked subjects (torus + hollow seed capsule).
vec2 analyticSubjects(vec3 p) {
    vec3 pt = torusLocal(p);
    float dt = sdTorus(pt, TORUS_RAD);

    vec3 pc = p - CAPSULE_POS;
    pc.xz = rot2(0.38) * pc.xz;
    float dc = sdHollowCapsuleExact(pc, CAPSULE_HALF_H, CAPSULE_MID_R, CAPSULE_CUT_Y, WALL_THICKNESS);
    if (CUTAWAY > 0.01) {
        // Subtract a front inspection window centered on +Z, stopping smoothly above the intact rounded base pole.
        float angle = mix(0.02, 1.12, clamp(CUTAWAY, 0.0, 1.0));
        float wedge = abs(pc.x) * cos(angle) - pc.z * sin(angle);
        float cutFloor = -0.34 - pc.y;
        float cutRegion = smaxCut(wedge, cutFloor, 0.028);
        dc = smaxCut(dc, -cutRegion, 0.014);
    }
    return (dt < dc) ? vec2(dt, MAT_TORUS) : vec2(dc, MAT_CAPSULE);
}

// Isotropic grid dimensions proportional to [VOL_MIN, VOL_MAX] so X, Y, and Z share the same voxel spacing h.
vec3 volumeGridDims() {
    vec3 bSpan = VOL_MAX - VOL_MIN;
    float minSpan = min(bSpan.x, min(bSpan.y, bSpan.z));
    float baseN = max(floor(GRID_RES + 0.5), 8.0);
    return max(floor(baseN * (bSpan / minSpan) + 0.5), vec3(8.0));
}

// Discrete isotropic trilinearly sampled 3D SDF volume matching a baked float grid over [VOL_MIN, VOL_MAX].
float sampledSubjectsField(vec3 p) {
    vec3 clamped = clamp(p, VOL_MIN, VOL_MAX);
    float outDist = length(p - clamped);
    vec3 dims = volumeGridDims();
    vec3 vc = sdfAtlasWorldToVoxel(clamped, VOL_MIN, VOL_MAX, dims);
    vec3 i0 = floor(vc);
    vec3 i1 = min(i0 + 1.0, dims - 1.0);
    vec3 f = vc - i0;
    vec3 invSpan = 1.0 / max(dims - 1.0, vec3(1.0));
    vec3 bSpan = VOL_MAX - VOL_MIN;

    float c000 = analyticSubjects(VOL_MIN + vec3(i0.x, i0.y, i0.z) * invSpan * bSpan).x;
    float c100 = analyticSubjects(VOL_MIN + vec3(i1.x, i0.y, i0.z) * invSpan * bSpan).x;
    float c010 = analyticSubjects(VOL_MIN + vec3(i0.x, i1.y, i0.z) * invSpan * bSpan).x;
    float c110 = analyticSubjects(VOL_MIN + vec3(i1.x, i1.y, i0.z) * invSpan * bSpan).x;
    float c001 = analyticSubjects(VOL_MIN + vec3(i0.x, i0.y, i1.z) * invSpan * bSpan).x;
    float c101 = analyticSubjects(VOL_MIN + vec3(i1.x, i0.y, i1.z) * invSpan * bSpan).x;
    float c011 = analyticSubjects(VOL_MIN + vec3(i0.x, i1.y, i1.z) * invSpan * bSpan).x;
    float c111 = analyticSubjects(VOL_MIN + vec3(i1.x, i1.y, i1.z) * invSpan * bSpan).x;

    float dBox = mix(
        mix(mix(c000, c100, f.x), mix(c010, c110, f.x), f.y),
        mix(mix(c001, c101, f.x), mix(c011, c111, f.x), f.y),
        f.z
    );
    return (outDist > 0.0) ? length(vec2(outDist, max(dBox, 0.0))) : dBox;
}

float voxelSpacing() {
    vec3 bSpan = VOL_MAX - VOL_MIN;
    vec3 spacing = bSpan / max(volumeGridDims() - 1.0, vec3(1.0));
    return max(spacing.x, max(spacing.y, spacing.z));
}

const float MAT_STEEL=6.0;
const float MAT_SCREW=7.0;
const float MAT_CARRIER=8.0;

float annulus(vec2 q,vec2 b,float bevel) {
    vec2 v=abs(q)-b+bevel;
    return length(max(v,0.0))+min(max(v.x,v.y),0.0)-bevel;
}

vec3 bridgeLocal(vec3 p) {
    vec3 q=p-TORUS_POS;
    q.xz=rot2(0.73)*q.xz;
    q.x=abs(q.x)-TORUS_RAD.x;
    return q;
}

// Split saddles with half-round clearance, eased lips and recessed sockets.
vec2 bridge(vec3 q) {
    float block=sdRoundBox(q-vec3(0.0,0.0135,0.0),vec3(0.285,0.1615,0.079),0.014);
    float hole=length(q.xy)-0.148;
    float d=smaxCut(block,-hole,0.009);
    d=smaxCut(d,0.003-abs(q.y),0.004);
    vec3 screw=vec3(abs(q.x)-0.218,q.y-0.179,q.z);
    d=smaxCut(d,min(0.053-length(screw.xz),screw.y+0.029),0.005);
    float cap=sdCylinder(screw,0.026,0.042)-0.004;
    vec2 h=abs(screw.xz);
    float hex=max(h.x,dot(h,vec2(0.5,0.8660254)))-0.021;
    cap=smaxCut(cap,-max(hex,0.005-screw.y),0.003);
    cap=min(cap,sdCylinder(screw+vec3(0.0,0.16,0.0),0.149,0.028));
    return cap<d ? vec2(cap,MAT_SCREW) : vec2(d,MAT_STEEL);
}

vec2 mapStage(vec3 p) {
    vec2 res=vec2(p.y+0.24,MAT_FLOOR);
    float bed=sdRoundBox(p-vec3(0.0,-0.10,0.0),vec3(3.5,0.14,3.4),0.022);
    if (bed<res.x) res=vec2(bed,MAT_PLINTH);
    vec2 jaw=bridge(bridgeLocal(p));
    if(jaw.x<res.x) res=jaw;
    // A counterbored seat follows the spherical underside of the cutaway.
    vec3 c=p-CAPSULE_POS;
    float r=length(c.xz);
    float socket=annulus(vec2(r-0.255,p.y-0.093),vec2(0.105,0.053),0.009);
    socket=smaxCut(socket,0.395-length(c+vec3(0.0,CAPSULE_HALF_H,0.0)),0.005);
    socket=smaxCut(socket,0.005-abs(p.y-0.082),0.002);
    socket=min(socket,annulus(vec2(r-0.299,p.y-0.070),vec2(0.035,0.03),0.004));
    if(socket<res.x) res=vec2(socket,MAT_STEEL);
    vec3 q=p-carriage();
    float rail=sdRoundBox(p-vec3(0.0,0.059,OCTA_POS.z),vec3(0.512,0.019,0.077),0.007);
    rail=min(rail,sdRoundBox(p-vec3(0.0,0.082,OCTA_POS.z),vec3(0.418,0.014,0.045),0.004));
    vec3 bolt=vec3(abs(p.x)-0.47,p.y-0.083,p.z-OCTA_POS.z);
    float fastener=sdCylinder(bolt,0.008,0.027)-0.003;
    rail=min(rail,max(fastener,min(0.004-abs(bolt.x+0.44*bolt.z),bolt.y+0.001)));
    float slide=sdRoundBox(vec3(q.x,p.y-0.111,q.z),vec3(0.135,0.029,0.098),0.008);
    slide=smaxCut(slide,min(0.003-abs(p.y-0.102),abs(q.z)-0.074),0.003);
    slide=min(slide,sdCylinder(vec3(q.x,p.y-0.142,q.z),0.018,0.076)-0.005);
    if(min(rail,slide)<res.x) res=vec2(min(rail,slide),MAT_CARRIER);
    q.xz=rot2(0.32)*q.xz;
    float octa=sdOctahedronMesh(q,OCTA_RAD);
    if(octa<res.x) res=vec2(octa,MAT_OCTA);
    return res;
}

vec2 map(vec3 p) {
    vec2 res = mapStage(p);
    float dVol = sampledSubjectsField(p);
    if (dVol < res.x) {
        float id = (p.x < 0.0) ? MAT_TORUS : MAT_CAPSULE;
        res = vec2(dVol, id);
    }
    return res;
}

vec2 mapAnalytic(vec3 p) {
    vec2 res = mapStage(p);
    vec2 subj = analyticSubjects(p);
    if (subj.x < res.x) res = subj;
    return res;
}

vec3 traceAnalytic(vec3 ro, vec3 rd, float tmin, float tmax) {
    float t = tmin;
    for (int i = ZERO; i < 160; i++) {
        vec2 h = mapAnalytic(ro + rd * t);
        if (abs(h.x) < max(0.0002 * t, 1e-5)) return vec3(t, h.y, float(i));
        t += h.x;
        if (t > tmax) break;
    }
    return vec3(-1.0, -1.0, 160.0);
}

// Naive forward unrefined sampled-SDF stepper: no narrow-band sub-voxel cap and no zero-crossing bisection.
vec3 raymarchNaiveSampled(vec3 ro, vec3 rd, float tmin, float tmax, float voxelSize) {
    float t = tmin;
    for (int i = ZERO; i < RAYMARCH_MAX_STEPS; i++) {
        vec2 h = map(ro + rd * t);
        float hitEps = max(0.0002 * t, 1e-5);
        if (h.x <= hitEps) return vec3(t, h.y, float(i));
        bool inVol = (h.y == MAT_TORUS || h.y == MAT_CAPSULE);
        float minStep = inVol ? max(0.60 * voxelSize, hitEps) : hitEps;
        t += max(h.x, minStep);
        if (t > tmax) break;
    }
    return vec3(-1.0, -1.0, float(RAYMARCH_MAX_STEPS));
}

// Clearance-to-travel soft shadow immune to slight Lipschitz > 1 gradients in trilinearly sampled 3D SDFs.
float sampledSoftShadow(vec3 ro, vec3 rd, float tmin, float tmax, float k) {
    float res = 1.0;
    float t = tmin;
    for (int i = ZERO; i < 64; i++) {
        float d = map(ro + rd * t).x;
        if (d < 0.0002) return 0.0;
        res = min(res, k * d / t);
        t += clamp(d * 0.8, 0.008, 0.4);
        if (res < 0.005 || t > tmax) break;
    }
    res = clamp(res, 0.0, 1.0);
    return res * res * (3.0 - 2.0 * res);
}

// Widths in object units. Filter engravings with the projected pixel radius.
float lineAt(float x, float w, float px) {
    return 1.0 - smoothstep(max(0.0,w-px),w+px,abs(x));
}

// Broken circumferential tool paths. Frequencies are in world units.
float toolMarks(vec2 uv,float px) {
    float wander=gradientNoise(uv*vec2(4.0,32.0));
    float u=uv.y+0.0012*wander;
    float coarse=gradientNoise(vec2(uv.x*7.5,u*155.0));
    float fine=gradientNoise(vec2(uv.x*22.0,u*412.0));
    return coarse+0.67*fine*exp(-px*130.0)+0.29*sin(u*790.0)*exp(-px*144.0);
}

// A few finite scratches with randomized lengths and directions per patch.
float scoring(vec2 p,float px) {
    float wear=0.0;
    for(int i=0;i<3;i++){
        p=rot2(1.132)*p+0.371;
        vec2 tile=floor(p*3.2);
        vec2 h=hash22(tile);
        vec2 q=(fract(p*3.2)-0.5)/3.2;
        q.y-=(h.x-0.5)*0.20;
        q.y+=q.x*(h.y-0.5)*0.3;
        wear+=lineAt(q.y,0.00045,px)*(1.0-smoothstep(0.0,0.05+0.10*h.y,abs(q.x)));
    }
    return wear;
}

void material(float id,vec3 p,float px,inout vec3 n,out vec3 albedo,out float rough,out float metal) {
    vec3 steel=vec3(0.39,0.465,0.54);
    float brush=0.0;
    vec3 slope=vec3(0.0,1.0,0.0);
    rough=0.29;
    metal=0.94;
    if(id==MAT_PLINTH || id==MAT_FLOOR){
        vec2 q=rot2(-0.32)*p.xz;
        float patina=gradientNoise(q*4.0)+0.54*gradientNoise(q*15.0)+0.28*gradientNoise(q*61.0);
        float grid=filteredGrid(p.xz/(voxelSpacing()*5.0),vec2(px*1.4/(voxelSpacing()*5.0)),86.0);
        float scratch=scoring(q*0.56,px*0.56);
        albedo=srgbToLinear(vec3(0.131,0.181,0.184))*(1.0+0.34*patina+0.26*grid+0.85*scratch);
        rough=0.62+0.10*patina-0.12*scratch;
        metal=0.24;
        brush=0.33*toolMarks(q,px);
        slope=vec3(0.3,0.0,0.95);
    } else if(id==MAT_TORUS){
        vec3 q=torusLocal(p);
        float r=length(q.xz);
        float a=atan(q.z,q.x);
        float b=atan(q.y,r-TORUS_RAD.x);
        vec2 uv=vec2(a*0.4,b*0.145);
        brush=toolMarks(uv,px);
        slope=vec3(-sin(b)*cos(a),cos(b),-sin(b)*sin(a));
        float wear=scoring(uv,px);
        float seam=lineAt(abs(b-1.571)-0.375,0.022,px/0.145);
        float oxide=gradientNoise(q.xz*9.0+q.y*3.0);
        albedo=steel*(1.0-0.63*seam+0.14*oxide+0.34*wear);
        rough=0.25+0.04*oxide+0.14*seam+0.13*wear;
    } else if(id==MAT_CAPSULE){
        vec3 q=p-CAPSULE_POS;
        float r=length(q.xz);
        float a=atan(q.x,q.z+1e-7);
        float b=atan(min(q.y+CAPSULE_HALF_H,0.0),max(r,1e-6));
        float u=max(q.y,-CAPSULE_HALF_H)+CAPSULE_MID_R*b;
        vec2 uv=vec2(a*0.36,u);
        brush=toolMarks(uv,px);
        slope=vec3(-sin(b)*sin(a),cos(b),-sin(b)*cos(a));
        float oxide=gradientNoise(uv*5.5)+0.5*gradientNoise(uv*23.0);
        float inside=1.0-smoothstep(0.353,0.367,length(vec2(r,min(q.y+CAPSULE_HALF_H,0.0))));
        float turned=lineAt(abs(u-0.114)-0.011,0.002,px)+lineAt(u+0.203,0.003,px);
        float wear=scoring(uv,px);
        albedo=mix(vec3(0.97,0.41,0.065),vec3(0.92,0.41,0.088),inside);
        albedo*=1.0+vec3(0.13,0.20,0.21)*oxide-0.63*turned+0.37*wear;
        rough=0.235+0.052*oxide+0.065*inside+0.14*wear;
        q.xz=rot2(0.38)*q.xz;
        float w=mix(0.02,1.12,clamp(CUTAWAY,0.0,1.0));
        float cut=smaxCut(abs(q.x)*cos(w)-q.z*sin(w),-0.34-q.y,0.028);
        if(CUTAWAY>0.01 && abs(cut)<0.009){
            brush=toolMarks(vec2(q.y,r),px);
            albedo=vec3(1.0,0.69,0.27);
            rough=0.36;
        }
    } else if(id==MAT_OCTA){
        vec3 q=p-carriage();
        q.xz=rot2(0.32)*q.xz;
        brush=0.33*toolMarks(vec2(q.z,q.y+0.25*q.x),px);
        albedo=vec3(0.35,0.63,0.74);
        rough=0.15;
    } else {
        vec3 q=bridgeLocal(p);
        float r=length(p.xz-CAPSULE_POS.xz);
        if(id==MAT_CARRIER) q=p.y>0.096 ? p-carriage() : p-OCTA_POS;
        brush=toolMarks(vec2(q.x,q.z+0.78*q.y),px);
        if(id==MAT_STEEL && r<0.4) brush=toolMarks(vec2(p.x,r+p.y),px);
        slope=vec3(0.0,0.7,1.0);
        float edge=1.0-smoothstep(0.77,0.99,max(abs(n.y),abs(n.z)));
        albedo=mix(vec3(0.107,0.128,0.139),steel,0.29*edge);
        if(id==MAT_SCREW) albedo=steel*0.76;
        if(id==MAT_CARRIER){
            float etched=filteredGrid(vec2(p.x*50.0,0.4),vec2(px*45.0),12.0);
            float major=filteredGrid(vec2(p.x*10.0,0.4),vec2(px*10.0),36.0);
            float scale=etched*lineAt(p.z-OCTA_POS.z-0.066,0.006,px)
                       +major*lineAt(p.z-OCTA_POS.z-0.060,0.012,px);
            albedo=p.y<0.080 ? vec3(0.026,0.039,0.047)+0.32*scale : steel*0.71;
            if(p.y>0.096 && q.z>0.062) {
                float indexLine=lineAt(q.x,0.004,px);
                albedo=mix(albedo,vec3(0.44,0.025,0.003),indexLine);
            }
            if(p.y>0.149) albedo=vec3(0.43,0.215,0.045);
        }
        rough=0.355-0.09*edge;
    }
    rough=clamp(rough+0.083*brush,0.12,0.8);
    albedo*=max(0.16,1.0+0.33*brush);
    n=normalize(n+0.060*brush*slope);
}

// Directional strip lights with flags between them and a cool wall return.
vec3 studio(vec3 r,float rough){
    float b=rough*rough*1.02+0.018;
    vec3 light=mix(vec3(0.16,0.179,0.19),vec3(0.18,0.22,0.26),smoothstep(-0.24,0.66,r.y));
    float box=lineAt(r.x+0.55,0.18,b)*smoothstep(0.04,0.47,r.y);
    float edge=lineAt(r.z+0.66,0.087,b)*smoothstep(-0.26,0.07,r.y);
    float strip=lineAt(r.x-0.79,0.17,b)*smoothstep(-0.3,0.08,r.y);
    float low=lineAt(r.z-0.84,0.09,b)*smoothstep(-0.32,-0.04,r.y);
    float bounce=lineAt(r.x+0.61,0.15,b)*smoothstep(-0.98,-0.55,r.y)*(1.0-smoothstep(-0.53,-0.15,r.y));
    return light+bounce*vec3(2.5,2.55,2.6)+box*vec3(4.1,4.2,4.35)+edge*vec3(5.6,7.0,8.3)+strip*vec3(6.6,5.3,4.2)+low*vec3(2.7,2.33,1.9);
}

// Cone visibility in the reflected direction. Use the analytic pair and
// saddle envelope as cheap secondary blockers, leaving primary hits sampled.
vec3 reflectedRoom(vec3 p,vec3 n,vec3 dir,float rough) {
    float t=0.022;
    float vis=1.0;
    vec3 tint=vec3(0.0);
    vec3 wall=vec3(0.0);
    bool brass=false;
    for(int j=0;j<15;j++){
        vec3 q=p+n*0.009+t*dir;
        vec2 h=analyticSubjects(q);
        vec3 b=bridgeLocal(q);
        float clampD=max(sdRoundBox(b-vec3(0.0,0.0135,0.0),vec3(0.285,0.1615,0.079),0.014),0.148-length(b.xy));
        float d=min(h.x,clampD);
        float cone=smoothstep(-0.08,0.66,d/(t*rough+0.002));
        if(cone<vis){
            vis=cone;
            wall=q-CAPSULE_POS;
            brass=h.x<clampD && h.y==MAT_CAPSULE;
            tint=d==clampD ? vec3(0.04,0.049,0.055) : (h.y==MAT_TORUS ? vec3(0.32,0.35,0.39) : vec3(0.36,0.124,0.029));
        }
        t+=max(d,0.008);
        if(t>1.25 || vis<0.01 || q.y<0.04) break;
    }
    // A second, rougher reflection off the spun wall. The normal follows
    // the straight barrel into the hemispherical base. Either side reflects
    // about the same tangent plane.
    if(brass){
        wall.y=min(wall.y+CAPSULE_HALF_H,0.0);
        vec3 wallN=wall/max(length(wall),1e-5);
        vec3 upRay=reflect(dir,wallN);
        float escape=smoothstep(-0.2,0.65,upRay.y);
        tint*=0.50+escape*studio(upRay,0.49)*1.46;
    }
    return mix(tint,studio(dir,rough),vis);
}

vec3 render(vec2 fragCoord) {
    vec2 uv = (2.0 * fragCoord - iResolution.xy) / iResolution.y;
    float az = CAMERA_AZIMUTH + 0.055 * sin(iTime * 0.61 - 0.12);
    float el = clamp(CAMERA_ELEV, 0.10, 1.35);
    float dist = 3.11;
    vec3 ta = vec3(-0.073, 0.275, 0.014);
    vec3 ro = ta + dist * vec3(cos(el) * sin(az), sin(el), cos(el) * cos(az));
    mat3 cam = cameraMatrix(ro, ta, 0.0);
    vec3 rd = cameraRay(cam, uv, FOCAL);

    vec3 sunDir = normalize(vec3(cos(LIGHT_ANGLE) * 0.82, 0.76, sin(LIGHT_ANGLE) * 0.82));
    vec3 sunCol = vec3(3.2, 3.1, 2.95);
    vec3 skyFill = vec3(0.32, 0.48, 0.66);
    vec3 groundFill = vec3(0.09, 0.085, 0.08);
    float h = voxelSpacing();

#if DEBUG_MODE == 1
    // Vertical cross-section at z = 0 showing baked sampled SDF contours with analytic zero-set overlay.
    vec3 sp = vec3(uv.x * 0.79, uv.y * 0.79 + 0.58, 0.0);
    float dS = sampledSubjectsField(sp);
    float dA = analyticSubjects(sp).x;
    vec3 c = debugDistance(dS);
    float analyticContour = 1.0 - smoothstep(0.0, 0.008, abs(dA));
    c = mix(c, vec3(0.05, 0.95, 0.55), 0.75 * analyticContour);
    return c;
#endif

    vec3 sky = mix(srgbToLinear(vec3(0.048, 0.082, 0.104)), srgbToLinear(vec3(0.09, 0.16, 0.20)), saturate(0.5 + 0.8 * rd.y));
    vec3 hit = (STEP_MODE >= 0.5)
        ? raymarchRefined(ro, rd, 0.05, 18.0, 0.75, h, 8)
        : raymarchNaiveSampled(ro, rd, 0.05, 18.0, h);

#if DEBUG_MODE == 4
    return debugHeat(hit.z / float(RAYMARCH_MAX_STEPS));
#endif

#if DEBUG_MODE == 3 || DEBUG_MODE == 5
    vec3 hitA = traceAnalytic(ro, rd, 0.05, 18.0);
#endif

#if DEBUG_MODE == 3
    // Analytic vs sampled & sign disagreement diagnostic across the 3D scene and a lower 2D slice band.
    float stripY = 0.22 * iResolution.y;
    if (fragCoord.y < stripY) {
        vec2 suv = vec2((fragCoord.x / iResolution.x - 0.5) * 2.5, (fragCoord.y / stripY) * 1.15 + 0.04);
        vec3 sp3 = vec3(suv.x, suv.y, 0.0);
        float dS3 = sampledSubjectsField(sp3);
        float dA3 = analyticSubjects(sp3).x;
        bool signBad = (dS3 < 0.0) != (dA3 < 0.0);
        vec3 base = (dA3 < 0.0) ? vec3(0.18, 0.45, 0.70) : vec3(0.10, 0.14, 0.17);
        if (signBad) base = vec3(1.0, 0.12, 0.42);
        base = mix(base, vec3(1.0), 1.0 - smoothstep(0.0, 0.008, abs(dA3)));
        float div = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - stripY));
        return mix(base, vec3(0.95), div);
    }
    vec3 col3 = vec3(0.08, 0.10, 0.13);
    if (hitA.x > 0.0 && (hitA.y == MAT_TORUS || hitA.y == MAT_CAPSULE) && (hit.y != hitA.y || hit.x - hitA.x > 1.8 * h)) {
        col3 = vec3(1.0, 0.12, 0.44);
    } else if (hit.x > 0.0) {
        vec3 p3 = ro + rd * hit.x;
        float eps3 = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * hit.x, 0.48 * h) : max(0.0005 * hit.x, 1e-4);
        vec3 n3 = calcNormal(p3, eps3);
        float lit3 = 0.35 + 0.65 * max(dot(n3, sunDir), 0.0);
        if (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) {
            float dErr3 = analyticSubjects(p3).x;
            float signFlip = (abs(dErr3) > 0.35 * h) ? 1.0 : 0.0;
            vec3 errTint = (dErr3 >= 0.0)
                ? mix(vec3(0.16, 0.72, 0.66), vec3(1.0, 0.66, 0.14), saturate(dErr3 / max(0.6 * h, 1e-4)))
                : mix(vec3(0.16, 0.72, 0.66), vec3(0.24, 0.48, 1.0), saturate(-dErr3 / max(0.6 * h, 1e-4)));
            col3 = mix(errTint * lit3, vec3(1.0, 0.14, 0.42), 0.7 * signFlip);
        } else {
            vec3 neutral = (hit.y == MAT_PLINTH) ? vec3(0.26, 0.28, 0.31) : (hit.y == MAT_OCTA ? vec3(0.22, 0.38, 0.42) : vec3(0.13, 0.15, 0.18));
            col3 = neutral * lit3;
        }
    }
    float divTop = 1.0 - smoothstep(0.5, 1.8, abs(fragCoord.y - stripY));
    return mix(col3, vec3(0.95), divTop);
#endif

#if DEBUG_MODE == 5
    // Legible dark-slate shaded base; R = world-space surface error, G = missed wall / punch-through, B = sub-voxel wall warning.
    bool missedWall = (hitA.x > 0.0 && (hitA.y == MAT_TORUS || hitA.y == MAT_CAPSULE))
                   && (hit.y != hitA.y || hit.x - hitA.x > 1.8 * h);
    if (missedWall) return vec3(0.06, 0.96, 0.26);
    if (hit.x < 0.0) return vec3(0.08, 0.10, 0.14);
    vec3 p5 = ro + rd * hit.x;
    float eps5 = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * hit.x, 0.48 * h) : max(0.0005 * hit.x, 1e-4);
    vec3 n5 = calcNormal(p5, eps5);
    float lit5 = 0.30 + 0.70 * max(dot(n5, sunDir), 0.0);
    if (hit.y != MAT_TORUS && hit.y != MAT_CAPSULE) {
        vec3 stageCol = (hit.y == MAT_PLINTH) ? vec3(0.22, 0.24, 0.27) : vec3(0.12, 0.14, 0.17);
        return stageCol * lit5;
    }
    float worldErr = abs(analyticSubjects(p5).x);
    // Fixed world-space error scale (0.015 units) for comparison across resolutions.
    float errNorm = saturate(worldErr / 0.015);
    float thinWarn = (hit.y == MAT_CAPSULE) ? (1.0 - smoothstep(0.6, 1.5, WALL_THICKNESS / max(h, 1e-4))) : 0.0;
    vec3 base5 = vec3(0.16, 0.18, 0.22) * lit5;
    return clamp(base5 + vec3(0.85 * errNorm, 0.12 * errNorm, 0.78 * thinWarn), 0.0, 1.0);
#endif

    if (hit.x < 0.0) return sky;

    float t = hit.x;
    vec3 p = ro + rd * t;
    float normEps = (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) ? max(0.0015 * t, 0.48 * h) : max(0.0005 * t, 1e-4);
    vec3 n = calcNormal(p, normEps);
    // Average opposite grid slopes over one cell for specular shading.
    // Keep diagnostics on the unfiltered tetrahedral normal.
#if DEBUG_MODE == 0 || DEBUG_MODE == 6
    if (hit.y == MAT_TORUS || hit.y == MAT_CAPSULE) {
        vec3 e=vec3(min(h,max(0.001,0.32*WALL_THICKNESS)),0.0,0.0);
        vec3 g=vec3(sampledSubjectsField(p+e.xyy)-sampledSubjectsField(p-e.xyy),
                    sampledSubjectsField(p+e.yxy)-sampledSubjectsField(p-e.yxy),
                    sampledSubjectsField(p+e.yyx)-sampledSubjectsField(p-e.yyx));
        if (dot(g,g)>1e-10) n=normalize(g);
    }
#endif
    vec3 v = -rd;

    vec3 albedo;
    float rough, metal;
    float px=t * 2.0 / (iResolution.y * FOCAL);
    vec3 geo=n;
    material(hit.y, p, px, n, albedo, rough, metal);

#if DEBUG_MODE == 2
    return debugNormal(geo);
#endif

    float sha = sampledSoftShadow(p + geo * 0.002, sunDir, 0.006, 4.0, 3.8);
    float ao = calcAO(p, geo, 0.25);
    vec3 refl = reflect(rd, n);
    vec3 f0 = mix(vec3(0.04), albedo, metal);

    vec3 key = shadePBR(n, v, sunDir, albedo, rough, metal) * sunCol * sha;
    vec3 fill = albedo * (1.0 - metal) * hemisphereLight(n, skyFill, groundFill) * ao;
    vec3 room=hit.y>=MAT_TORUS ? reflectedRoom(p,geo,refl,rough) : studio(refl,rough);
    vec3 spec = envBRDFApprox(f0, max(dot(n, v), 0.0), rough)
              * room * ao;
    vec3 bounce=vec3(0.0);
    // Approximate blocked sky solid angle near the machined contact rings.
    float rt=length(p.xz-TORUS_POS.xz);
    float rc=length(p.xz-CAPSULE_POS.xz);
    float gap=min(abs(rt-0.40)-0.069,rc-0.34);
    if(hit.y==MAT_PLINTH || hit.y==MAT_FLOOR){
        float shade=mix(0.04,1.0,smoothstep(-0.06,0.15,gap));
        shade*=0.2+0.8*smoothstep(0.075,0.16,abs(p.z-OCTA_POS.z)+max(0.0,abs(p.x)-0.51));
        spec*=0.018*shade;
        fill*=shade;
        key=albedo*max(0.0,dot(geo,sunDir))*sha*shade*1.24;
        vec2 jaw=abs(bridgeLocal(p).xz)-vec2(0.285,0.079);
        float foot=length(max(jaw,vec2(0.0)));
        fill*=0.28+0.72*smoothstep(0.0,0.07,foot);
        spec*=0.12+0.88*smoothstep(0.0,0.07,foot);
    } else {
        float horizon=smoothstep(-0.43,0.13,refl.y);
        spec*=mix(0.42,1.0,horizon)*(0.52+0.48*smoothstep(0.035,0.165,p.y));
        if(hit.y==MAT_CAPSULE){
            vec3 q=p-CAPSULE_POS;
            float inside=1.0-smoothstep(0.34,0.365,length(vec2(rc,min(q.y+CAPSULE_HALF_H,0.0))));
            float lamp=smoothstep(0.39,0.97,dot(geo,normalize(vec3(-0.5,0.77,0.36))));
            float depth=inside*(1.0-smoothstep(0.11,0.93,p.y));
            spec*=1.0-0.76*depth;
            bounce+=albedo*vec3(0.55,0.32,0.09)*lamp*inside;
            float cutLight=smoothstep(-0.6,0.65,geo.y+0.45*geo.x);
            bounce+=albedo*cutLight*vec3(0.24,0.11,0.038)*depth*(0.2+0.8*max(geo.y,0.0));
        }
    }

#if DEBUG_MODE == 6
    return vec3(luminance(key), luminance(fill + bounce), luminance(spec));
#endif

    vec3 col = key + fill + spec + bounce;
    // Fan of structured light centered on the translating reference.
    float dx=p.x-OCTA_POS.x-(0.204+1.22*(OCTA_POS.z-p.z))*sweep();
    float sheet=lineAt(dx,0.0018,px)+0.083*exp(-130.0*abs(dx));
    sheet*=smoothstep(-0.71,-0.55,p.z)*(1.0-smoothstep(0.57,0.66,p.z));
    col+=vec3(0.024,1.05,1.43)*sheet*(0.3+0.7*ao);
    return mix(col, sky, max(smoothstep(3.8,8.0,t),distanceFog(t, 0.003))) * (1.0-0.14*saturate(dot(uv,uv)*0.45));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec3 acc = vec3(0.0);
    for (int i = 0; i < AA; i++) {
        vec3 c = render(fragCoord + (AA > 1 ? aaOffset(i) : vec2(0.0)));
#if DEBUG_MODE == 0
        c = tonemapAgX(c * EXPOSURE);
#endif
        acc += c;
    }
    vec3 col = acc / float(AA);
#if DEBUG_MODE == 0
    col = linearToSrgb(col) + ditherTPDF(fragCoord, iFrame);
#endif
    fragColor = vec4(col, 1.0);
}
