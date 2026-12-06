// Final display pass rendering beauty and diagnostic views (modes 0..5).
in vec2 vUv;

uniform sampler2D uHdrCovTex;
uniform sampler2D uNormalDepthTex;
uniform sampler2D uPrevWorldRepTex;
uniform sampler2D uMetaTex;
uniform sampler2D uDiagTex;
uniform int uDebugMode;

out vec4 fragColor;

void main() {
    vec4 hdrCov = texture(uHdrCovTex, vUv);
    vec4 normDepth = texture(uNormalDepthTex, vUv);
    vec4 prevWRep = texture(uPrevWorldRepTex, vUv);
    vec4 meta = texture(uMetaTex, vUv);
    vec4 diag = texture(uDiagTex, vUv);

    vec3 outCol = vec3(0.0);
    if (uDebugMode == 0) {
        outCol = linearToSrgb(tonemapAgX(hdrCov.rgb));
    } else if (uDebugMode == 1) {
        // Silhouette / coverage mask: crisp tree coverage (white = tree, dark slate = ground, sky blue-grey = sky gap)
        float cov = hdrCov.a;
        float rep = prevWRep.w;
        vec3 bg = rep < 0.5 ? vec3(0.08, 0.14, 0.24) : vec3(0.03, 0.04, 0.03);
        vec3 fg = meta.z > 0.5 ? vec3(0.95, 0.98, 0.90) : vec3(0.68, 0.56, 0.42);
        outCol = mix(bg, fg, cov);
    } else if (uDebugMode == 2) {
        // World normals
        float rep = prevWRep.w;
        outCol = rep < 0.5 ? vec3(0.04, 0.05, 0.08) : (0.5 + 0.5 * normalize(normDepth.xyz));
    } else if (uDebugMode == 3) {
        // LOD band / representation ID
        outCol = repColor(prevWRep.w);
    } else if (uDebugMode == 4) {
        // Motion-compensated luminance shimmer error (amplified 6x for visual inspection)
        float err = diag.r;
        float rep = prevWRep.w;
        vec3 base = rep < 0.5 ? vec3(0.02, 0.02, 0.03) : vec3(0.06, 0.06, 0.07);
        outCol = mix(base, debugHeat(clamp(err * 6.0, 0.0, 1.0)), smoothstep(0.004, 0.03, err));
        if (diag.g > 0.5) outCol = vec3(0.18, 0.04, 0.24); // subtle purple marks disoccluded pixels
    } else if (uDebugMode == 5) {
        // Disocclusion mask: bright cyan/white for newly disoccluded pixels, dark navy for mutually visible
        float dis = diag.g;
        float rep = prevWRep.w;
        vec3 base = rep < 0.5 ? vec3(0.02, 0.03, 0.05) : vec3(0.06, 0.09, 0.12);
        outCol = mix(base, vec3(0.25, 0.92, 0.98), dis);
    }

    fragColor = vec4(clamp(outCol, 0.0, 1.0), 1.0);
}
