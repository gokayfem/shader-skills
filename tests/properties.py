"""Numerical property tests for the GLSL library, run on the GPU by the WebGL harness.

Each test becomes a fragment shader. Every pixel draws random inputs a, b (uniform in [0,1)^4) and runs
`int runTest(vec4 a, vec4 b)`, which returns failure bits. The harness counts failures per bit over a
128x128 grid and compares the rate with the test's allowance (default 0).

SDF tests are generated from compact specs. Bits:
  1  Lipschitz: |f(p) - f(q)| <= |p - q|. Every SDF in the library must satisfy this (safe to march).
  2  Exactness: projecting p onto the surface along the gradient lands on the zero set. Only @exact SDFs.
     Points on the medial axis legitimately fail, so a small rate is allowed.
  4  Sign: listed inside points are negative and outside points are positive.
  8  Brute force: matches a dense sampling of the curve (curves only).
"""

SDF3 = [
    # name, expression of p, domain half-size, inside points, outside points[, {"allow": {bit: rate}}]
    ("sdSphere", "sdSphere(p, 0.7)", 1.5, ["0,0,0", "0.5,0,0"], ["0.8,0,0", "1,1,1"]),
    ("sdBox", "sdBox(p, vec3(0.6, 0.3, 0.4))", 1.5, ["0,0,0", "0.55,0.25,0.35"], ["0.65,0,0", "0,0.35,0"]),
    ("sdRoundBox", "sdRoundBox(p, vec3(0.6, 0.4, 0.5), 0.1)", 1.5, ["0,0,0"], ["0.59,0.39,0.49", "0.7,0,0"]),
    ("sdBoxFrame", "sdBoxFrame(p, vec3(0.6, 0.5, 0.4), 0.05)", 1.5, ["0.58,0.48,0", "0.58,0,0.38"], ["0,0,0", "0.6,0,0"]),
    ("sdTorus", "sdTorus(p, vec2(0.6, 0.2))", 1.5, ["0.6,0,0", "0,0.1,0.6"], ["0,0,0", "0.6,0.25,0"]),
    ("sdCappedTorus", "sdCappedTorus(p, vec2(sin(1.2), cos(1.2)), 0.6, 0.15)", 1.5, ["0,0.6,0", "0.5,0.3,0"], ["0,-0.6,0", "0,0,0"]),
    ("sdLink", "sdLink(p, 0.3, 0.4, 0.1)", 1.5, ["0.4,0,0", "0,0.7,0"], ["0,0,0", "0.4,0,0.15"]),
    ("sdPlane", "sdPlane(p, normalize(vec3(0.3, 1.0, 0.2)), 0.2)", 1.5, ["0,-0.5,0"], ["0,0.5,0"]),
    ("sdCapsule", "sdCapsule(p, vec3(-0.5, -0.2, 0.1), vec3(0.4, 0.5, -0.2), 0.2)", 1.5, ["0,0.15,0", "-0.5,-0.2,0.1"], ["0,-0.5,0", "0.6,0.7,-0.2"]),
    ("sdVerticalCapsule", "sdVerticalCapsule(p, 0.8, 0.25)", 1.5, ["0,0.4,0", "0,-0.2,0"], ["0,1.1,0", "0.3,0.4,0"]),
    ("sdCylinder", "sdCylinder(p, 0.5, 0.4)", 1.5, ["0,0,0", "0.35,0.45,0"], ["0,0.55,0", "0.45,0,0"]),
    ("sdCappedCone", "sdCappedCone(p, 0.6, 0.6, 0.2)", 1.5, ["0,0,0", "0.5,-0.55,0", "0.15,0.55,0"], ["0,-0.65,0", "0,-1.2,0", "0.35,0.55,0", "0,0.65,0"]),
    ("sdCone", "sdCone(p, 1.2, 0.4)", 1.5, ["0,0.1,0", "0.3,0.05,0", "0,1.1,0"], ["0,-0.05,0", "0,-1.4,0", "0.1,-0.5,0", "0.35,0.5,0", "0,1.25,0"]),
    ("sdCone flat", "sdCone(p, 0.3, 1.2)", 1.5, ["0,0.1,0", "1.0,0.02,0"], ["0,-0.05,0", "0,0.35,0", "1.0,0.2,0"]),
    ("sdRoundCone", "sdRoundCone(p, 0.4, 0.15, 0.8)", 1.5, ["0,0,0", "0,0.8,0"], ["0,-0.45,0", "0,1.0,0", "0.4,0.4,0"]),
    ("sdEllipsoid", "sdEllipsoid(p, vec3(0.7, 0.35, 0.5))", 1.5, ["0,0,0", "0.6,0,0"], ["0.75,0,0", "0,0.4,0"]),
    ("sdCutHollowSphere", "sdCutHollowSphere(p, 0.6, 0.2, 0.05)", 1.5, ["0,-0.6,0", "0.6,0,0"], ["0,0,0", "0,0.6,0"]),
    ("sdHexPrism", "sdHexPrism(p, vec2(0.5, 0.3))", 1.5, ["0,0,0", "0,0.45,0.25"], ["0,0.55,0", "0,0,0.35"]),
    ("sdOctahedron", "sdOctahedron(p, 0.7)", 1.5, ["0,0,0", "0.6,0,0"], ["0.75,0,0", "0.3,0.3,0.3"]),
    ("sdGyroid", "sdGyroid(p, 6.0, 0.03)", 1.5, [], []),
    ("sdCutSphere", "sdCutSphere(p, 0.6, 0.2)", 1.5, ["0,0.4,0", "0.3,0.25,0"], ["0,0,0", "0,0.65,0", "0,-0.5,0"]),
    ("sdDeathStar", "sdDeathStar(p, 0.6, 0.45, 0.55)", 1.5, ["-0.4,0,0"], ["0.4,0,0", "0,0,0.7"]),
    ("sdQuadraticBezier 3D", "sdQuadraticBezier(p, vec3(-0.6, -0.3, 0.1), vec3(0.0, 0.9, -0.3), vec3(0.6, -0.2, 0.2)) - 0.1", 1.5, ["-0.6,-0.3,0.1"], ["0,-0.8,0"]),
    ("udTriangle", "udTriangle(p, vec3(-0.6, -0.3, 0.2), vec3(0.7, -0.2, -0.3), vec3(0.1, 0.6, 0.25)) - 0.1", 1.5, ["0.06,0.03,0.05", "-0.6,-0.3,0.2"], ["0,-0.7,0", "0.2,0.2,0.8"]),
    # operators and domain transforms on top of exact primitives
    ("smin", "smin(sdSphere(p - vec3(0.3, 0, 0), 0.4), sdBox(p + vec3(0.3, 0, 0), vec3(0.3)), 0.2)", 1.5, ["0,0,0"], ["0,0.6,0"]),
    ("sminCubic", "sminCubic(sdSphere(p - vec3(0.3, 0, 0), 0.4), sdSphere(p + vec3(0.3, 0, 0), 0.4), 0.2)", 1.5, ["0,0,0"], ["0,0.6,0"]),
    ("smoothSubtract", "smoothSubtract(sdBox(p, vec3(0.5)), sdSphere(p - vec3(0.5), 0.4), 0.1)", 1.5, ["-0.3,-0.3,-0.3"], ["0.45,0.45,0.45"]),
    ("opChamferUnion", "opChamferUnion(sdBox(p, vec3(0.5, 0.2, 0.5)), sdBox(p, vec3(0.2, 0.6, 0.2)), 0.1)", 1.5, ["0,0,0"], ["0.4,0.4,0"]),
    ("opStairsUnion", "opStairsUnion(sdBox(p, vec3(0.6, 0.1, 0.6)), sdBox(p, vec3(0.15, 0.6, 0.15)), 0.3, 4.0)", 1.5, ["0,0,0"], ["0.5,0.5,0"]),
    ("opEngrave", "opEngrave(sdBox(p, vec3(0.5)), sdPlane(p, vec3(1, 0, 0), 0.0), 0.05)", 1.5, ["0.3,0,0"], ["0,0,0.52", "0.6,0,0"]),
    ("opOnion", "opOnion(sdSphere(p, 0.6), 0.05)", 1.5, ["0.6,0,0"], ["0,0,0"]),
    ("opExtrude", "opExtrude(p, sdStar(p.xy, 0.6, 5, 2.5), 0.2)", 1.5, ["0,0,0"], ["0,0,0.3"]),
    ("opRevolve", "sdBox(opRevolve(p, 0.5), vec2(0.15, 0.3))", 1.5, ["0.5,0,0"], ["0,0,0", "0.5,0.35,0"]),
    ("opElongate", "sdSphere(opElongate(p, vec3(0.4, 0.0, 0.1)).xyz, 0.3) + opElongate(p, vec3(0.4, 0.0, 0.1)).w", 1.5, ["0,0,0", "0.6,0,0"], ["0.75,0,0", "0,0.35,0"]),
    ("domRepeat", "sdSphere(vec3(domRepeat(p.xz, vec2(0.5)), p.y).xzy, 0.15)", 1.5, ["0.5,0,0.5"], ["0.25,0,0.25"]),
    ("domPolar", "sdBox(vec3(domPolar(p.xz, 7.0) - vec2(0.6, 0.0), p.y).xzy, vec3(0.1, 0.3, 0.05))", 1.5, ["0.6,0,0"], ["0,0,0"]),
    ("domFold", "sdSphere(domFold(p, normalize(vec3(1, 1, 0))) - vec3(0.4, 0, 0), 0.2)", 1.5, ["0.4,0,0", "0,-0.4,0"], ["-0.4,0,0", "0,0.4,0"]),
    ("domTwist (scaled)", "sdBox(domTwist(p, 1.5), vec3(0.3, 0.6, 0.15)) / (0.75 * 0.335 / 1.0 + sqrt(1.0 + 0.25 * 0.5025 * 0.5025))", 1.5, ["0,0,0"], ["0,0.7,0"]),
]

SDF2 = [
    ("sdCircle", "sdCircle(p, 0.6)", 1.2, ["0,0"], ["0.7,0"]),
    ("sdBox 2D", "sdBox(p, vec2(0.6, 0.3))", 1.2, ["0,0", "0.55,0.25"], ["0.65,0", "0,0.35"]),
    ("sdRoundedBox", "sdRoundedBox(p, vec2(0.6, 0.4), vec4(0.1, 0.3, 0.0, 0.2))", 1.2, ["0,0"], ["0.65,0", "-0.59,-0.39"]),
    ("sdSegment", "sdSegment(p, vec2(-0.5, -0.2), vec2(0.4, 0.5)) - 0.1", 1.2, ["0,0.15"], ["0,-0.5"]),
    ("sdUnevenCapsule", "sdUnevenCapsule(p, 0.3, 0.1, 0.7)", 1.2, ["0,0", "0,0.7"], ["0,-0.35", "0,0.85", "0.3,0.5"]),
    ("sdArc", "sdArc(p, vec2(sin(2.0), cos(2.0)), 0.6, 0.08)", 1.2, ["0,0.6", "0.6,0"], ["0,0", "0,-0.6"]),
    ("sdEquilateralTriangle", "sdEquilateralTriangle(p, 0.6)", 1.2, ["0,0", "0,0.5"], ["0,-0.4", "0,0.8"]),
    ("sdTriangle", "sdTriangle(p, vec2(-0.6, -0.4), vec2(0.7, -0.2), vec2(0.1, 0.6))", 1.2, ["0,0"], ["0,-0.5", "-0.5,0.5"]),
    ("sdTriangle cw", "sdTriangle(p, vec2(0.1, 0.6), vec2(0.7, -0.2), vec2(-0.6, -0.4))", 1.2, ["0,0"], ["0,-0.5"]),
    ("sdRegularPolygon", "sdRegularPolygon(p, 0.6, 6)", 1.2, ["0,0", "0,0.55"], ["0,0.65", "0.6,0"]),
    ("sdStar", "sdStar(p, 0.7, 5, 2.5)", 1.2, ["0,0", "0,0.65"], ["0,0.75", "0,-0.6"]),
    ("sdVesica", "sdVesica(p, 0.8, 0.5)", 1.2, ["0,0", "0,0.55"], ["0.35,0", "0,0.65"]),
    ("sdMoon", "sdMoon(p, 0.3, 0.6, 0.5)", 1.2, ["-0.5,0"], ["0.1,0", "0.7,0"]),
    ("sdHeart", "sdHeart(p + vec2(0.0, 0.5))", 1.2, ["0,0", "0.3,0.2"], ["0,-0.6", "0,0.55"]),
    ("sdRhombus", "sdRhombus(p, vec2(0.6, 0.35))", 1.2, ["0,0", "0.5,0"], ["0.65,0", "0.4,0.25"]),
    ("sdEllipse", "sdEllipse(p, vec2(0.7, 0.35))", 1.2, ["0,0"], ["0.75,0", "0,0.4"]),
    ("sdQuadraticBezier 2D", "sdQuadraticBezier(p, vec2(-0.7, -0.3), vec2(0.0, 0.9), vec2(0.6, -0.4)) - 0.05", 1.2, ["-0.7,-0.3"], ["0,-0.5"],
     {"allow": {"1": 0.001, "2": 0.03}}),   # ~1e-4 float noise in the cubic solve
    ("sdQuadraticBezier 2D straight", "sdQuadraticBezier(p, vec2(-0.6, -0.3), vec2(0.0, 0.0), vec2(0.6, 0.3)) - 0.05", 1.2, ["0,0"], ["0,0.3"]),
    ("hexEdgeDistance", "-hexEdgeDistance(hexGrid(p * 3.0).xy) / 3.0", 1.2, [], []),
    ("truchetArcs", "truchetArcs(p * 3.0, 0.1) / 3.0", 1.2, [], []),
    ("sdPie", "sdPie(p, vec2(sin(0.9), cos(0.9)), 0.7)", 1.2, ["0,0.3", "0.3,0.4"], ["0,-0.1", "0,0.75", "0.6,0"]),
    ("sdPie concave", "sdPie(p, vec2(sin(2.4), cos(2.4)), 0.7)", 1.2, ["0,0.3", "0.5,0", "0.3,-0.2"], ["0,-0.3", "0,0.75"]),
    ("sdHorseshoe", "sdHorseshoe(p, vec2(sin(2.0), cos(2.0)), 0.5, 0.3, 0.08)", 1.2, ["0,0.5", "0.39,-0.345"],
     ["0,0", "0,-0.5", "0,0.65"]),
    ("sdParabolaSegment", "sdParabolaSegment(p, 0.7, 0.9)", 1.2, ["0,0.1", "0,0.85", "0.5,0.2"], ["0,-0.05", "0,0.95", "0.65,0.3"]),
    ("sdParabolaSegment flat", "sdParabolaSegment(p, 0.9, 0.25)", 1.2, ["0,0.1", "0.6,0.1"], ["0,0.3", "0,-0.1", "0.85,0.05"]),
    ("sdParabolaSegment tall", "sdParabolaSegment(p, 0.3, 1.0)", 1.2, ["0,0.5", "0.1,0.8"], ["0.25,0.5", "0,1.05"]),
    ("sdParabolaSegment boundary", "abs(sdParabolaSegment(p, 0.7, 0.9))", 1.2, [], []),
    ("sdParabolaSegment tall boundary", "abs(sdParabolaSegment(p, 0.3, 1.0))", 1.2, [], []),
    ("sdEgg", "sdEgg(p, 0.5, 0.2)", 1.2, ["0,0", "0,0.75", "0.45,0"], ["0,-0.55", "0,0.85", "0.52,0", "0.45,0.5"]),
    ("sdEgg pointed", "sdEgg(p, 0.5, 0.02)", 1.2, ["0,0.8", "0,-0.45"], ["0,0.9", "0.2,0.8"]),
    ("sdEgg boundary", "abs(sdEgg(p, 0.5, 0.2))", 1.2, [], []),
]


def _parabola_boundary(w: float, h: float) -> str:
    """Closed boundary of sdParabolaSegment(p, w, h): the arc for t < 0.8 (denser, it is longer), then the base."""
    x = f"mix({-w}, {w}, t / 0.8)"
    return (f"t < 0.8 ? vec2({x}, {h} - {h / (w * w):.6f} * {x} * {x}) "
            f": vec2(mix({-w}, {w}, (t - 0.8) / 0.2), 0.0)")


def _egg_boundary(ra: float, rb: float) -> str:
    """Closed boundary of sdEgg(p, ra, rb): bottom arc, side arc, cap on the right half (split by arc length),
    mirrored for t >= 0.5."""
    import math
    c = math.sqrt((2 * ra - rb) ** 2 - ra * ra)
    th = math.atan2(c, ra)
    lens = [ra * math.pi / 2, 2 * ra * th, rb * (math.pi / 2 - th)]
    s1, s2 = lens[0] / sum(lens), (lens[0] + lens[1]) / sum(lens)
    s = "fract(2.0 * t)"
    arc = lambda cx, cy, r, a0, a1, lo, hi: (
        f"vec2({cx}, {cy:.7f}) + {r} * vec2(cos({a0:.7f} + {a1 - a0:.7f} * ({s} - {lo:.6f}) / {hi - lo:.6f}), "
        f"sin({a0:.7f} + {a1 - a0:.7f} * ({s} - {lo:.6f}) / {hi - lo:.6f}))")
    return (f"vec2(t < 0.5 ? 1.0 : -1.0, 1.0) * ({s} < {s1:.6f} ? {arc(0.0, 0.0, ra, -math.pi / 2, 0.0, 0.0, s1)} "
            f": {s} < {s2:.6f} ? {arc(-ra, 0.0, 2 * ra, 0.0, th, s1, s2)} "
            f": {arc(0.0, c, rb, th, math.pi / 2, s2, 1.0)})")

# Curves checked against brute-force sampling (bit 8): name -> (expr of p, point on curve at parameter t).
BRUTE = {
    "sdQuadraticBezier 2D": ("vec2", "mix(mix(vec2(-0.7, -0.3), vec2(0.0, 0.9), t), mix(vec2(0.0, 0.9), vec2(0.6, -0.4), t), t)", 0.05),
    "sdQuadraticBezier 2D straight": ("vec2", "mix(vec2(-0.6, -0.3), vec2(0.6, 0.3), t)", 0.05),
    "sdQuadraticBezier 3D": ("vec3", "mix(mix(vec3(-0.6, -0.3, 0.1), vec3(0.0, 0.9, -0.3), t), mix(vec3(0.0, 0.9, -0.3), vec3(0.6, -0.2, 0.2), t), t)", 0.1),
    "sdParabolaSegment boundary": ("vec2", _parabola_boundary(0.7, 0.9), 0.0),
    "sdParabolaSegment tall boundary": ("vec2", _parabola_boundary(0.3, 1.0), 0.0),
    "sdEgg boundary": ("vec2", _egg_boundary(0.5, 0.2), 0.0),
}

# Allowed failure rates for the exactness bit (medial-axis noise). Everything else must be 0.
EXACT_ALLOWANCE = 0.01

# Hand-written properties. Each body is the inside of `int runTest(vec4 a, vec4 b)`; return failure bits.
PROPERTIES = [
    ("volumeStep handles empty, thin and dense channels together", """
        float ds = 0.25 + 3.0 * a.x;
        vec3 s = vec3(0.0, 1e-8, 2.0), source = b.xyz + 0.1;
        vec3 L = vec3(0.1), T = vec3(0.8);
        volumeStep(L, T, s, source, ds);
        float z = exp(-2.0 * ds);
        vec3 expected = 0.1 + 0.8 * source * vec3(ds, ds, (1.0 - z) * 0.5);
        return !(length(L - expected) < 1e-5 && length(T - 0.8 * vec3(1, 1, z)) < 1e-5) ? 1 : 0;""", {}),
    ("homogeneous transport is invariant under segment subdivision", """
        vec3 sigma = exp2(20.0 * a.xyz - 14.0);
        vec3 L = vec3(0), T = vec3(1), halfL = L, halfT = T;
        float ds = 0.1 + 2.0 * a.w;
        volumeStep(L, T, sigma, b.xyz, ds);
        volumeStep(halfL, halfT, sigma, b.xyz, 0.5 * ds);
        volumeStep(halfL, halfT, sigma, b.xyz, 0.5 * ds);
        return !(length(L - halfL) < 1e-4 && length(T - halfT) < 1e-5) ? 1 : 0;""", {}),
    ("height fog agrees in both directions and with uniform fog at zero falloff", """
        vec3 ro = a.xyz * 5.0;
        vec3 rd = normalize(b.xyz * 2.0 - 1.0 + 1e-5);
        float t = a.w * 12.0, d = 0.1 + b.w;
        float forward = heightFog(ro, rd, t, d, 0.7);
        float back = heightFog(ro + rd * t, -rd, t, d, 0.7);
        float uniformFog = heightFog(ro, rd, t, d, 0.0);
        float grazing = heightFog(vec3(0), vec3(1, 1e-8, 0), t, d, 0.7);
        return !(abs(forward - back) < 2e-5 && abs(uniformFog - distanceFog(t, d)) < 1e-5
            && abs(grazing - uniformFog) < 1e-5 && forward >= 0.0 && forward <= 1.0) ? 1 : 0;""", {}),
    ("parallel box rays on, inside and outside a slab", """
        vec3 dir = vec3(0, 0, -1), box = vec3(1);
        float z = 1.5 + 3.0 * a.z;
        vec2 onFace = iBox(vec3(1, a.y, z), dir, box);
        vec2 inside = iBox(vec3(0.0), dir, box);
        vec2 miss = iBox(vec3(-1.01, a.y, z), dir, box);
        vec2 clip = volumeBoxBounds(vec3(0), dir, -box, box, 0.5);
        return !(length(onFace - vec2(z-1.0,z+1.0)) < 1e-5 && inside == vec2(-1,1)
            && miss == vec2(-1) && clip == vec2(0,0.5)) ? 1 : 0;""", {}),
    ("empty noise spectra have zero amplitude", """
        vec3 p = a.xyz * 8.0;
        return !(fbm(p.xy, 0) == 0.0 && fbm(p, 0, 2.02, 0.5) == 0.0 && ridgedFbm(p.xy, 0) == 0.0
            && turbulence(p, 0) == 0.0 && turbulence(p.xy, 0) == 0.0
            && billowFbm(p, 0) == 0.0 && billowFbm(p.xy, 0) == 0.0) ? 1 : 0;""", {}),
    ("volume fBm retains the requested spectrum and fades unresolved bands to zero", """
        vec3 p = a.xyz * 8.0 - 4.0;
        float full = fbmVolumeLod(p, 5, 0.0);
        float coarse = fbmVolumeLod(p, 5, 0.25);
        float first = gradientNoise(p) / 1.9375;
        return !(abs(full - fbm(p, 5, 2.02, 0.5)) < 1e-5 && abs(coarse - first) < 1e-5
            && abs(fbmVolumeLod(p, 5, 0.375) - 0.5 * first) < 1e-5
            && fbmVolumeLod(p, 5, 0.5) == 0.0 && fbmVolumeLod(p, 0, 0.0) == 0.0) ? 1 : 0;""", {}),
    ("diffuse patch is reciprocal for equal areas, one-sided and bounded", """
        vec3 p=vec3(0), q=vec3(a.xy,0.1+b.x);
        vec3 n=normalize(q);
        float area=0.01+a.z;
        float w=diffusePatchWeight(p,n,q,-n,area);
        return !(w>0.0 && w<1.0 && abs(w-diffusePatchWeight(q,-n,p,n,area))<1e-5
           && diffusePatchWeight(p,n,q,n,area)==0.0 && diffusePatchWeight(p,n,p,n,area)==0.0)?1:0;""", {}),
    ("projected detail halves at twice the depth", """
        float z=0.1+12.0*a.x;
        float nearSize=projectedErrorPx(b.y,z,1.6,720.0);
        // At 5000 px a single float32 step is already larger than 1e-4 px.
        // Allow two relative float epsilons for fused vs separately rounded products.
        float expected=576.0*b.y/z;
        float tolerance=2.4e-7*max(expected,1.0);
        float twiceFar=2.0*projectedErrorPx(b.y,2.0*z,1.6,720.0);
        return !(abs(nearSize-twiceFar)<=tolerance && abs(nearSize-expected)<=tolerance
                 && projectedErrorPx(-1.0,z,1.6,720.0)==0.0)?1:0;""", {}),
    ("rooted current stays anchored and bounded", """
        float amplitude=b.y, phase=16.0*a.x;
        return !(currentBend(0.0,amplitude,phase)==0.0
           && abs(currentBend(a.z,amplitude,phase))<=amplitude*a.z*a.z+1e-5)?1:0;""", {}),
    ("lunar disk has a dark new moon and a Lambertian full moon", """
        vec2 p=a.xy*2.0-1.0;
        float full=lunarDiskLight(p,vec3(0,0,1));
        return !(abs(full-sqrt(max(0.0,1.0-dot(p,p))))<2e-5
           && lunarDiskLight(p,vec3(0,0,-1))==0.0)?1:0;""", {}),
    ("caustic lace stays bounded and converges under minification", """
        float v=causticLace(a.xy*5.0,b.x,a.z);
        return !(v>=0.0 && v<=1.0 && abs(causticLace(a.xy,b.y,1.0)-0.085)<1e-5)?1:0;""", {}),
    ("Bragg peak shortens with obliquity and scales with period", """
        float d=100.0+100.0*a.x, n=1.1+b.y, c=a.z;
        float peak=braggPeakNm(d,n,c);
        return !(peak<=braggPeakNm(d,n,1.0)+1e-3
              && abs(braggPeakNm(d,n,1.0)-2.0*d*n)<1e-3
              && abs(braggPeakNm(2.0*d,n,-c)-2.0*peak)<1e-3) ? 1 : 0;""", {}),
    ("ellipsoid endpoints lie on surface, inside exit and miss sentinel", """
        vec3 r=vec3(0.3)+a.xyz;
        vec3 dir=normalize(b.xyz+0.01);
        vec3 ro=dir*3.0;
        vec2 t=iEllipsoid(ro,-dir,r);
        vec2 inside=iEllipsoid(vec3(0),dir,r);
        return !(t.x>0.0 && t.y>t.x && inside.x<0.0 && inside.y>0.0
              && abs(length((ro-dir*t.x)/r)-1.0)<2e-4
              && abs(length((ro-dir*t.y)/r)-1.0)<2e-4
              && all(equal(iEllipsoid(vec3(4,4,4),vec3(1,0,0),r),vec2(-1)))) ? 1 : 0;""", {}),
    ("null orbit preserves energy and the circular photon orbit", """
        vec2 p=vec2(0.12+0.25*a.x,(b.y-0.5)*0.12);
        float energy=dot(p,p)-p.x*p.x*p.x;
        for(int i=0;i<12;i++) p=nullOrbitStep(p,0.035);
        float error=abs(dot(p,p)-p.x*p.x*p.x-energy);
        return !(error<2e-5 && length(nullOrbitRate(vec2(2.0/3.0,0)))<1e-6) ? 1 : 0;""", {}),
    ("null orbit captures and escapes on opposite sides of critical impact", """
        // At infinity, u=0 and u'=1/b. Units are Schwarzschild radii.
        float critical=1.5*sqrt(3.0);
        bool capture=a.x>0.5;
        float impact=critical*(capture?0.997:1.003);
        vec2 p=vec2(0,1.0/impact);
        for(int i=0;i<250;i++){
            p=nullOrbitStep(p,0.05);
            if(p.x<0.0 || p.x>=1.0) break;
        }
        return (capture?p.x>=1.0:p.x<0.0)?0:1;""", {}),
    ("fbmLod matches resolved bands, fades continuously and skips subpixel detail", """
        vec2 p = (a.xy - 0.5) * 24.0;
        int n = 1 + int(b.x * 11.0);
        float ref = fbm(p, n);
        float width = 0.5 * b.y;
        float x = fbmLod(p, n, width);
        int f = 0;
        if (!(abs(fbmLod(p, n, 0.0) - ref) < 1e-5)) f |= 1;
        if (!(fbmLod(p, n, 0.5 + a.w) == 0.0 && fbmLod(p, 0, width) == 0.0)) f |= 2;
        if (!(abs(x - fbmLod(p, n, width * 1.01)) < 0.03)) f |= 4;
        // At width 0.375 only half the first band survives.
        float halfBand = 0.7 * gradientNoise(p) / (2.0 * (1.0 - exp2(-float(n))));
        if (!(abs(fbmLod(p, n, 0.375) - halfBand) < 1e-5)) f |= 8;
        return f;""", {}),
    ("building profiles remain inside declared ranges", """
        vec2 id = floor((a.xy-0.5)*200.0);
        vec4 p = buildingProfile(id,vec2(3.0,16.0),vec2(0.6,1.2));
        int f=0;
        if (p.x<3.0 || p.x>16.0 || any(lessThan(p.yz,vec2(0.6))) || any(greaterThan(p.yz,vec2(1.2)))) f|=1;
        if (p.w<0.0 || p.w>2.0 || p.w!=floor(p.w)) f|=2;
        if (any(notEqual(p,buildingProfile(id,vec2(3.0,16.0),vec2(0.6,1.2))))) f|=4;
        return f;""", {}),
    ("facade filtering: range, periodicity, large-footprint mean", """
        vec2 uv=(a.xy-0.5)*10.0;
        vec2 fill=vec2(0.6,0.7);
        float m=facadeWindowMask(uv,fill,vec2(0.03));
        int f=0;
        if(isnan(m) || m<0.0 || m>1.0) f|=1;
        if(abs(m-facadeWindowMask(uv+vec2(2.0,-3.0),fill,vec2(0.03)))>0.001) f|=2;
        if(abs(facadeWindowMask(uv,fill,vec2(4.0))-0.42)>0.0001) f|=4;
        if(facadeWindowMask(uv,vec2(0.0),vec2(4.0))!=0.0 || abs(facadeWindowMask(uv,vec2(1.0),vec2(4.0))-1.0)>0.00001) f|=8;
        return f;""", {}),
    ("water wave derivatives and finite-depth dispersion", """
        vec2 p=(a.xy-0.5)*10.0;
        vec4 w=waterWaveD(p,1.7,vec2(0.8,0.6),4.0,0.2,2.0,0.001);
        float e=0.002;
        vec2 fd=vec2(waterWaveD(p+vec2(e,0.0),1.7,vec2(0.8,0.6),4.0,0.2,2.0,0.001).x-waterWaveD(p-vec2(e,0.0),1.7,vec2(0.8,0.6),4.0,0.2,2.0,0.001).x,
                     waterWaveD(p+vec2(0.0,e),1.7,vec2(0.8,0.6),4.0,0.2,2.0,0.001).x-waterWaveD(p-vec2(0.0,e),1.7,vec2(0.8,0.6),4.0,0.2,2.0,0.001).x)/(2.0*e);
        int f=0;
        if(length(w.yz-fd)>0.001) f|=1;
        if(abs(w.w+(TAU/4.0)*(TAU/4.0)*w.x)>0.0001) f|=2;
        if(waterDispersion(2.0,0.5,9.81)>waterDispersion(2.0,5.0,9.81)) f|=4;
        if(abs(waterDispersion(2.0,100.0,9.81)-sqrt(19.62))>0.0001) f|=8;
        if(waterDispersion(0.0,2.0,9.81)!=0.0 || waterDispersion(2.0,0.0,9.81)!=0.0) f|=16;
        vec4 filteredWave=waterWaveD(p,1.7,vec2(0.0),4.0,0.2,2.0,3.0);
        if(any(isnan(filteredWave)) || any(notEqual(filteredWave,vec4(0.0)))) f|=32;
        return f;""", {}),
    ("dielectric Fresnel: bounds, normal incidence, reciprocity, TIR", """
        float ci=0.02+0.98*a.x;
        float eta=1.05+1.0*a.y;
        float fr=fresnelDielectric(ci,1.0,eta);
        float ct=sqrt(1.0-(1.0-ci*ci)/(eta*eta));
        int f=0;
        if(isnan(fr) || fr<0.0 || fr>1.0) f|=1;
        if(abs(fresnelDielectric(1.0,1.0,eta)-pow((eta-1.0)/(eta+1.0),2.0))>0.00001) f|=2;
        if(abs(fr-fresnelDielectric(ct,eta,1.0))>0.001) f|=4;
        if(fresnelDielectric(0.2,1.333,1.0)!=1.0) f|=8;
        if(fresnelDielectric(0.0,1.0,1.0)!=0.0 || fresnelDielectric(ci,1.0,1.0)!=0.0) f|=16;
        return f;""", {}),
    ("Beer transmittance: bounds, zero path, semigroup", """
        vec3 sigma=a.xyz*2.0;
        float d=b.x*5.0;
        vec3 t=beerTransmittance(sigma,d);
        int f=0;
        if(any(lessThan(t,vec3(0.0))) || any(greaterThan(t,vec3(1.0)))) f|=1;
        if(any(notEqual(beerTransmittance(sigma,0.0),vec3(1.0)))) f|=2;
        if(length(t-beerTransmittance(sigma,d*0.4)*beerTransmittance(sigma,d*0.6))>0.00001) f|=4;
        if(any(notEqual(beerTransmittance(-sigma,d),vec3(1.0)))) f|=8;
        return f;""", {}),
    ("sparse volume: slab, quadrature, ratio/delta tracking, trilinear corner bound, 3D DDA", """
        float sigma = 0.2 + 4.5 * a.x;
        float dist = 0.1 + 3.0 * b.x;
        float tSlab = slabTransmittance(sigma, dist);
        int f = 0;
        if (isnan(tSlab) || tSlab < 0.0 || tSlab > 1.0) f |= 1;
        if (slabTransmittance(sigma, 0.0) != 1.0 || slabTransmittance(-sigma, dist) != 1.0) f |= 2;
        if (abs(tSlab - slabTransmittance(sigma, dist * 0.35) * slabTransmittance(sigma, dist * 0.65)) > 1e-5) f |= 4;
        float od = 0.0, tQuad = 1.0;
        float ds = dist / 16.0;
        for (int i = 0; i < 16; i++) tQuad = quadratureStep(od, sigma, ds);
        if (abs(tQuad - tSlab) > 1e-5) f |= 8;
        int events = 0, viol = 0;
        float maj = sigma + 0.5 + a.y;
        float ff = deltaTrackFreeFlight(maj, a.z);
        if (isnan(ff) || isinf(ff) || ff < 0.0) f |= 16;
        float tr = 1.0;
        ratioTrackStep(tr, sigma, maj, events, viol);
        if (viol != 0 || events != 1 || tr < 0.0 || tr > 1.0) f |= 32;
        ratioTrackStep(tr, maj + 0.25, maj, events, viol);
        if (viol != 1 || events != 2) f |= 64;
        if (deltaTrackAccept(0.0, maj, a.w, events, viol) || !deltaTrackAccept(maj, maj, a.w, events, viol)) f |= 128;
        float c000 = a.x * 5.0, c100 = a.y * 5.0, c010 = a.z * 5.0, c110 = a.w * 5.0;
        float c001 = b.x * 5.0, c101 = b.y * 5.0, c011 = b.z * 5.0, c111 = b.w * 5.0;
        vec3 w = fract(a.xyz * 7.3 + b.xyz * 3.1);
        float tri = mix(mix(mix(c000, c100, w.x), mix(c010, c110, w.x), w.y),
                        mix(mix(c001, c101, w.x), mix(c011, c111, w.x), w.y), w.z);
        float cmax = trilinearCornerMax(c000, c100, c010, c110, c001, c101, c011, c111);
        if (tri > cmax + 1e-5 || tri < -1e-5) f |= 1;
        vec3 bMin = vec3(-2.4, -0.8, -1.2), bMax = vec3(2.4, 1.6, 1.2);
        ivec3 bDims = ivec3(16, 8, 8);
        vec3 ro = mix(vec3(-4.0, -2.0, -3.0), vec3(4.0, 3.0, 3.0), a.xyz);
        vec3 rd = normalize(b.xyz * 2.0 - 1.0 + vec3(0.013, 0.017, 0.019));
        vec2 span = volumeBoxBounds(ro, rd, bMin, bMax, 25.0);
        if (span.y > span.x) {
            ivec3 brick, sdir; vec3 tN, tD;
            brickDdaInit(ro, rd, span.x, bMin, bMax, bDims, brick, sdir, tN, tD);
            if (!brickInBounds(brick, bDims)) f |= 2;
            float tCur = span.x;
            for (int i = 0; i < 40; i++) {
                if (!brickInBounds(brick, bDims) || tCur >= span.y) break;
                float tEx = min(brickDdaNextT(tN), span.y);
                if (tEx < tCur - 1e-4) f |= 4;
                tCur = tEx;
                brickDdaStep(brick, sdir, tN, tD);
            }
            if (tCur < span.y - 1e-3) f |= 8;
        }
        return f;""", {}),
    ("hash ranges and integer-input semantics", """
        vec2 cell = floor((a.xy - 0.5) * 2e5);
        int f = 0;
        float h = hash12(cell);
        if (!(h >= 0.0 && h < 1.0)) f |= 1;
        if (hash12(cell) != hash12(cell + 0.25)) f |= 2;          // fractional part is ignored
        if (hash12(vec2(-0.0, cell.y)) != hash12(vec2(0.0, cell.y))) f |= 4;  // -0.0 == 0.0
        vec3 h3 = hash33(vec3(cell, cell.x - cell.y));
        if (any(lessThan(h3, vec3(0.0))) || any(greaterThanEqual(h3, vec3(1.0)))) f |= 1;
        if (hash12(cell) == hash12(cell + vec2(1.0, 0.0)) && hash12(cell) == hash12(cell + vec2(0.0, 1.0))) f |= 8;
        return f;""", {}),
    ("valueNoiseD derivative matches finite difference", """
        vec2 p = (a.xy - 0.5) * 40.0;
        vec3 n = valueNoiseD(p);
        float e = 1e-3;
        vec2 fd = vec2(valueNoise(p + vec2(e, 0.0)) - valueNoise(p - vec2(e, 0.0)),
                       valueNoise(p + vec2(0.0, e)) - valueNoise(p - vec2(0.0, e))) / (2.0 * e);
        int f = 0;
        if (length(n.yz - fd) > 0.02 * (1.0 + length(fd))) f |= 1;
        if (n.x < -1e-5 || n.x > 1.0 + 1e-5) f |= 2;
        return f;""", {}),
    ("gradientNoiseD derivative matches finite difference", """
        vec2 p = (a.xy - 0.5) * 40.0;
        vec3 n = gradientNoiseD(p);
        float e = 1e-3;
        vec2 fd = vec2(gradientNoise(p + vec2(e, 0.0)) - gradientNoise(p - vec2(e, 0.0)),
                       gradientNoise(p + vec2(0.0, e)) - gradientNoise(p - vec2(0.0, e))) / (2.0 * e);
        int f = 0;
        if (length(n.yz - fd) > 0.02 * (1.0 + length(fd))) f |= 1;
        if (abs(n.x) > 0.75) f |= 2;
        return f;""", {}),
    ("curlNoise is divergence-free", """
        vec2 p = (a.xy - 0.5) * 20.0;
        float e = 1e-3;
        float div = (curlNoise(p + vec2(e, 0.0)).x - curlNoise(p - vec2(e, 0.0)).x
                   + curlNoise(p + vec2(0.0, e)).y - curlNoise(p - vec2(0.0, e)).y) / (2.0 * e);
        return abs(div) > 0.05 ? 1 : 0;""", {}),
    ("simplexNoiseD derivative matches finite difference, |value| <= 1", """
        vec2 p = (a.xy - 0.5) * 40.0;
        float rot = TAU * b.x;
        vec3 n = simplexNoiseD(p, rot);
        float e = 1e-3;
        vec2 fd = vec2(simplexNoiseD(p + vec2(e, 0.0), rot).x - simplexNoiseD(p - vec2(e, 0.0), rot).x,
                       simplexNoiseD(p + vec2(0.0, e), rot).x - simplexNoiseD(p - vec2(0.0, e), rot).x) / (2.0 * e);
        int f = 0;
        if (length(n.yz - fd) > 0.02 * (1.0 + length(fd))) f |= 1;
        if (isnan(n.x) || abs(n.x) > 1.0) f |= 2;
        if (simplexNoise(p) != simplexNoiseD(p, 0.0).x) f |= 4;
        return f;""", {}),
    ("gradientNoiseD 3D matches gradientNoise and finite differences", """
        vec3 p = (a.xyz - 0.5) * 30.0;
        vec4 n = gradientNoiseD(p);
        float e = 1e-3;
        vec3 fd = vec3(gradientNoise(p + vec3(e, 0.0, 0.0)) - gradientNoise(p - vec3(e, 0.0, 0.0)),
                       gradientNoise(p + vec3(0.0, e, 0.0)) - gradientNoise(p - vec3(0.0, e, 0.0)),
                       gradientNoise(p + vec3(0.0, 0.0, e)) - gradientNoise(p - vec3(0.0, 0.0, e))) / (2.0 * e);
        int f = 0;
        if (abs(n.x - gradientNoise(p)) > 1e-5) f |= 1;
        if (length(n.yzw - fd) > 0.02 * (1.0 + length(fd))) f |= 2;
        return f;""", {}),
    ("curlNoise 3D is divergence-free", """
        vec3 p = (a.xyz - 0.5) * 20.0;
        float e = 2e-3;
        vec3 dx = curlNoise(p + vec3(e, 0.0, 0.0)) - curlNoise(p - vec3(e, 0.0, 0.0));
        vec3 dy = curlNoise(p + vec3(0.0, e, 0.0)) - curlNoise(p - vec3(0.0, e, 0.0));
        vec3 dz = curlNoise(p + vec3(0.0, 0.0, e)) - curlNoise(p - vec3(0.0, 0.0, e));
        float div = (dx.x + dy.y + dz.z) / (2.0 * e);
        float scale = (abs(dx.x) + abs(dy.y) + abs(dz.z)) / (2.0 * e);   // what a non-solenoidal field would show
        vec3 c = curlNoise(p);
        int f = 0;
        if (abs(div) > 0.01 * scale + 0.02) f |= 1;
        if (isnan(c.x + c.y + c.z) || length(c) > 20.0) f |= 2;
        return f;""", {}),
    ("turbulence and billowFbm stay in [0,1]", """
        vec2 p = (a.xy - 0.5) * 100.0;
        vec3 q = (b.xyz - 0.5) * 40.0;
        float t2 = turbulence(p, 6), t3 = turbulence(q, 5);
        float b2 = billowFbm(p, 6), b3 = billowFbm(q, 5);
        int f = 0;
        if (isnan(t2) || t2 < 0.0 || t2 > 1.0) f |= 1;
        if (isnan(t3) || t3 < 0.0 || t3 > 1.0) f |= 2;
        if (isnan(b2) || b2 < 0.0 || b2 > 1.0) f |= 4;
        if (isnan(b3) || b3 < 0.0 || b3 > 1.0) f |= 8;
        return f;""", {}),
    ("hybridTerrainHeight: finite bounded output and safe octave limits", """
        vec2 p = (a.xy - 0.5) * 80.0;
        int count = 1 + int(b.x * 12.0);
        float h = hybridTerrainHeight(p, count);
        float low = hybridTerrainHeight(p, 0);
        float high = hybridTerrainHeight(p, 99);
        int f = 0;
        if (isnan(h) || isinf(h) || h < 0.0 || h > 1.0) f |= 1;
        if (isnan(low) || abs(low - hybridTerrainHeight(p, 1)) > 1e-6) f |= 2;
        if (isnan(high) || abs(high - hybridTerrainHeight(p, 12)) > 1e-6) f |= 4;
        return f;""", {}),
    ("noise and fbm ranges", """
        vec2 p = (a.xy - 0.5) * 200.0;
        vec3 q = (a.xyz - 0.5) * 50.0;
        int f = 0;
        float v = fbm(p, 6);
        if (isnan(v) || abs(v) > 1.5) f |= 1;
        float g = gradientNoise(q);
        if (isnan(g) || abs(g) > 1.2) f |= 2;
        float vn = valueNoise(q);
        if (vn < -1e-5 || vn > 1.0 + 1e-5) f |= 4;
        float er = erodedFbm(p, 8);
        if (isnan(er) || er < -1.5 || er > 1.5) f |= 8;
        return f;""", {}),
    ("voronoi: F1 <= F2, border distance non-negative", """
        vec2 p = (a.xy - 0.5) * 50.0;
        vec4 v = voronoi(p, 1.0);
        vec3 e = voronoiBorder(p, 1.0);
        int f = 0;
        if (v.x > v.y + 1e-5) f |= 1;
        if (e.x < -1e-4 || e.x > 1.0) f |= 2;
        if (abs(length(e.yz) - v.x) > 1e-3) f |= 4;   // both agree on the nearest point
        return f;""", {}),
    ("triangle tile weights reconstruct points on both sides of cell diagonals", """
        vec2 p = (a.xy - 0.5) * 64.0;
        mat3 tile = triangleTileWeights(p);
        vec2 reconstructed = vec2(0.0);
        float sum = 0.0;
        for (int i = 0; i < 3; i++) {
            vec3 v = tile[i];
            if (v.z < -1e-6 || any(notEqual(v.xy, floor(v.xy)))) return 1;
            reconstructed += v.z * vec2(v.x + 0.5 * v.y, 0.5 * sqrt(3.0) * v.y);
            sum += v.z;
        }
        if (abs(sum - 1.0) > 1e-5 || length(reconstructed - p) > 1e-4) return 2;
        return 0;""", {}),
    ("hexGrid ids are integers and local stays inside the hexagon", """
        vec2 p = (a.xy - 0.5) * 60.0;
        vec4 h = hexGrid(p);
        int f = 0;
        if (any(greaterThan(abs(h.zw - floor(h.zw + 0.5)), vec2(1e-3)))) f |= 1;
        if (hexEdgeDistance(h.xy) < -1e-4) f |= 2;
        return f;""", {}),
    ("hexInteriorWindow vanishes at hex edges, hits 1 at center and stays in [0,1]", """
        vec2 p = (a.xy - 0.5) * 30.0;
        vec4 h = hexGrid(p);
        float margin = 0.05 + 0.35 * b.x;
        float w = hexInteriorWindow(h.xy, margin);
        int f = 0;
        if (isnan(w) || w < 0.0 || w > 1.0) f |= 1;
        if (abs(hexInteriorWindow(vec2(0.0), margin) - 1.0) > 1e-5) f |= 2;
        if (hexInteriorWindow(vec2(0.5, 0.0), margin) != 0.0) f |= 4;
        if (hexInteriorWindow(vec2(0.25, 0.4330127), margin) != 0.0) f |= 8;
        return f;""", {}),
    ("channelCrossSection matches endpoints, zero endpoint slope and analytic derivative", """
        float fw = 0.2 + 0.8 * a.x;
        float hw = fw + 0.5 + 3.0 * a.y;
        float bed = -1.2 + 0.6 * a.z;
        float bank = 0.2 + 1.2 * a.w;
        float d = (hw + 0.6) * b.x;
        vec2 cs = channelCrossSection(d, fw, hw, bed, bank);
        float e = 1e-3;
        float fd = (channelCrossSection(d + e, fw, hw, bed, bank).x - channelCrossSection(max(0.0, d - e), fw, hw, bed, bank).x) / (d > e ? 2.0 * e : (d + e));
        int f = 0;
        if (isnan(cs.x) || isnan(cs.y) || cs.x < bed - 1e-5 || cs.x > bank + 1e-5) f |= 1;
        if (abs(channelCrossSection(0.0, fw, hw, bed, bank).x - bed) > 1e-5 || channelCrossSection(0.0, fw, hw, bed, bank).y != 0.0) f |= 2;
        if (abs(channelCrossSection(hw, fw, hw, bed, bank).x - bank) > 1e-5 || channelCrossSection(hw, fw, hw, bed, bank).y != 0.0) f |= 4;
        if (d > fw + 0.02 && d < hw - 0.02 && abs(cs.y - fd) > 0.02 * (1.0 + abs(fd))) f |= 8;
        return f;""", {}),
    ("shorelineWaveMask vanishes on dry land, stays bounded and filters subpixel waves", """
        float sd = a.x * 8.0;
        float depth = 0.01 + a.y * 2.0;
        float wl = 0.3 + b.x * 2.0;
        vec2 m = shorelineWaveMask(sd, depth, b.y * 10.0, wl, 0.01);
        vec2 dry = shorelineWaveMask(sd, -0.05 * a.z, b.y * 10.0, wl, 0.01);
        vec2 farFp = shorelineWaveMask(sd, depth, b.y * 10.0, wl, wl * 2.0);
        int f = 0;
        if (any(isnan(m)) || m.y < 0.0 || m.y > 1.0) f |= 1;
        if (any(notEqual(dry, vec2(0.0)))) f |= 2;
        if (abs(farFp.x) > 1e-6) f |= 4;
        return f;""", {}),
    ("smooth unions never exceed min and match it far apart", """
        float x = (a.x - 0.5) * 4.0, y = (a.y - 0.5) * 4.0, k = 0.05 + a.z;
        int f = 0;
        if (smin(x, y, k) > min(x, y) + 1e-6 || sminCubic(x, y, k) > min(x, y) + 1e-6) f |= 1;
        if (abs(x - y) >= k && (abs(smin(x, y, k) - min(x, y)) > 1e-6 || abs(sminCubic(x, y, k) - min(x, y)) > 1e-6)) f |= 2;
        if (min(x, y) - smin(x, y, k) > 0.25 * k + 1e-6) f |= 4;
        if (abs(sminBlend(x, y, k).x - smin(x, y, k)) > 1e-6) f |= 8;
        return f;""", {}),
    ("domain transforms preserve distances", """
        vec2 p = (a.xy - 0.5) * 4.0;
        vec3 q = (b.xyz - 0.5) * 4.0;
        int f = 0;
        if (abs(length(domPolar(p, 7.0)) - length(p)) > 1e-4) f |= 1;
        if (abs(length(domFold(q, normalize(vec3(1.0, 2.0, -1.0)))) - length(q)) > 1e-4) f |= 2;
        if (abs(length(domTwist(q, 2.0)) - length(q)) > 1e-4) f |= 4;
        vec2 r = domRepeat(p, vec2(0.7));
        if (any(greaterThan(abs(r), vec2(0.35 + 1e-4)))) f |= 8;
        return f;""", {}),
    ("domPolarPair matches a search over every sector", """
        vec2 p = (a.xy - 0.5) * 2.4;
        const float n = 7.0;
        float best = 1e10;   // tilted petals of varying length, one per sector
        for (int k = 0; k < 7; k++) {
            vec2 q = rot2(-0.35) * (domPolarSector(p, float(k), n) - vec2(0.2, 0.0));
            best = min(best, sdUnevenCapsule(q.yx, 0.06, 0.02, 0.3 + 0.35 * hash11(float(k))));
        }
        vec2 ids = domPolarPair(p, n);
        float pair = 1e10;
        for (int i = 0; i < 2; i++) {
            float k = (i == 0) ? ids.x : ids.y;
            vec2 q = rot2(-0.35) * (domPolarSector(p, k, n) - vec2(0.2, 0.0));
            pair = min(pair, sdUnevenCapsule(q.yx, 0.06, 0.02, 0.3 + 0.35 * hash11(k)));
        }
        float gap = mod(ids.y - ids.x + n, n);
        int f = 0;
        if (abs(pair - best) > 1e-6) f |= 1;
        if (ids.x != domPolarId(p, n)) f |= 2;
        if (length(domPolarSector(p, ids.x, n) - domPolar(p, n)) > 1e-4) f |= 4;
        if (gap != 1.0 && gap != n - 1.0) f |= 8;
        return f;""", {}),
    ("intersectors agree with SDFs", """
        vec3 ro = (a.xyz - 0.5) * 6.0;
        vec3 rd = normalize(b.xyz - 0.5 + 1e-4);
        int f = 0;
        vec2 ts = iSphere(ro, rd, vec3(0.2, -0.1, 0.3), 0.8);
        if (ts.x > 0.0 && abs(sdSphere(ro + rd * ts.x - vec3(0.2, -0.1, 0.3), 0.8)) > 1e-3) f |= 1;
        vec2 tb = iBox(ro, rd, vec3(0.7, 0.4, 0.5));
        if (tb.x > 0.0 && abs(sdBox(ro + rd * tb.x, vec3(0.7, 0.4, 0.5))) > 1e-3) f |= 2;
        float tp = iPlane(ro, rd, normalize(vec3(0.2, 1.0, 0.1)), 0.3);
        if (tp > 0.0 && abs(sdPlane(ro + rd * tp, normalize(vec3(0.2, 1.0, 0.1)), 0.3)) > 1e-3) f |= 4;
        return f;""", {}),
    ("cameraMatrix is orthonormal", """
        vec3 ro = (a.xyz - 0.5) * 10.0;
        vec3 ta = ro + normalize(b.xyz - 0.5 + 1e-3) * (0.5 + 5.0 * a.w);
        mat3 m = cameraMatrix(ro, ta, (b.w - 0.5) * 2.0);
        mat3 i = transpose(m) * m;
        int f = 0;
        if (abs(i[0][0] - 1.0) + abs(i[1][1] - 1.0) + abs(i[2][2] - 1.0) + abs(i[0][1]) + abs(i[0][2]) + abs(i[1][2]) > 1e-3) f |= 1;
        return f;""", {"1": 0.002}),   # degenerate when looking straight up/down
    ("temporal projection/reprojection round-trip", """
        vec3 ro = (a.xyz - 0.5) * 6.0;
        vec3 fwd = normalize(b.xyz - 0.5 + vec3(0.0, 0.0, 1e-3));
        if (abs(fwd.y) > 0.95) fwd = normalize(vec3(fwd.x, 0.2, fwd.z + 0.3));
        mat3 cam = cameraMatrix(ro, ro + fwd * 3.0, 0.0);
        float focal = 1.2 + 1.5 * a.w;
        float aspect = 1.2 + 0.8 * b.w;
        vec3 p = ro + cam * vec3((a.xy - 0.5) * 1.4, 0.4 + 8.0 * b.z);
        vec3 proj = temporalProjectUV(p, ro, cam, focal, aspect);
        vec3 back = temporalUnprojectZ(proj.xy, proj.z, ro, cam, focal, aspect);
        int f = 0;
        if (proj.z <= 0.0) f |= 1;
        if (length(back - p) > 1e-3) f |= 2;
        vec3 behind = ro - cam[2] * (0.2 + a.w);
        if (temporalProjectUV(behind, ro, cam, focal, aspect).z > 0.0) f |= 4;
        return f;""", {}),
    ("virtual reflection hit preserves planar reflection symmetry", """
        vec3 ro = vec3((a.xy - 0.5) * 4.0, 1.0 + 3.0 * a.z);
        vec3 hit = vec3((b.xy - 0.5) * 4.0, (a.w - 0.5) * 2.0);
        vec3 n = normalize(vec3(a.x - 0.5, 1.0 + b.z, b.y - 0.5));
        float reflLen = 0.2 + 6.0 * b.w;
        vec3 v = normalize(hit - ro);
        vec3 rDir = reflect(v, n);
        vec3 reflPos = hit + rDir * reflLen;
        vec3 virt = temporalVirtualReflectionHit(ro, hit, reflLen);
        vec3 mirrored = reflPos - 2.0 * dot(reflPos - hit, n) * n;
        int f = 0;
        if (length(virt - mirrored) > 2e-4) f |= 1;
        if (abs(length(virt - hit) - reflLen) > 2e-4) f |= 2;
        if (length(temporalVirtualReflectionHit(ro, hit, 0.0) - hit) > 1e-5) f |= 4;
        if (temporalReflectionValid(0.2, reflLen, 0.05) || !temporalReflectionValid(0.01, reflLen, 0.05)) f |= 8;
        return f;""", {}),
    ("temporal history weight and age bounds", """
        float prevAge = a.x * 80.0;
        float maxAge = 8.0 + 32.0 * a.y;
        float minAlpha = clamp(a.z * 0.5, 0.01, 0.9);
        bool valid = b.x > 0.3;
        bool reset = b.y > 0.7;
        float age = temporalHistoryAge(prevAge, valid, reset, maxAge);
        float w = temporalBlendWeight(age, minAlpha, valid, reset);
        int f = 0;
        if (isnan(age) || age < 1.0 || age > maxAge + 1e-5) f |= 1;
        if (isnan(w) || w < minAlpha - 1e-5 || w > 1.0 + 1e-5) f |= 2;
        if ((reset || !valid) && (age != 1.0 || w != 1.0)) f |= 4;
        vec3 hdr = b.xyz * 8.0;
        vec3 rec = temporalToneExpand(temporalToneCompress(hdr));
        if (length(rec - hdr) > 2e-4) f |= 8;
        return f;""", {}),
    ("temporal depth validity and feature rejection", """
        float d = 0.5 + 25.0 * a.x;
        float rel = 0.08, absT = 0.05;
        int f = 0;
        if (!temporalDepthValid(d, d * 1.02, rel, absT)) f |= 1;
        if (temporalDepthValid(d, d * 1.4 + 0.5, rel, absT)) f |= 2;
        if (temporalDepthValid(d, -1.0, rel, absT) || temporalDepthValid(-1.0, d, rel, absT)) f |= 4;
        if (!temporalDepthValid(-1.0, -1.0, rel, absT)) f |= 8;
        if (!temporalFeatureValid(2.0, 2.0) || temporalFeatureValid(2.0, 3.0)) f |= 16;
        if (!temporalInBounds(vec2(0.5)) || temporalInBounds(vec2(-0.01, 0.5)) || temporalInBounds(vec2(1.01, 0.5))) f |= 32;
        return f;""", {}),
    ("real SH L=0..3 satisfies the spherical harmonic addition theorem", """
        vec3 u = normalize(a.xyz * 2.0 - 1.0 + 1e-4);
        vec3 v = normalize(b.xyz * 2.0 - 1.0 + 1e-4);
        float c = dot(u, v);
        vec4 u0, u1, u3a, v0, v1, v3a;
        float u2, v2;
        vec3 u3b, v3b;
        shBasisL2(u, u0, u1, u2);
        shBasisL2(v, v0, v1, v2);
        shBasisL3(u, u3a, u3b);
        shBasisL3(v, v3a, v3b);
        float inv4pi = 1.0 / (4.0 * PI);
        int f = 0;
        if (abs(u0.x * v0.x - inv4pi) > 1e-5) f |= 1;
        if (abs(dot(u0.yzw, v0.yzw) - 3.0 * inv4pi * c) > 1e-4) f |= 2;
        if (abs(dot(u1, v1) + u2 * v2 - 5.0 * inv4pi * 0.5 * (3.0 * c * c - 1.0)) > 1e-4) f |= 4;
        if (abs(dot(u3a, v3a) + dot(u3b, v3b) - 7.0 * inv4pi * 0.5 * (5.0 * c * c * c - 3.0 * c)) > 2e-4) f |= 8;
        return f;""", {}),
    ("SH Lambert projection, windowing and thin-leaf Beer transmittance invariants", """
        vec3 n = normalize(a.xyz * 2.0 - 1.0 + 1e-4);
        vec4 c0, c1;
        float c2;
        shProjectLambertL2(n, c0, c1, c2);
        float atN = shEvalL2(n, c0, c1, c2);
        float atOpp = shEvalL2(-n, c0, c1, c2);
        float win1 = shEvalL2Windowed(n, c0, c1, c2, 1.0);
        float win0 = shEvalL2Windowed(n, c0, c1, c2, 0.0);
        float eval3 = shEvalL3(n, c0, c1, c2, vec4(0.0), vec3(0.0));
        vec3 baseT = vec3(0.16, 0.42, 0.045);
        vec3 absR = vec3(1.6, 1.2, 2.2);
        vec3 t0 = leafBeerTransmittance(baseT, absR, 0.0);
        vec3 tA = leafBeerTransmittance(baseT, absR, b.x * 0.5);
        vec3 tB = leafBeerTransmittance(baseT, absR, b.x * 0.5 + 0.5 * b.y);
        vec3 frontSel = shThinLeafTransfer(vec3(-0.2, 0.4, 0.1), vec3(0.5, 0.3, 0.2), true, 0.0);
        vec3 backSel = shThinLeafTransfer(vec3(-0.2, 0.4, 0.1), vec3(0.5, 0.3, 0.2), false, 0.0);
        int f = 0;
        if (abs(atN - 1.0625) > 2e-4 || abs(atOpp - 0.0625) > 2e-4) f |= 1;
        if (abs(win1 - atN) > 1e-5 || abs(eval3 - atN) > 1e-5 || win0 >= atN) f |= 2;
        if (length(t0 - baseT) > 1e-6 || any(greaterThan(tB, tA + 1e-6)) || any(lessThan(tB, vec3(0.0)))) f |= 4;
        if (frontSel.x != 0.0 || abs(frontSel.y - 0.4) > 1e-6 || length(backSel - vec3(0.5, 0.3, 0.2)) > 1e-6) f |= 8;
        return f;""", {}),
    ("foliage toroidal texel wrap and world window bijection", """
        ivec2 dim = ivec2(128, 128);
        ivec2 origin = ivec2(floor((a.xy - 0.5) * 1000.0));
        ivec2 texel = ivec2(floor(b.xy * vec2(dim)));
        ivec2 worldCell = foliageCellToWorld(texel, origin, dim);
        ivec2 teleportOrigin = origin + ivec2(dim.x, 0);
        int f = 0;
        if (!foliageCellInWindow(worldCell, origin, dim)) f |= 1;
        if (any(notEqual(foliageToroidalTexel(worldCell, dim), texel))) f |= 2;
        if (foliageCellInWindow(worldCell, teleportOrigin, dim)) f |= 4;
        return f;""", {}),
    ("foliage velocity packing round-trips and maps zero exactly", """
        float maxSpeed = 6.0;
        vec2 v = (a.xy * 2.0 - 1.0) * maxSpeed;
        vec2 u = foliageUnpackVelocity(foliagePackVelocity(v, maxSpeed), maxSpeed);
        vec2 z = foliageUnpackVelocity(0.0, maxSpeed);
        int f = 0;
        if (length(u - v) > 0.01) f |= 1;
        if (length(z) > 1e-6 || foliagePackVelocity(vec2(0.0), maxSpeed) != 0.0) f |= 2;
        return f;""", {}),
    ("foliage contact step recovers monotonically under critical damping", """
        vec2 d0 = (a.xy - 0.5) * 1.0;
        vec4 s0 = vec4(d0, a.z, 0.0);
        vec4 s1 = foliageContactStep(s0, vec2(0.0), 0.0, 0.0, 1.0 / 60.0, 3.2, 0.95, 0.6, 6.0);
        vec4 z0 = foliageContactStep(vec4(0.0), vec2(0.0), 0.0, 0.0, 1.0 / 60.0, 3.2, 0.95, 0.6, 6.0);
        int f = 0;
        if (dot(s1.rg, d0) < -1e-6 || length(s1.rg) > length(d0) + 1e-5) f |= 1;
        if (s1.b > s0.b + 1e-5 || s1.b < 0.0) f |= 2;
        if (any(notEqual(z0, vec4(0.0)))) f |= 4;
        return f;""", {}),
    ("foliage rest point inverts deformation and preserves anchor", """
        vec3 anchor = vec3(0.2, 0.0, -0.3);
        vec3 bendDir = normalize(vec3(a.x - 0.5, 0.0, a.y - 0.5) + vec3(0.01, 0.0, 0.0));
        mat3 frame = foliageWindFrame(vec3(0.0, 1.0, 0.0), bendDir);
        float span = 0.5;
        vec2 pose = vec2(0.35 * b.x, (b.y - 0.5) * 0.8);
        float flatten = b.z;
        vec3 p = anchor + vec3((a.z - 0.5) * 0.2, 0.05 + 0.45 * a.w, (b.w - 0.5) * 0.2);
        vec3 def = foliageDeformPoint(p, anchor, frame, span, pose, flatten);
        vec3 rest = foliageRestPoint(def, anchor, frame, span, pose, flatten);
        vec3 base = anchor - vec3(0.0, 0.1, 0.0);
        int f = 0;
        if (length(rest - p) > 2e-4) f |= 1;
        if (length(foliageDeformPoint(base, anchor, frame, span, pose, flatten) - base) > 1e-5) f |= 2;
        return f;""", {}),
    ("foliage cover normal and AO stay bounded across LOD", """
        vec3 gn = normalize(vec3(a.x - 0.5, 1.2, a.y - 0.5));
        vec2 disp = (b.xy - 0.5) * 1.1;
        float w = a.z, minAO = 0.4;
        vec3 cn = foliageCoverNormal(gn, disp, w, 1.35);
        float ao = foliageCoverAO(w, minAO);
        int f = 0;
        if (abs(length(cn) - 1.0) > 1e-4) f |= 1;
        if (ao < minAO - 1e-5 || ao > 1.0 + 1e-5) f |= 2;
        if (length(foliageCoverNormal(gn, vec2(0.0), w, 1.35) - gn) > 1e-5) f |= 4;
        return f;""", {}),
    ("closestPointOnTriangle and udTriangle match and stay on the triangle", """
        vec3 p = (a.xyz - 0.5) * 3.0;
        vec3 ta = vec3(-0.6, -0.3, 0.2), tb = vec3(0.7, -0.2, -0.3), tc = vec3(0.1, 0.6, 0.25);
        vec3 q = closestPointOnTriangle(p, ta, tb, tc);
        float d = udTriangle(p, ta, tb, tc);
        vec3 cen = (ta + tb + tc) / 3.0;
        vec3 n = normalize(cross(tb - ta, tc - ta));
        vec3 ab = tb - ta, ac = tc - ta, aq = q - ta;
        float d00 = dot(ab, ab), d01 = dot(ab, ac), d11 = dot(ac, ac);
        float d20 = dot(aq, ab), d21 = dot(aq, ac);
        float denom = d00 * d11 - d01 * d01;
        float v = (d11 * d20 - d01 * d21) / denom;
        float w = (d00 * d21 - d01 * d20) / denom;
        float u = 1.0 - v - w;
        int f = 0;
        if (isnan(d) || abs(d - length(p - q)) > 1e-5) f |= 1;
        if (abs(dot(q - ta, n)) > 1e-4 || u < -1e-4 || v < -1e-4 || w < -1e-4) f |= 2;
        if (d > min(min(length(p - ta), length(p - tb)), min(length(p - tc), length(p - cen))) + 1e-4) f |= 4;
        vec3 qDeg = closestPointOnTriangle(p, ta, ta, ta);
        if (any(isnan(qDeg)) || length(qDeg - ta) > 1e-5) f |= 8;
        return f;""", {}),
    ("triangleSolidAngle winding number is 1 inside and 0 outside a closed octahedron", """
        vec3 p = (a.xyz - 0.5) * 2.4;
        float r = 0.8;
        float l1 = abs(p.x) + abs(p.y) + abs(p.z);
        vec3 xp = vec3(r, 0.0, 0.0), xn = vec3(-r, 0.0, 0.0);
        vec3 yp = vec3(0.0, r, 0.0), yn = vec3(0.0, -r, 0.0);
        vec3 zp = vec3(0.0, 0.0, r), zn = vec3(0.0, 0.0, -r);
        float w = 0.0;
        w += triangleSolidAngle(p, xp, yp, zp);
        w += triangleSolidAngle(p, yp, xn, zp);
        w += triangleSolidAngle(p, xn, yn, zp);
        w += triangleSolidAngle(p, yn, xp, zp);
        w += triangleSolidAngle(p, yp, xp, zn);
        w += triangleSolidAngle(p, xn, yp, zn);
        w += triangleSolidAngle(p, yn, xn, zn);
        w += triangleSolidAngle(p, xp, yn, zn);
        w /= (4.0 * PI);
        int f = 0;
        if (isnan(w) || isinf(w)) f |= 1;
        if (l1 < r - 0.03 && abs(w - 1.0) > 1e-3) f |= 2;
        if (l1 > r + 0.03 && abs(w) > 1e-3) f |= 4;
        return f;""", {}),
    ("sdfAtlasWorldToVoxel and sdfAtlasSliceUV stay within tile texel centers", """
        vec3 bMin = vec3(-1.2, -0.8, -1.0), bMax = vec3(1.1, 1.3, 0.9);
        vec3 dims = vec3(64.0, 64.0, 64.0);
        vec3 p = mix(bMin - 0.4, bMax + 0.4, a.xyz);
        vec3 vc = sdfAtlasWorldToVoxel(p, bMin, bMax, dims);
        float sliceIdx = floor(b.x * 64.0);
        vec2 atlasSize = vec2(512.0, 512.0);
        vec2 uv = sdfAtlasSliceUV(vc.xy, sliceIdx, dims.xy, 8.0, atlasSize);
        vec2 px = uv * atlasSize;
        vec2 tileOrigin = vec2(mod(sliceIdx, 8.0) * 64.0, floor(sliceIdx / 8.0) * 64.0);
        vec2 localPx = px - tileOrigin;
        int f = 0;
        if (any(lessThan(vc, vec3(-1e-5))) || any(greaterThan(vc, dims - 1.0 + 1e-5))) f |= 1;
        if (length(sdfAtlasWorldToVoxel(bMin, bMin, bMax, dims)) > 1e-5) f |= 2;
        if (length(sdfAtlasWorldToVoxel(bMax, bMin, bMax, dims) - (dims - 1.0)) > 1e-4) f |= 4;
        if (any(lessThan(localPx, vec2(0.5 - 1e-4))) || any(greaterThan(localPx, vec2(63.5 + 1e-4)))) f |= 8;
        return f;""", {}),
    ("sdfConservativeStep stays positive, never oversteps, and caps narrow-band steps", """
        float d = (a.x - 0.1) * 0.6;
        float scale = 0.4 + 0.6 * a.y;
        float h = 0.01 + 0.09 * a.z;
        float eps = 1e-5 + 1e-4 * b.x;
        float st = sdfConservativeStep(d, scale, h, eps);
        int f = 0;
        if (isnan(st) || st < 0.0) f |= 1;
        if (d <= eps && st != 0.0) f |= 2;
        if (d > eps && (st <= 0.0 || st > d + 1e-6)) f |= 4;
        if (d > eps && d < 1.5 * h && st > 0.35 * h + 1e-6) f |= 8;
        return f;""", {}),
    ("jfaDistance2D scales exact Euclidean distance, preserves sign and sentinel", """
        vec2 p = a.xy * 256.0;
        vec2 seed = b.xy * 256.0;
        float pxSize = 0.002 + 0.02 * a.z;
        float s = (b.z > 0.5) ? 1.0 : -1.0;
        float d = jfaDistance2D(p, vec4(seed, 1.0, s), pxSize);
        float expected = s * length(p - seed) * pxSize;
        int f = 0;
        if (isnan(d) || abs(d - expected) > 1e-5) f |= 1;
        if (jfaDistance2D(p, vec4(seed, 0.0, s), pxSize) < 1e5) f |= 2;
        if (abs(jfaDistance2D(p, vec4(seed, 1.0, -s), pxSize) + d) > 1e-5) f |= 4;
        return f;""", {}),
    ("splatCov3D is symmetric and preserves directional variances", """
        vec3 axis = normalize(a.xyz - 0.5 + vec3(0.0, 1e-3, 0.0));
        float sAlong = 0.05 + 0.5 * b.x;
        float sAcross = 0.002 + 0.04 * b.y;
        mat3 C = splatCov3D(axis, sAlong, sAcross);
        vec3 ortho = normalize(cross(axis, abs(axis.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
        int f = 0;
        if (abs(C[0][1] - C[1][0]) + abs(C[0][2] - C[2][0]) + abs(C[1][2] - C[2][1]) > 1e-6) f |= 1;
        if (abs(dot(axis, C * axis) - sAlong * sAlong) > 1e-5) f |= 2;
        if (abs(dot(ortho, C * ortho) - sAcross * sAcross) > 1e-5) f |= 4;
        mat3 B = cameraMatrix(vec3(0.0), axis, b.z * 6.0);
        vec3 sig = vec3(0.02 + 0.2 * a.w, 0.01 + 0.1 * b.w, 0.03 + 0.3 * b.x);
        mat3 C2 = splatCov3D(B, sig);
        vec3 dir = normalize(b.xyz - 0.5 + 1e-3);
        float q = dot(dir, C2 * dir);
        float lo = min(sig.x, min(sig.y, sig.z));
        float hi = max(sig.x, max(sig.y, sig.z));
        if (q < lo * lo - 1e-5 || q > hi * hi + 1e-5) f |= 8;
        return f;""", {}),
    ("splatEigenvalues2D and splatValidCov2D check trace, det, and reject invalid covariances", """
        float ang = a.x * TAU;
        vec2 e0 = vec2(cos(ang), sin(ang));
        vec2 e1 = vec2(-e0.y, e0.x);
        float l0 = 0.01 + 12.0 * a.y;
        float l1 = 0.005 + 8.0 * a.z;
        mat2 M = outerProduct(e0, e0) * l0 + outerProduct(e1, e1) * l1;
        vec3 cov = vec3(M[0][0], M[0][1], M[1][1]);
        vec2 lam = splatEigenvalues2D(cov);
        int f = 0;
        if (lam.x < lam.y - 1e-5) f |= 1;
        if (abs((lam.x + lam.y) - (cov.x + cov.z)) > 1e-4) f |= 2;
        if (abs(lam.x * lam.y - (cov.x * cov.z - cov.y * cov.y)) > 1e-3) f |= 4;
        if (!splatValidCov2D(cov, 100.0)) f |= 8;
        if (splatValidCov2D(vec3(1.0, 2.0, 1.0), 100.0)) f |= 16;   // indefinite (det = -3)
        if (splatValidCov2D(vec3(500.0, 0.0, 1.0), 100.0)) f |= 32; // exceeds maxVarPx
        return f;""", {}),
    ("splatClampFootprint conserves 2D Gaussian integral and inverts clamped covariance", """
        float ang = a.x * TAU;
        vec2 e0 = vec2(cos(ang), sin(ang));
        vec2 e1 = vec2(-e0.y, e0.x);
        float l0 = 0.02 + 25.0 * a.y * a.y;
        float l1 = 0.0005 + 0.5 * a.z * a.z;
        mat2 M = outerProduct(e0, e0) * l0 + outerProduct(e1, e1) * l1;
        vec3 cov = vec3(M[0][0], M[0][1], M[1][1]);
        float minVar = 0.25;
        float comp = 0.0;
        vec4 clamped = splatClampFootprint(cov, minVar, 1e4, comp);
        vec3 covF = cov + vec3(minVar, 0.0, minVar);
        vec2 lamRaw = splatEigenvalues2D(cov);
        vec2 lamF = splatEigenvalues2D(covF);
        mat2 A = mat2(covF.x, covF.y, covF.y, covF.z);
        mat2 B = mat2(clamped.x, clamped.y, clamped.y, clamped.z);
        mat2 prod = A * B;
        int f = 0;
        if (comp <= 0.0 || comp > 1.0 + 1e-5) f |= 1;
        if (lamF.y < minVar - 1e-5) f |= 2;
        if (abs(comp * sqrt(lamF.x * lamF.y) - sqrt(lamRaw.x * lamRaw.y)) > 1e-4) f |= 4;
        if (abs(prod[0][0] - 1.0) + abs(prod[1][1] - 1.0) + abs(prod[0][1]) + abs(prod[1][0]) > 2e-3) f |= 8;
        return f;""", {}),
    ("splatProject2D rejects near-plane crossings and bounds valid subpixel projections", """
        vec3 ro = vec3(0.0, 0.0, 2.0);
        mat3 cam = cameraMatrix(ro, vec3(0.0), 0.0);
        float focal = 1.8;
        vec2 res = vec2(640.0, 360.0);
        float nearZ = 0.15;
        float nearFade = 0.08;
        float minVar = 0.25;
        float maxRad = 220.0;
        vec3 axis = normalize(a.xyz - 0.5 + vec3(0.0, 1.0, 0.0));
        mat3 cov3D = splatCov3D(axis, 0.03, 0.002);
        vec2 cPx; vec3 conic; float rPx, zV, op;
        int f = 0;
        // Behind camera or inside near plane must always reject cleanly without exploding.
        vec3 pNear = ro + cam[2] * (nearZ * (0.1 + 0.89 * b.x));
        if (splatProject2D(pNear, cov3D, ro, cam, focal, res, nearZ, nearFade, minVar, maxRad, cPx, conic, rPx, zV, op)) f |= 1;
        if (op != 0.0 || rPx != 0.0) f |= 2;
        vec3 pBack = ro - cam[2] * (0.2 + 2.0 * b.y);
        if (splatProject2D(pBack, cov3D, ro, cam, focal, res, nearZ, nearFade, minVar, maxRad, cPx, conic, rPx, zV, op)) f |= 4;
        // Valid point well in front of near plane must project finitely with clamped footprint.
        vec3 pValid = vec3((b.z - 0.5) * 0.4, (b.w - 0.5) * 0.4, 0.5 - 1.2 * a.w);
        bool ok = splatProject2D(pValid, cov3D, ro, cam, focal, res, nearZ, nearFade, minVar, maxRad, cPx, conic, rPx, zV, op);
        if (!ok || zV <= nearZ || op <= 0.0 || op > 1.0) f |= 8;
        if (rPx < 3.0 * sqrt(minVar) - 1e-4 || rPx > maxRad + 1e-3) f |= 16;
        if (abs(splatEval2D(vec2(0.0), conic) - 1.0) > 1e-5 || splatEval2D(vec2(rPx + 1.0, 0.0), conic) != 0.0) f |= 32;
        return f;""", {}),
]
