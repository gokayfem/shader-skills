// New baseline — one projected Gaussian, with a breathing minor axis.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float t = 6.2831853 * fract(iTime / 3.0);
    float a = 0.5 + 0.22 * sin(t);
    vec2 u = vec2(cos(a), sin(a));
    vec2 sigma = iResolution.y * vec2(0.22, 0.066 + 0.025 * cos(t));
    vec2 k = 1.0 / (sigma * sigma);
    vec3 conic = vec3(k.y, 0.0, k.y) + (k.x-k.y)*u.xxy*u.xyy;
    vec2 pixelOffsetPx = fragCoord - 0.5*iResolution.xy;
    float w = splatEval2D(pixelOffsetPx, conic);
    fragColor = vec4(linearToSrgb(vec3(0.003,0.006,0.012)+w*vec3(0.32,0.85,1.0)),1.0);
}
