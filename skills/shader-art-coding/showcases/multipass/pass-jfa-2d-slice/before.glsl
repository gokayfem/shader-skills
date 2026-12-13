// @render time=0.85
#define REFINE 0
// Shared exact 2D slice geometry for the 2D Jump Flooding Algorithm (JFA) slice experiment.
// Evaluates exact 2D Euclidean cross-sections of the closed torus (2D annulus slice at z = SLICE_Z) and
// the hollow thin-walled seed capsule (2D U-shaped meridian shell), so 2D JFA nearest-seed propagation
// error is measured directly against true 2D Euclidean distance with zero off-plane 3D bias.

#define SLICE_Z (0.06+0.059*cos(2.094395102*iTime+.37))           // Z cross-section offset in world units (-0.12..0.12)

// Library code below is bundled from shader-skills (MIT): https://github.com/gokayfem/shader-skills
// ---- shader-skills library: common ----
const float PI  = 3.14159265358979;
const float TAU = 6.28318530717959;

// ---- shader-skills library: sdf2d ----
// Signed world-space distance from a converged 2D JFA texel (xy = nearest seed pixel center, z > 0.5 valid, w = sign where < 0 is inside). Returns 1e6 when no valid seed has reached this pixel.
float jfaDistance2D(vec2 pixelCenter, vec4 jfaSample, float pixelWorldSize) {
    if (jfaSample.z <= 0.5) return 1e6;
    float s = (jfaSample.w < 0.0) ? -1.0 : 1.0;
    return s * length(pixelCenter - jfaSample.xy) * max(pixelWorldSize, 0.0);
}

// ---- shader-skills library: debug ----
// Distance field as contour bands: warm outside, cool inside, white zero line. Bands are 0.1 units apart.
vec3 debugDistance(float d) {
    vec3 col = (d > 0.0) ? vec3(0.9, 0.6, 0.3) : vec3(0.4, 0.7, 0.85);
    col *= 1.0 - exp(-4.0 * abs(d));
    col *= 0.8 + 0.2 * cos(TAU * d / 0.1);
    return mix(col, vec3(1.0), 1.0 - smoothstep(0.0, 0.01, abs(d)));
}
// Heat ramp for a value in [0,1]: black, blue, magenta, orange, yellow, white.
vec3 debugHeat(float t) {
    t = clamp(t, 0.0, 1.0);
    return clamp(vec3(1.5 * t, 1.6 * t * t * t - 0.1, 0.9 * sin(PI * t) + 0.2 * t * t), 0.0, 1.0);
}

// ---- shader ----
const float WALL_THICKNESS = 0.068;  // hollow capsule wall thickness in world units
const float CUTAWAY = 0.0;           // 0 symmetric U-shell | >0 clips upper right lip to test corners

// Square isotropic 2D domain so pixel spacing dx == dy == SLICE_SPAN / 256.
const vec2  SLICE_ORIGIN = vec2(-1.35, -0.75);
const float SLICE_SPAN = 2.70;

const vec2  TORUS_CENTER_2D = vec2(-0.62, 0.56);
const vec2  TORUS_RAD_2D = vec2(0.40, 0.145);
const vec2  CAPSULE_CENTER_2D = vec2(0.58, 0.62);
const float CAPSULE_HALF_H = 0.22;
const float CAPSULE_MID_R = 0.36;
const float CAPSULE_CUT_Y = 0.18;

// Exact 2D Euclidean SDF of the hollow seed-capsule cross-section in the slice plane z = zPos.
float sdHollowCapsuleSlice2D(vec2 p, float zPos, float halfH, float midR, float cutY, float wallThick) {
    float az = abs(zPos);
    float rEff = sqrt(max(midR * midR - az * az, 0.0004));
    vec2 q = vec2(abs(p.x), p.y);
    float dRim = length(q - vec2(rEff, cutY));
    float dSide = abs(q.x - rEff);
    float dBot = abs(length(vec2(q.x, q.y + halfH)) - rEff);
    float dCenter = (q.y >= cutY) ? dRim : ((q.y >= -halfH) ? dSide : dBot);
    return dCenter - 0.5 * wallThick;
}

// Exact 2D Euclidean SDF of the torus (in the XY plane) + hollow seed capsule cross-section at z = zPos.
float exactSlice2D(vec2 xy, float zPos) {
    float tubeR = sqrt(max(TORUS_RAD_2D.y * TORUS_RAD_2D.y - zPos * zPos, 0.0004));
    float dt = abs(length(xy - TORUS_CENTER_2D) - TORUS_RAD_2D.x) - tubeR;

    vec2 pc = xy - CAPSULE_CENTER_2D;
    float dc = sdHollowCapsuleSlice2D(pc, zPos, CAPSULE_HALF_H, CAPSULE_MID_R, CAPSULE_CUT_Y, WALL_THICKNESS);
    if (CUTAWAY > 0.01) {
        float cutX = mix(0.42, 0.05, clamp(CUTAWAY, 0.0, 1.0));
        float cutBox = max(pc.x - cutX, pc.y - 0.05);
        dc = max(dc, cutBox);
    }
    return min(dt, dc);
}

vec2 slicePixelToWorld(vec2 pixelCenter, vec2 texSize) {
    return SLICE_ORIGIN + (pixelCenter / max(texSize, vec2(1.0))) * SLICE_SPAN;
}
// Review approximation: search the virtual raster around a closest point,
// not a replay of the 10 feedback draws. No texture inputs.
const float gridStep=2.70/256.0;
float field(vec2 p){return exactSlice2D(p,SLICE_Z);}
vec2 slope(vec2 p){
    vec2 e=vec2(.0002,0.);
    vec2 g=vec2(field(p+e.xy)-field(p-e.xy),field(p+e.yx)-field(p-e.yx));
    return g/max(length(g),1e-8);
}
float estimate(vec2 p){
    vec2 pixel=(p-SLICE_ORIGIN)/gridStep;
    float d=field(p);
    vec2 base=floor(pixel-d*slope(p)/gridStep)+.5;
    vec2 best=base;
    float cost=1e9;
    for(int x=-2;x<=2;x++)for(int y=-2;y<=2;y++){
        vec2 id=base+vec2(x,y);
        vec2 q=SLICE_ORIGIN+gridStep*id;
        float f=field(q);
#if REFINE
        if(abs(f)>gridStep)continue;
        id-=f*slope(q)/gridStep;
#else
        vec2 e=vec2(gridStep,0.);
        bool s=f<0.;
        if((field(q+e.xy)<0.)==s && (field(q-e.xy)<0.)==s &&
           (field(q+e.yx)<0.)==s && (field(q-e.yx)<0.)==s)continue;
#endif
        float r=dot(id-pixel,id-pixel);
        if(r<cost){best=id;cost=r;}
    }
    return jfaDistance2D(pixel,vec4(best,1.,d<0.?-1.:1.),gridStep);
}
void mainImage(out vec4 fragColor,in vec2 fragCoord){
    vec2 p=(fragCoord-.5*iResolution.xy)*1.60/iResolution.y+vec2(0.,.46);
    vec2 q=SLICE_ORIGIN+(floor((p-SLICE_ORIGIN)/gridStep)+.5)*gridStep;
    float a=estimate(q), b=field(q);
    vec3 c=debugDistance(p.x<0.?a:b);
    float y=fragCoord.y-.14*iResolution.y;
    if(y<0.) c=debugHeat(abs(a-b)/(2.5*gridStep));
    float edge=min(abs(y),y>0.?abs(fragCoord.x-.5*iResolution.x):100.);
    c=mix(c,vec3(.95),1.-smoothstep(.1,1.6,edge));
    if(abs(p.x)>1.35)c=vec3(.08,.10,.12);
    fragColor=vec4(c,1.);
}
