// Buffer A: Raw linear HDR beauty (RGB) + linear forward depth (A, negative for sky).
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    TemporalCam tc = getTemporalCam();
    HitInfo primaryHit, reflHit;
    float waterCurv;
    fragColor = evalSceneBeauty(fragCoord, tc, true, primaryHit, reflHit, waterCurv);
}
