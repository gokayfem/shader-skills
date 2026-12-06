// Buffer A: world-anchored toroidal grass contact field with critically damped recovery.
// Row y = gridDim.y stores metadata: (0, gridDim.y) = (originX, originY, simStep, 1),
// (1, gridDim.y) = (probeX, probeZ, simTime, 1).

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 size = ivec2(iResolution.xy);
    ivec2 pixel = ivec2(fragCoord);
    ivec2 gridDim = min(max(size - ivec2(0, 1), ivec2(1)), ivec2(CONTACT_RES));

    if (pixel.x >= gridDim.x || pixel.y > gridDim.y) {
        fragColor = vec4(0.0);
        return;
    }

    int stepIndex = max(iFrame, 0);
    float simTime = float(stepIndex) * CONTACT_FIXED_DT;
    vec2 probeXZ = grassProbeXZ(simTime);
    ivec2 currOrigin = grassGridOrigin(probeXZ, gridDim);

    if (stepIndex == 0) {
        if (pixel.y == gridDim.y) {
            if (pixel.x == 0) fragColor = vec4(vec2(currOrigin), 0.0, 1.0);
            else if (pixel.x == 1) fragColor = vec4(probeXZ, 0.0, 1.0);
            else fragColor = vec4(0.0);
        } else {
            fragColor = vec4(0.0);
        }
        return;
    }

    vec4 meta0 = texelFetch(iChannel0, ivec2(0, gridDim.y), 0);
    vec4 meta1 = texelFetch(iChannel0, ivec2(1, gridDim.y), 0);
    ivec2 prevOrigin = ivec2(floor(meta0.xy + 0.5));
    vec2 prevProbeXZ = meta1.xy;

    if (pixel.y == gridDim.y) {
        if (pixel.x == 0) fragColor = vec4(vec2(currOrigin), float(stepIndex), 1.0);
        else if (pixel.x == 1) fragColor = vec4(probeXZ, simTime, 1.0);
        else fragColor = vec4(0.0);
        return;
    }

    ivec2 worldCell = foliageCellToWorld(pixel, currOrigin, gridDim);
    bool wasInWindow = foliageCellInWindow(worldCell, prevOrigin, gridDim);
    vec4 prevState = wasInWindow ? texelFetch(iChannel0, pixel, 0) : vec4(0.0);

    vec2 cellWorldXZ = (vec2(worldCell) + 0.5) * CONTACT_CELL_SIZE;
    vec2 probeDelta = probeXZ - prevProbeXZ;
    float moveDist = length(probeDelta);
    // Avoid smearing velocity impulses across a grid-scale teleport
    vec2 probeDir = (moveDist > 1e-4 && moveDist < 2.0 * CONTACT_RADIUS)
                  ? probeDelta / moveDist
                  : vec2(0.0);

    vec2 delta = cellWorldXZ - probeXZ;
    float dist = length(delta);
    float contactMask = 1.0 - smoothstep(0.18 * CONTACT_RADIUS, CONTACT_RADIUS, dist);

    vec2 radial = dist > 1e-4 ? delta / dist : vec2(0.0);
    vec2 pushDir = radial;
    if (dot(probeDir, probeDir) > 1e-4) {
        float along = dot(radial, probeDir);
        vec2 perp = radial - probeDir * along;
        vec2 lateral = along < 0.0 ? perp : radial;
        pushDir = lateral + 1.45 * probeDir;
    }
    float pushLen = length(pushDir);
    pushDir = pushLen > 1e-4 ? pushDir / pushLen : vec2(0.0);
    vec2 pushDisp = pushDir * (CONTACT_MAX_DISP * (0.60 + 0.40 * contactMask));

    fragColor = foliageContactStep(
        prevState,
        pushDisp,
        contactMask,
        contactMask,
        CONTACT_FIXED_DT,
        CONTACT_OMEGA,
        CONTACT_WEIGHT_DECAY,
        CONTACT_MAX_DISP,
        CONTACT_MAX_SPEED
    );
}
