//! sdf3d: 3D signed distance primitives. Each one is centered at the origin unless noted. Move or rotate the
//! point before calling (sdBox(p - center, size)), never the result.
//! Exactness tags:
//!   @exact  true Euclidean distance inside and outside (safe for smooth blending, AO, soft shadows, offsets)
//!   @bound  never overestimates (Lipschitz <= 1), so raymarching is safe, but offsets and blends are less accurate
//!   @approx exact zero set but may overestimate in places (see the function's note for the safe stepScale)
//! Formulas follow Inigo Quilez's distance-function catalog (https://iquilezles.org/articles/distfunctions/).
//! Implementations here are original and checked by tests/ (sign, Lipschitz bound, eikonal).

/// Sphere of radius r.
/// @exact
/// @use heads, eyes, fruit, planets, bubbles, joints
float sdSphere(vec3 p, float r) { return length(p) - r; }

/// Axis-aligned box with half-extents b.
/// @exact
/// @use buildings, crates, bricks, pedestals, furniture
float sdBox(vec3 p, vec3 b) {
    vec3 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}

/// Box with rounded edges. The outer size stays b; r is the edge radius (r <= min(b)).
/// @exact
/// @use toys, product shots, soft architecture, dice, phone-like slabs
float sdRoundBox(vec3 p, vec3 b, float r) {
    vec3 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}

/// Wireframe box: edges of a box with half-extents b and edge thickness e.
/// @exact
/// @use scaffolding, cages, display frames, sci-fi structures
float sdBoxFrame(vec3 p, vec3 b, float e) {
    p = abs(p) - b;
    vec3 q = abs(p + e) - e;
    return min(min(
        length(max(vec3(p.x, q.y, q.z), 0.0)) + min(max(p.x, max(q.y, q.z)), 0.0),
        length(max(vec3(q.x, p.y, q.z), 0.0)) + min(max(q.x, max(p.y, q.z)), 0.0)),
        length(max(vec3(q.x, q.y, p.z), 0.0)) + min(max(q.x, max(q.y, p.z)), 0.0));
}

/// Torus in the XZ plane. t.x = major radius, t.y = tube radius.
/// @exact
/// @use rings, donuts, tires, halos, lifebuoys
float sdTorus(vec3 p, vec2 t) {
    vec2 q = vec2(length(p.xz) - t.x, p.y);
    return length(q) - t.y;
}

/// Partial torus (arc) in the XY plane, symmetric about +Y. sc = vec2(sin, cos) of the half-aperture angle,
/// ra = major radius, rb = tube radius.
/// @exact
/// @use horns, handles, eyebrows, arches, croissant shapes, magnets
float sdCappedTorus(vec3 p, vec2 sc, float ra, float rb) {
    p.x = abs(p.x);
    float k = (sc.y * p.x > sc.x * p.y) ? dot(p.xy, sc) : length(p.xy);
    return sqrt(max(dot(p, p) + ra * ra - 2.0 * ra * k, 0.0)) - rb;
}

/// Chain link: a torus stretched along Y by le. r1 = major radius, r2 = tube radius.
/// @exact
/// @use chains, rings, jewelry, fences
float sdLink(vec3 p, float le, float r1, float r2) {
    vec3 q = vec3(p.x, max(abs(p.y) - le, 0.0), p.z);
    return length(vec2(length(q.xy) - r1, q.z)) - r2;
}

/// Infinite plane through the origin offset by h along unit normal n: dot(p, n) + h.
/// @exact
/// @use ground, walls, water surface, clipping half-spaces
float sdPlane(vec3 p, vec3 n, float h) { return dot(p, n) + h; }

/// Capsule: segment a-b swept by radius r.
/// @exact
/// @use limbs, fingers, branches, hair strands, pills, bones
float sdCapsule(vec3 p, vec3 a, vec3 b, float r) {
    vec3 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h) - r;
}

/// Vertical capsule from y = 0 to y = h, radius r.
/// @exact
/// @use upright limbs, posts, bottles, candles
float sdVerticalCapsule(vec3 p, float h, float r) {
    p.y -= clamp(p.y, 0.0, h);
    return length(p) - r;
}

/// Vertical capped cylinder from y = -h to y = +h, radius r.
/// @exact
/// @use columns, cans, coins, logs, wheels (rotate first)
float sdCylinder(vec3 p, float h, float r) {
    vec2 d = abs(vec2(length(p.xz), p.y)) - vec2(r, h);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

/// Capped cone (frustum) from y = -h (radius r1) to y = +h (radius r2). Set r2 = 0 for a pointed cone.
/// Exact everywhere, including the base cap. Points below the base are outside.
/// @exact
/// @use trees, roofs, spikes, lampshades, volcanoes, party hats, vases
float sdCappedCone(vec3 p, float h, float r1, float r2) {
    vec2 q = vec2(length(p.xz), p.y);
    vec2 top = vec2(r2, h);
    vec2 side = vec2(r2 - r1, 2.0 * h);
    vec2 toCap = vec2(q.x - min(q.x, (q.y < 0.0) ? r1 : r2), abs(q.y) - h);
    vec2 toSide = q - top + side * clamp(dot(top - q, side) / dot2(side), 0.0, 1.0);
    float s = (toSide.x < 0.0 && toCap.y < 0.0) ? -1.0 : 1.0;
    return s * sqrt(min(dot2(toCap), dot2(toSide)));
}

/// Pointed cone with its base disk (radius r) at y = 0 and apex at y = h.
/// @exact
/// @use evergreen trees, spikes, horns, mountains, wizard hats
float sdCone(vec3 p, float h, float r) {
    return sdCappedCone(p - vec3(0.0, 0.5 * h, 0.0), 0.5 * h, r, 0.0);
}

/// Round cone: sphere r1 at y = 0 smoothly hulled with sphere r2 at y = h.
/// @exact
/// @use limbs, fingers, tree trunks, carrots, teardrops, tentacle segments
float sdRoundCone(vec3 p, float r1, float r2, float h) {
    float b = (r1 - r2) / h;
    float a = sqrt(1.0 - b * b);
    vec2 q = vec2(length(p.xz), p.y);
    float k = dot(q, vec2(-b, a));
    if (k < 0.0) return length(q) - r1;
    if (k > a * h) return length(q - vec2(0.0, h)) - r2;
    return dot(q, vec2(a, b)) - r1;
}

/// Ellipsoid with semi-axes r. A fast approximation: the zero set is exact and the field is a bound outside for
/// aspect ratios up to about 2:1. Inside, and for more stretched ellipsoids, the gradient exceeds 1 (measured: 2.5
/// at 4:1). March with stepScale 0.7-0.8 there, or build long shapes from sdCapsule / sdRoundCone instead.
/// @approx
/// @use heads, bodies, eggs, pebbles, leaves (flat), muscles, clouds of blobs
float sdEllipsoid(vec3 p, vec3 r) {
    float k0 = length(p / r);
    float k1 = length(p / (r * r));
    if (k1 < 1e-8) return -min(r.x, min(r.y, r.z));
    return k0 * (k0 - 1.0) / k1;
}

/// Hollow spherical cap (bowl) of radius r, cut by the plane y = h, with shell thickness t. The opening faces +Y.
/// @exact
/// @use bowls, cups, helmets, shells, satellite dishes, eye sockets
float sdCutHollowSphere(vec3 p, float r, float h, float t) {
    float w = sqrt(r * r - h * h);
    vec2 q = vec2(length(p.xz), p.y);
    return ((h * q.x < w * q.y) ? length(q - vec2(w, h)) : abs(length(q) - r)) - t;
}

/// Hexagonal prism along Z. h.x = inradius of the hexagon, h.y = half-length.
/// @exact
/// @use pencils, bolts, crystals, basalt columns, honeycomb cells
float sdHexPrism(vec3 p, vec2 h) {
    const vec3 k = vec3(-0.8660254, 0.5, 0.57735027);
    p = abs(p);
    p.xy -= 2.0 * min(dot(k.xy, p.xy), 0.0) * k.xy;
    vec2 d = vec2(length(p.xy - vec2(clamp(p.x, -k.z * h.x, k.z * h.x), h.x)) * sign(p.y - h.x),
                  p.z - h.y);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

/// Regular octahedron with "radius" s (vertex distance from center). Bound version.
/// @bound
/// @use gems, crystals, diamonds, abstract motifs
float sdOctahedron(vec3 p, float s) {
    p = abs(p);
    return (p.x + p.y + p.z - s) * 0.57735027;
}

/// Gyroid sheet with cell scale `scale` and half-thickness t. The infinite triply-periodic surface
/// sin x cos y + sin y cos z + sin z cos x = 0. Intersect with a bounding shape.
/// @bound
/// @use lattices, coral, bone interiors, sponges, sci-fi infill, organic architecture
float sdGyroid(vec3 p, float scale, float t) {
    p *= scale;
    float g = dot(sin(p), cos(p.yzx));
    return (abs(g) / scale - t) * 0.57735027;
}

/// Sphere of radius r cut by the plane y = h, keeping the cap ABOVE the plane. h = 0 gives a dome on the ground;
/// negative h keeps more than half. Needs |h| < r.
/// @exact
/// @use domes, mushroom caps, half-buried rocks, igloos, bread loaves
float sdCutSphere(vec3 p, float r, float h) {
    float w = sqrt(max(r * r - h * h, 0.0));
    vec2 q = vec2(length(p.xz), p.y);
    float s = max((h - r) * q.x * q.x + w * w * (h + r - 2.0 * q.y), h * q.x - w * q.y);
    return (s < 0.0) ? length(q) - r : (q.x < w) ? h - q.y : length(q - vec2(w, h));
}

/// Sphere ra at the origin with sphere rb at (d, 0, 0) carved out, exact including the crease rim.
/// A plain opSubtract of two spheres is only a bound.
/// @exact
/// @use eye sockets, craters, bitten fruit, nostrils, scooped shapes
float sdDeathStar(vec3 p, float ra, float rb, float d) {
    float a = (ra * ra - rb * rb + d * d) / (2.0 * d);
    float b = sqrt(max(ra * ra - a * a, 0.0));
    vec2 q = vec2(p.x, length(p.yz));
    if (q.x * b - q.y * a > d * max(b - q.y, 0.0)) return length(q - vec2(a, b));
    return max(length(q) - ra, -(length(q - vec2(d, 0.0)) - rb));
}

/// Unsigned distance to a 3D quadratic Bezier curve A-B-C; subtract a radius for a tube.
/// Solves the closest-point cubic analytically. Falls back to a segment when the curve is straight.
/// @exact
/// @use hair strands, tentacles, stems, whiskers, horns, cables, curved tubes
float sdQuadraticBezier(vec3 pos, vec3 A, vec3 B, vec3 C) {
    vec3 a = B - A;
    vec3 b = A - 2.0 * B + C;
    vec3 c = a * 2.0;
    vec3 d = A - pos;
    float bb = dot(b, b);
    if (bb < 1e-10) {
        vec3 pa = pos - A, ca = C - A;
        return length(pa - ca * clamp(dot(pa, ca) / dot(ca, ca), 0.0, 1.0));
    }
    float kk = 1.0 / bb;
    float kx = kk * dot(a, b);
    float ky = kk * (2.0 * dot(a, a) + dot(d, b)) / 3.0;
    float kz = kk * dot(d, a);
    float pp = ky - kx * kx;
    float q = kx * (2.0 * kx * kx - 3.0 * ky) + kz;
    float h = q * q + 4.0 * pp * pp * pp;
    float res;
    if (h >= 0.0) {
        h = sqrt(h);
        vec2 x = (vec2(h, -h) - q) / 2.0;
        vec2 uv = sign(x) * pow(abs(x), vec2(1.0 / 3.0));
        float t = clamp(uv.x + uv.y - kx, 0.0, 1.0);
        res = dot2(d + (c + b * t) * t);
    } else {
        float z = sqrt(-pp);
        float v = acos(clamp(q / (pp * z * 2.0), -1.0, 1.0)) / 3.0;
        float m = cos(v);
        float n = sin(v) * 1.7320508;
        vec2 t = clamp(vec2(m + m, -n - m) * z - kx, 0.0, 1.0);
        res = min(dot2(d + (c + b * t.x) * t.x), dot2(d + (c + b * t.y) * t.y));
    }
    return sqrt(res);
}

/// Closest point on 3D triangle (a, b, c) to query point p using Voronoi-region barycentric projection.
/// Handles degenerate triangles safely without division by zero.
/// @use mesh-to-SDF baking, closest-triangle BVH queries, contact points, pseudonormal sign tests
/// @see https://github.com/gkjohnson/three-mesh-bvh/blob/4b838772d70b34482cf9042c1fd60414c706a615/example/utils/GenerateSDFMaterial.js
vec3 closestPointOnTriangle(vec3 p, vec3 a, vec3 b, vec3 c) {
    vec3 ab = b - a;
    vec3 ac = c - a;
    vec3 ap = p - a;
    float d1 = dot(ab, ap);
    float d2 = dot(ac, ap);
    if (d1 <= 0.0 && d2 <= 0.0) return a;

    vec3 bp = p - b;
    float d3 = dot(ab, bp);
    float d4 = dot(ac, bp);
    if (d3 >= 0.0 && d4 <= d3) return b;

    float vc = d1 * d4 - d3 * d2;
    if (vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0) {
        float v = d1 / max(d1 - d3, 1e-12);
        return a + v * ab;
    }

    vec3 cp = p - c;
    float d5 = dot(ab, cp);
    float d6 = dot(ac, cp);
    if (d6 >= 0.0 && d5 <= d6) return c;

    float vb = d5 * d2 - d1 * d6;
    if (vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0) {
        float w = d2 / max(d2 - d6, 1e-12);
        return a + w * ac;
    }

    float va = d3 * d6 - d5 * d4;
    if (va <= 0.0 && (d4 - d3) >= 0.0 && (d5 - d6) >= 0.0) {
        float w = (d4 - d3) / max((d4 - d3) + (d5 - d6), 1e-12);
        return b + w * (c - b);
    }

    float denom = 1.0 / max(va + vb + vc, 1e-12);
    float v = vb * denom;
    float w = vc * denom;
    return a + ab * v + ac * w;
}

/// Unsigned Euclidean distance from p to 3D triangle (a, b, c). Subtract a radius for a thickened plate or shell.
/// @exact
/// @use mesh-to-SDF baking, closest-triangle queries, faceted geometry, collision bounds
/// @see https://iquilezles.org/articles/triangledistance/
/// @see https://github.com/gkjohnson/three-mesh-bvh/blob/4b838772d70b34482cf9042c1fd60414c706a615/example/utils/GenerateSDFMaterial.js
float udTriangle(vec3 p, vec3 a, vec3 b, vec3 c) {
    return length(p - closestPointOnTriangle(p, a, b, c));
}

/// Signed solid angle subtended by oriented triangle (a, b, c) as seen from p (van Oosterom and Strackee formula).
/// Summing over all outward-CCW triangles of a closed mesh and dividing by 4*PI gives 1 inside and 0 outside.
/// @use generalized winding number inside/outside tests, watertight mesh sign verification
/// @see https://github.com/gkjohnson/three-mesh-bvh/blob/4b838772d70b34482cf9042c1fd60414c706a615/example/utils/GenerateSDFMaterial.js
float triangleSolidAngle(vec3 p, vec3 a, vec3 b, vec3 c) {
    vec3 pa = a - p;
    vec3 pb = b - p;
    vec3 pc = c - p;
    float la = length(pa);
    float lb = length(pb);
    float lc = length(pc);
    if (la < 1e-8 || lb < 1e-8 || lc < 1e-8) return 0.0;
    float num = dot(pa, cross(pb, pc));
    float den = la * lb * lc + dot(pa, pb) * lc + dot(pb, pc) * la + dot(pc, pa) * lb;
    if (abs(num) < 1e-12 && abs(den) < 1e-12) return 0.0;
    return 2.0 * atan(num, den);
}

/// Maps world position p inside [bMin, bMax] to voxel-center coordinates [0, gridDims - 1].
/// Clamps to the bounding box so slice-atlas lookups stay inside valid texel centers.
/// @use baked 3D SDF volume lookup, slice-atlas indexing, world-to-voxel coordinate transforms
/// @see https://github.com/gkjohnson/three-mesh-bvh/blob/4b838772d70b34482cf9042c1fd60414c706a615/example/utils/RayMarchSDFMaterial.js
vec3 sdfAtlasWorldToVoxel(vec3 p, vec3 bMin, vec3 bMax, vec3 gridDims) {
    vec3 span = max(bMax - bMin, vec3(1e-6));
    vec3 uvw = clamp((p - bMin) / span, 0.0, 1.0);
    return uvw * max(gridDims - 1.0, vec3(0.0));
}

/// Computes normalized 2D atlas UV for voxel-center XY inside Z-slice sliceIdx of a tiled 3D volume atlas.
/// Keeps coordinates within [0.5, sliceDims - 0.5] per tile so hardware bilinear filtering cannot bleed across tiles.
/// @use sampling 3D SDFs packed into a 2D slice atlas texture
/// @see https://github.com/gkjohnson/three-mesh-bvh/blob/4b838772d70b34482cf9042c1fd60414c706a615/example/utils/RayMarchSDFMaterial.js
vec2 sdfAtlasSliceUV(vec2 voxelXY, float sliceIdx, vec2 sliceDims, float tilesPerRow, vec2 atlasSize) {
    float tx = mod(sliceIdx, tilesPerRow);
    float ty = floor(sliceIdx / tilesPerRow);
    vec2 localXY = clamp(voxelXY, vec2(0.0), max(sliceDims - 1.0, vec2(0.0))) + 0.5;
    vec2 tileOrigin = vec2(tx * sliceDims.x, ty * sliceDims.y);
    return (tileOrigin + localXY) / max(atlasSize, vec2(1.0));
}

/// Trilinearly samples a baked 3D signed distance field stored as a 2D Z-slice tile atlas in channel R.
/// Outside [bMin, bMax], combines the clamped boundary distance with the exterior AABB distance via
/// length(vec2(outDist, max(dBox, 0.0))), which stays a conservative lower bound when the surface lies inside the box.
/// @use raymarching baked mesh SDFs in WebGL2 / Shadertoy without 3D texture bindings
/// @see https://github.com/gkjohnson/three-mesh-bvh/blob/4b838772d70b34482cf9042c1fd60414c706a615/example/utils/RayMarchSDFMaterial.js
float sampleSdfAtlas(sampler2D atlas, vec3 p, vec3 bMin, vec3 bMax, vec3 gridDims, float tilesPerRow) {
    vec3 clamped = clamp(p, bMin, bMax);
    float outDist = length(p - clamped);
    vec3 vc = sdfAtlasWorldToVoxel(clamped, bMin, bMax, gridDims);
    float z0 = floor(vc.z);
    float z1 = min(z0 + 1.0, max(gridDims.z - 1.0, 0.0));
    float fz = vc.z - z0;
    vec2 atlasSize = vec2(textureSize(atlas, 0));
    vec2 uv0 = sdfAtlasSliceUV(vc.xy, z0, gridDims.xy, tilesPerRow, atlasSize);
    vec2 uv1 = sdfAtlasSliceUV(vc.xy, z1, gridDims.xy, tilesPerRow, atlasSize);
    float d0 = textureLod(atlas, uv0, 0.0).r;
    float d1 = textureLod(atlas, uv1, 0.0).r;
    float dBox = mix(d0, d1, fz);
    return (outDist > 0.0) ? length(vec2(outDist, max(dBox, 0.0))) : dBox;
}
