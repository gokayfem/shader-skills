# Credits and Sources

The shader-art-coding GLSL library and templates are original implementations released under the [MIT license](LICENSE). The
techniques come from the published work below. Numeric constants (matrices, fit coefficients, physical
coefficients) are facts reproduced from their sources. No third-party shader source is copied; Shadertoy shaders
default to CC BY-NC-SA 3.0, which is incompatible with MIT.

| Technique | Source | License or terms of the source |
|---|---|---|
| SDF primitives, operators, smooth minimum, domain repetition, normals, soft shadows, intersectors, fog, palettes, filtered patterns, Voronoi borders, noise derivatives, domain warping | Inigo Quilez, iquilezles.org/articles | articles state no license; ideas reimplemented |
| Chamfer, stairs and engrave combinators, polar and mirrored repetition | Mercury demogroup, hg_sdf (mercury.sexy/hg_sdf) | MIT OR CC BY-NC 4.0 |
| PCG hashes (pcgHash, pcg3d, pcg4d) and hash quality data | Jarzynski and Olano, "Hash Functions for GPU Rendering", JCGT 9(3), 2020 | paper CC BY-ND 3.0; arithmetic reimplemented |
| Interleaved gradient noise | Jorge Jimenez, "Next Generation Post Processing in Call of Duty: Advanced Warfare", SIGGRAPH 2014 | constants are facts |
| R2 low-discrepancy sequence | Martin Roberts, "The Unreasonable Effectiveness of Quasirandom Sequences" | constants are facts |
| Curl noise | Bridson, Hourihan and Nordenstam, SIGGRAPH 2007 | math |
| Enhanced (over-relaxed) sphere tracing (documented, not shipped) | Keinert et al., STAG 2014 | math |
| AgX tonemapping (minimal polynomial version) | Troy Sobotka (AgX); Benjamin Wrensch / iolite (polynomial fit) | MIT |
| Khronos PBR Neutral tonemapping | Khronos Group, github.com/KhronosGroup/ToneMapping | Apache-2.0 (constants) |
| ACES fitted (RRT+ODT) | Stephen Hill, via MJP's BakingLab | MIT |
| Oklab / OkLCh | Bjorn Ottosson, bottosson.github.io/posts/oklab | public domain / MIT |
| Blackbody chromaticity | Krystek 1985 Planckian-locus fit | math |
| GGX, height-correlated Smith visibility, Schlick Fresnel | Filament documentation (Google) | Apache-2.0 (formulas) |
| Environment BRDF approximation | Brian Karis, "Physically Based Shading on Mobile" (after Lazarov) | constants are facts |
| Energy-conserving wrap lighting | Stephen Hill, "Righting Wrap" (2011) | math |
| Fast translucency | Barre-Brisebois and Bouchard, GDC 2011 | math |
| Energy-conserving volume integration, sky constants | Sebastien Hillaire, Frostbite (SIGGRAPH 2015/2016) and EGSR 2020 | math, constants are facts |
| Beer-Powder cloud lighting, dual-lobe phase | Andrew Schneider, Horizon Zero Dawn clouds (SIGGRAPH 2015) | math |
| Sun limb darkening | Neckel 1996 | constants are facts |
| Cornette-Shanks phase function | Cornette and Shanks 1992 | math |
| Simplex noise and its analytic gradient | Stefan Gustavson, "Simplex noise demystified" (2005); Gustavson and McEwan, "Tiling simplex noise and flow noise in two and three dimensions", JCGT 11(1), 2022 | papers; math reimplemented, the psrdnoise reference code is not used |
| Flow noise (rotating gradients) | Perlin and Neyret, "Flow Noise", SIGGRAPH 2001 technical sketch | math |
| Footprint-filtered fBm | [Pharr, Jakob and Humphreys, PBRT 3e, Noise](https://pbr-book.org/3ed-2018/Texture/Noise) | octave clamping concept, original implementation |
| Turbulence | Ken Perlin, "An Image Synthesizer", SIGGRAPH 1985 | math |
| Gradient-noise learning reference | [Ken Perlin, improved noise](https://cs.nyu.edu/~perlin/noise/) | reference only; fixed-permutation Java code not copied |
| Noise progression: fBm, ridges, cellular construction, domain warping | [Gonzalez Vivo and Lowe, The Book of Shaders, chapters 12](https://thebookofshaders.com/12/) and [13](https://thebookofshaders.com/13/) | explanatory sources; no source code copied |
| External noise code catalog | [Gustavson / Ashima, webgl-noise](https://github.com/stegu/webgl-noise), [psrdnoise](https://github.com/stegu/psrdnoise), [Auburn, FastNoise Lite](https://github.com/Auburn/FastNoiseLite) | MIT alternatives linked in the use-case guide; not vendored |
| Billow terminology | [libnoise Billow documentation](https://libnoise.sourceforge.net/docs/classnoise_1_1module_1_1Billow.html) | reference only; code not copied; local weighted [0,1] billow differs |
| Hybrid terrain height and designed river composition | this repository, `hybridTerrainHeight` / `noise-terrain-map.glsl` | original MIT composition; not a claim to implement Musgrave's hybrid multifractal or hydrological erosion |
| Sum-of-sines water with sharpened crests, deep-water dispersion | Mark Finch, "Effective Water Simulation from Physical Models", GPU Gems (2004), chapter 1 | math |
| Filtering vanished normal detail into roughness | Toksvig, "Mipmapping Normal Maps" (2005); Olano and Baker, "LEAN Mapping" (I3D 2010) | math |
| Four-arc (Moss) egg | classical compass construction | geometry |
| Procedural building massing hierarchy | [Müller et al., Procedural Modeling of Buildings, SIGGRAPH 2006](https://doi.org/10.1145/1141911.1141931); [SIGGRAPH 2011 urban modeling course](https://www.cs.purdue.edu/cgvlab/urban/sg_2011_course/contents.html) | concepts reimplemented; not a CGA engine or copied grammar/code |
| Filtered facade window coverage | Quilez, filterable procedurals / analytic footprint integration | original periodic rectangle integral; no source copied |
| Terrain representation and density/meshing distinction | [Geiss, GPU Gems 3 chapter 1](https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-1-generating-complex-procedural-terrains-using-gpu) | explanatory source; local heightfield shaders do not implement the chapter's meshing pipeline |
| Finite-depth gravity-wave dispersion | [MIT Marine Hydrodynamics lecture 20](https://ocw.mit.edu/courses/2-20-marine-hydrodynamics-13-021-spring-2005/5d48a5937971d973fd8ca90c051a83f8_lecture20.pdf) | mathematical relation, original implementation |
| Exact dielectric Fresnel and Beer-Lambert attenuation | [PBRT reflection/transmission](https://www.pbr-book.org/4ed/Reflection_Models/Specular_Reflection_and_Transmission), [transmittance](https://www.pbr-book.org/4ed/Volume_Scattering/Transmittance) | equations reimplemented; no PBRT source copied |
| Coastal refraction pipeline comparison | [GPU Gems 2 chapter 19, Generic Refraction Simulation](https://developer.nvidia.com/gpugems/gpugems2/part-ii-shading-lighting-and-shadows/chapter-19-generic-refraction-simulation) | reference for scene-buffer alternatives; local coastal shader traces a procedural heightfield instead |
| Closest point on 3D triangle (Voronoi regions) | Christer Ericson, *Real-Time Collision Detection*, ch. 5.1.5 (2004); Inigo Quilez, [triangle distance](https://iquilezles.org/articles/triangledistance/) | geometry / math, original implementation |
| Angle-weighted pseudonormal signed distance & generalized winding number | J. A. Bærentzen and H. Aanæs, IEEE TVCG 11(3), 2005; A. van Oosterom and J. Strackee, IEEE TBME 1983; A. Jacobson et al., SIGGRAPH 2013 | math, original implementation |
| BVH closest-triangle SDF baking & 3D SDF volume raymarching | Garrett Johnson, [gkjohnson/three-mesh-bvh](https://github.com/gkjohnson/three-mesh-bvh/blob/4b838772d70b34482cf9042c1fd60414c706a615/example/utils/GenerateSDFMaterial.js) (`GenerateSDFMaterial.js`, `RayMarchSDFMaterial.js`) | MIT reference; original GLSL and Python BVH implementation |
| 2D Jump Flooding Algorithm (JFA) nearest-seed propagation | XorDev, [XorDev/GM_JFA](https://github.com/XorDev/GM_JFA/blob/ee31ea97258a7419eb0bb40bfc64af7f073cf22f/GM_JFA/shaders/shd_jfa/shd_jfa.fsh) (`shd_jfa.fsh`); Rong and Tan, I3D 2006 | reference only; original GLSL ES 3.00 and Python implementation |


## Material and vegetation studies

The [Patinated Brass](skills/shader-art-coding/templates/patinated-brass.glsl) and [Woodland Edge](skills/shader-art-coding/templates/woodland-edge.glsl) shaders are original implementations informed by the following work.

| Author and work | Contribution to these studies |
|---|---|
| Morten S. Mikkelsen, [*Practical Real-Time Hex-Tiling*](https://jcgt.org/published/0011/03/05/), JCGT 11(3), pp. 77–94 (2022) | The paper describes blending randomized samples across a triangular lattice. The brass shader applies this idea to procedural grain. |
| SamG-Coder, [SmartImposter](https://github.com/SamG-Coder/SmartImposter/tree/34d4cb1) · [MIT license](https://github.com/SamG-Coder/SmartImposter/blob/34d4cb1/LICENSE) | The [ground shader](https://github.com/SamG-Coder/SmartImposter/blob/34d4cb1/shaders/tri.rchit) informed the brass sampling study. Its [forest generation](https://github.com/SamG-Coder/SmartImposter/blob/34d4cb1/src/world.rs) and [biome roles](https://github.com/SamG-Coder/SmartImposter/blob/34d4cb1/src/biome.rs) informed Woodland Edge’s single-cohort groves and canopy-dependent understory. |
| SamG-Coder, [KingdomComeGlueMapper](https://github.com/SamG-Coder/KingdomComeGlueMapper/tree/47f031a) · [MIT license](https://github.com/SamG-Coder/KingdomComeGlueMapper/blob/47f031a/LICENSE) | The [two-UV material audit](https://github.com/SamG-Coder/KingdomComeGlueMapper/blob/47f031a/docs/building-material-audit.md) informed the brass study’s separate grain and recess masks. The [vegetation guide](skills/shader-art-coding/references/vegetation-habitats.md) cites [sector conversion](https://github.com/SamG-Coder/KingdomComeGlueMapper/blob/47f031a/tools/merged_vegetation.py) as a reference for preserving instance transforms. |

## Research studies

| Study | Primary source | Local implementation |
|---|---|---|
| Morpho structural color | [Kinoshita et al.](https://forma.katachi-jp.com/abstract/1702/17020103.html), [wing-scale curvature study](https://doi.org/10.1098/rsbl.2024.0358) | Original cubic outlines, procedural scale response and effective optical-period model |
| Comb-row color | [Optical properties of the iridescent organ of Beroë cucumis](https://doi.org/10.1103/PhysRevE.73.041916) | Eight animated rows on two analytic interfaces, artistic RGB diffraction palette |
| Schwarzschild disk | [Bruneton](https://arxiv.org/abs/2010.08735) | Null-ray ODE, original RK4 tracer, disk material and fixed-camera transfer texture |
| Streamline engraving | [Cabral and Leedom](https://www.osti.gov/servlets/purl/10185520-hIb0EP/), [MIT cylinder flow](https://web.mit.edu/fluids-modules/www/potential_flows/Lectures/lec10/lecture10.pdf) | Bidirectional midpoint integration, tapered noise convolution and procedural print |
| Reaction–diffusion | [Pearson](https://arxiv.org/abs/patt-sol/9304003) | Original finite-difference ping-pong simulation and relief display |
| Elevation texture reuse | [Asirvatham and Hoppe](https://hhoppe.com/proj/gpugcm/) | Fixed rectangular cache for the existing alpine scene |
| Mesh-to-SDF baking & 2D JFA slice | [Garrett Johnson (`three-mesh-bvh`)](https://github.com/gkjohnson/three-mesh-bvh), [XorDev (`GM_JFA`)](https://github.com/XorDev/GM_JFA) | Original Python BVH + pseudonormal/ray-parity/GWN baker, 2D slice-atlas GLSL sampler with conservative bisection stepping, and 2D JFA+1 slice error study |

## World studies

The patch lighting studies use the classical diffuse interreflection formulation of Goral, Torrance, Greenberg and Battaile, [Modeling the Interaction of Light Between Diffuse Surfaces](https://doi.org/10.1145/800031.808601). The templates approximate patch transfer with center-to-center visibility and bounded diffuse weights. The bundled worlds retain the original MIT notices for [Maksymilian Dendura’s dive](worlds/dive/LICENSE) and [SamG-Coder’s landscape engine](worlds/landscape-engine/LICENSE).
