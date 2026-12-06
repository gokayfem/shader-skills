// Sky pass: initializes G-buffer background sky radiance and direction for directional reprojection.
in vec2 vUv;

uniform mat4 uInvViewProj;
uniform vec3 uCamPos;

layout(location = 0) out vec4 outHdrCov;
layout(location = 1) out vec4 outNormalDepth;
layout(location = 2) out vec4 outPrevWorldRep;
layout(location = 3) out vec4 outMeta;

void main() {
    vec2 ndc = vUv * 2.0 - 1.0;
    vec4 farW = uInvViewProj * vec4(ndc, 1.0, 1.0);
    vec3 rd = normalize(farW.xyz / farW.w - uCamPos);
    vec3 col = forestSky(rd, forestSunDir(), true);
    outHdrCov = vec4(col, 0.0);
    outNormalDepth = vec4(0.0, 1.0, 0.0, 10000.0);
    outPrevWorldRep = vec4(rd, REP_SKY);
    outMeta = vec4(0.0, 1.0, 0.0, 0.0);
}
