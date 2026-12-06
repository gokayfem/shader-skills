// Motion-compensated luminance shimmer & disocclusion metric pass (SmartImposter tf_far_metric style).
in vec2 vUv;

uniform sampler2D uHdrCovTex;
uniform sampler2D uNormalDepthTex;
uniform sampler2D uPrevWorldRepTex;
uniform sampler2D uPrevMetricTex;

uniform mat4 uPrevViewProj;
uniform vec3 uPrevCamPos;
uniform float uPrevValid;
uniform float uCut;

layout(location = 0) out vec4 outMetric;  // r=displayLum, g=depth, b=repId, a=1.0
layout(location = 1) out vec4 outDiag;    // r=shimmerErr, g=disoccluded, b=mutuallyVisibleTree, a=curLum

void main() {
    vec4 hdrCov = texture(uHdrCovTex, vUv);
    vec4 normDepth = texture(uNormalDepthTex, vUv);
    vec4 prevWRep = texture(uPrevWorldRepTex, vUv);

    float repId = prevWRep.w;
    float curDepth = normDepth.w;
    vec3 disp = linearToSrgb(tonemapAgX(hdrCov.rgb));
    float curLum = luminance(disp);

    float shimmerErr = 0.0;
    float disoccluded = 0.0;
    float mutuallyVisibleTree = 0.0;

    if (uPrevValid > 0.5 && uCut < 0.5) {
        vec3 prevPt = (repId < 0.5) ? (uPrevCamPos + prevWRep.xyz * 500.0) : prevWRep.xyz;
        vec4 prevClip = uPrevViewProj * vec4(prevPt, 1.0);
        if (prevClip.w > 1e-4) {
            vec2 prevUv = (prevClip.xy / prevClip.w) * 0.5 + 0.5;
            if (prevUv.x >= 0.0 && prevUv.x <= 1.0 && prevUv.y >= 0.0 && prevUv.y <= 1.0) {
                bool curIsSky = repId < 0.5;
                float expectedPrevDist = curIsSky ? 10000.0 : length(prevPt - uPrevCamPos);

                // Depth-aware 2x2 bilinear filter on uPrevMetricTex avoids subpixel nearest-neighbor edge quantization
                vec2 texSize = vec2(textureSize(uPrevMetricTex, 0));
                vec2 fCoord = prevUv * texSize - 0.5;
                ivec2 p0 = ivec2(floor(fCoord));
                vec2 frac = fCoord - vec2(p0);
                ivec2 maxCoord = ivec2(texSize) - 1;

                float accLum = 0.0;
                float wSum = 0.0;
                bool prevTree = false;
                for (int dy = 0; dy <= 1; dy++) {
                    for (int dx = 0; dx <= 1; dx++) {
                        ivec2 tp = clamp(p0 + ivec2(dx, dy), ivec2(0), maxCoord);
                        vec4 s = texelFetch(uPrevMetricTex, tp, 0);
                        bool prevWasSky = s.b < 0.5;
                        if (s.a > 0.5 && prevWasSky == curIsSky) {
                            bool depthOk = curIsSky || (abs(s.g - expectedPrevDist) <= (0.10 * expectedPrevDist + 0.45));
                            if (depthOk) {
                                float bw = (dx == 0 ? (1.0 - frac.x) : frac.x) * (dy == 0 ? (1.0 - frac.y) : frac.y);
                                accLum += s.r * bw;
                                wSum += bw;
                                if (s.b >= 1.5) prevTree = true;
                            }
                        }
                    }
                }
                if (wSum > 0.05) {
                    float prevLum = accLum / wSum;
                    shimmerErr = abs(curLum - prevLum);
                    mutuallyVisibleTree = (repId >= 1.5 && prevTree) ? 1.0 : 0.0;
                } else {
                    disoccluded = 1.0;
                }
            } else {
                disoccluded = 1.0;
            }
        } else {
            disoccluded = 1.0;
        }
    }

    outMetric = vec4(curLum, curDepth, repId, 1.0);
    outDiag = vec4(shimmerErr, disoccluded, mutuallyVisibleTree, curLum);
}
