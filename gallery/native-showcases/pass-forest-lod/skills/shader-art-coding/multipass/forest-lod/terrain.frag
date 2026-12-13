// Upland slope terrain fragment shader sharing sun, sky, and aerial perspective with the forest.
in vec3 vWorldPos;

uniform vec3 uCamPos;

layout(location = 0) out vec4 outHdrCov;
layout(location = 1) out vec4 outNormalDepth;
layout(location = 2) out vec4 outPrevWorldRep;
layout(location = 3) out vec4 outMeta;

// Six permanent clearings / anchors in buildForestInstances, mirrored as in the camera.
// Approximate the projected crowns with tapered penumbrae, independent of camera and LOD.
float shadeF(vec2 g,vec2 base,float size){
    vec2 d=(base-g)/size;
    vec2 l=normalize(vec2(.344,.94));
    float t=dot(d,l);
    float w=abs(dot(d,vec2(l.y,-l.x)));
    float a=smoothstep(-.01,.91,t)*(1.-smoothstep(2.3,4.7,t));
    return min(smoothstep(.01,.28,length(d)),1.-a*(1.-smoothstep(.06,.42,w)));
}
void main() {
    vec3 n = terrainNormal(vWorldPos.xz);
    float macroN = valueNoise2(vWorldPos.xz * 0.28) * 0.6 + valueNoise2(vWorldPos.xz * 1.45) * 0.4;
    float microN = valueNoise2(vWorldPos.xz * 5.2) * 0.65 + valueNoise2(vWorldPos.xz * 17.5) * 0.35;
    float slope = 1.0 - clamp(n.y, 0.0, 1.0);
    // Upland heather, moss, grass tufts, and slate-rock outcrops on steeper slopes
    vec3 turf    = vec3(0.036, 0.072, 0.020);
    vec3 heather = vec3(0.092, 0.056, 0.026);
    vec3 peat    = vec3(0.032, 0.026, 0.018);
    vec3 slate   = vec3(0.078, 0.075, 0.072);
    vec3 albedo = mix(turf, heather, smoothstep(0.32, 0.72, macroN));
    albedo = mix(albedo, peat, smoothstep(0.55, 0.88, microN) * 0.48);
    albedo *= 0.68 + 0.62 * microN;
    albedo = mix(albedo, slate * (0.75 + 0.5 * microN), smoothstep(0.07, 0.22, slope));

    // Subtle micro-normal relief for grass/peat grain
    float gx = valueNoise2(vWorldPos.xz * 6.0 + vec2(0.15, 0.0)) - valueNoise2(vWorldPos.xz * 6.0 - vec2(0.15, 0.0));
    float gz = valueNoise2(vWorldPos.xz * 6.0 + vec2(0.0, 0.15)) - valueNoise2(vWorldPos.xz * 6.0 - vec2(0.0, 0.15));
    n = normalize(n + vec3(-gx, 0.0, -gz) * 0.22);

    float dist = length(vWorldPos - uCamPos);
    vec2 g=vWorldPos.xz*vec2(-1.,1.);
    float vis=shadeF(g,vec2(-4.9,-10.),6.25)*shadeF(g,vec2(4.6,-10.5),6.45)
            *shadeF(g,vec2(1.4,-12.6),5.6)*shadeF(g,vec2(-.8,1.5),7.45)
            *shadeF(g,vec2(8.5,-4.5),7.2)*shadeF(g,vec2(-8.2,-3.5),6.8);
    float shafts=ridgeNoise(vec2(dot(g,vec2(.94,-.344)),g.y*.13));
    float grass=mix(valueNoise2(g*vec2(39.,13.)+macroN*6.),.5,smoothstep(12.,32.,dist));
    float tuft=ridgeNoise(g*vec2(5.,2.)+grass*.4);
    float sun=vis*vis*smoothstep(.36,.66,shafts+.33*(tuft-.5));
    float nl=max(dot(n,forestSunDir()),0.);
    vec3 direct=vec3(14.,6.5,1.85)*sun*(.12+nl);
    vec3 ambient=vec3(.17,.32,.48)*(.46+.54*vis);
    vec3 lit=albedo*(ambient+direct)*(.32+1.7*tuft*tuft)*(.36+grass);
    vec3 hdr=applyAerialFog(lit,normalize(vWorldPos-uCamPos),dist,forestSunDir());
    outHdrCov = vec4(hdr, 0.0); // tree silhouette mask stays 0 on ground
    outNormalDepth = vec4(n, dist);
    outPrevWorldRep = vec4(vWorldPos, REP_TERRAIN);
    outMeta = vec4(0.0, 0.88, 0.0, 0.0);
}
