// Buffer A: 2D Jump Flooding Algorithm (JFA+1) solver on a 256 x 256 RGBA32F nearest-filtered ping-pong target.
// Frame 0 detects boundary seed pixels via 4-neighbor sign changes of the 2D slice SDF.
// Frames 1..8 flood with jump steps 128, 64, 32, 16, 8, 4, 2, 1; frame 9 performs the +1 refinement pass.

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 px = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    vec2 fSize = vec2(size);
    vec2 center = vec2(px) + 0.5;

    if (iFrame == 0) {
        float d0 = exactSlice2D(slicePixelToWorld(center, fSize), SLICE_Z);
        float s0 = (d0 < 0.0) ? -1.0 : 1.0;
        float dl = exactSlice2D(slicePixelToWorld(center + vec2(-1.0, 0.0), fSize), SLICE_Z);
        float dr = exactSlice2D(slicePixelToWorld(center + vec2(1.0, 0.0), fSize), SLICE_Z);
        float db = exactSlice2D(slicePixelToWorld(center + vec2(0.0, -1.0), fSize), SLICE_Z);
        float dt = exactSlice2D(slicePixelToWorld(center + vec2(0.0, 1.0), fSize), SLICE_Z);
        bool isSeed = ((dl < 0.0) != (d0 < 0.0))
                   || ((dr < 0.0) != (d0 < 0.0))
                   || ((db < 0.0) != (d0 < 0.0))
                   || ((dt < 0.0) != (d0 < 0.0));
        // Project both sides onto the zero set. Reject steps that leave
        // the crossing cell neighborhood or increase residual at a cut.
        vec2 seed = center;
        if (isSeed) {
            float pitch = SLICE_SPAN / fSize.x;
            vec2 g = vec2(dr - dl, dt - db);
            vec2 trial = center - (d0 / pitch) * g / max(length(g), 1e-9);
            float residual = exactSlice2D(slicePixelToWorld(trial, fSize), SLICE_Z);
            if (abs(residual) < abs(d0) && length(trial - center) <= 1.001) {
                seed = trial;
            }
        }
        fragColor = isSeed ? vec4(seed, 1.0, s0) : vec4(0.0, 0.0, 0.0, s0);
        return;
    }

    int passIdx = iFrame - 1;
    int jump = (passIdx < 8) ? (128 >> passIdx) : 1;
    if (iFrame > 9) {
        fragColor = texelFetch(iChannel0, px, 0);
        return;
    }
    fragColor = jfaStep2D(iChannel0, px, size, max(jump, 1));
}
