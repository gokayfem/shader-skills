// Bake level-0 cell classification and symmetric Poisson stencil weights.
// Output RGBA32F:
//   .r = wE (east face conductance to active fluid neighbor, 0 if wall/baffle/outlet)
//   .g = wN (north face conductance to active fluid neighbor, 0 if wall/baffle)
//   .b = wD (diagonal sum wW + wE + wS + wN + wDirichlet)
//   .a = cellType (1.0 = active fluid, 0.0 = solid, 2.0 = Dirichlet outlet p=0)

float cellKind(ivec2 ij, ivec2 size) {
    if (ij.x < 0 || ij.x >= size.x || ij.y < 0 || ij.y >= size.y) return 0.0;
    vec2 uv = (vec2(ij) + 0.5) / vec2(size);
    vec2 p = uvToDuct(uv);
    if (ductFluidSDF(p) >= 0.0) return 0.0;
    if (ij.y == size.y - 1) return 2.0;
    return 1.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 ij = ivec2(fragCoord);
    ivec2 size = ivec2(iResolution.xy);
    float c = cellKind(ij, size);
    if (c < 0.5 || c > 1.5) {
        fragColor = vec4(0.0, 0.0, 0.0, c);
        return;
    }
    float kW = cellKind(ij + ivec2(-1, 0), size);
    float kE = cellKind(ij + ivec2(1, 0), size);
    float kS = cellKind(ij + ivec2(0, -1), size);
    float kN = cellKind(ij + ivec2(0, 1), size);

    float wW = (kW > 0.5 && kW < 1.5) ? 1.0 : 0.0;
    float wE = (kE > 0.5 && kE < 1.5) ? 1.0 : 0.0;
    float wS = (kS > 0.5 && kS < 1.5) ? 1.0 : 0.0;
    float wN = (kN > 0.5 && kN < 1.5) ? 1.0 : 0.0;
    float wDir = (kN > 1.5 ? 1.0 : 0.0) + (kE > 1.5 ? 1.0 : 0.0)
               + (kS > 1.5 ? 1.0 : 0.0) + (kW > 1.5 ? 1.0 : 0.0);

    float wD = wW + wE + wS + wN + wDir;
    fragColor = vec4(wE, wN, wD, 1.0);
}
