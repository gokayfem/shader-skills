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
| Footprint-filtered 2D and 3D fBm | [Pharr, Jakob and Humphreys, PBRT 3e, Noise](https://pbr-book.org/3ed-2018/Texture/Noise) | octave clamping concept, original implementation |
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
| Heterogeneous delta/ratio tracking, bounded density mask, finite work cap | [MuTracer volumeTracking](https://github.com/pissang/mutracer/blob/84bb2849f98906156100b7be81ca93c0515af640/src/renderer/wgsl/chunks/volumeTracking.wgsl.ts#L1); [Novak et al., Residual Ratio Tracking (SIGGRAPH Asia 2014)](https://cs.dartmouth.edu/~wjarosz/publications/novak14residual.html); [PBRT 4e Transmittance](https://www.pbr-book.org/4ed/Volume_Scattering/Transmittance) | concepts reimplemented in original GLSL ES 3.00 (`glsl/volume.glsl`, `sparse-fog-transport.glsl`); no third-party code copied |
| 3D DDA brick traversal with `+1`-padded trilinear majorants | Amanatides and Woo, "A Fast Voxel Traversal Algorithm for Ray Tracing" (Eurographics 1987) | original GLSL ES 3.00 3D DDA and `+1`-padded `(BRICK_SIZE+1)^3` brick majorant grid (`glsl/volume.glsl`, `multipass/sparse-volume-grid/`) |
| Coastal refraction pipeline comparison | [GPU Gems 2 chapter 19, Generic Refraction Simulation](https://developer.nvidia.com/gpugems/gpugems2/part-ii-shading-lighting-and-shadows/chapter-19-generic-refraction-simulation) | reference for scene-buffer alternatives; local coastal shader traces a procedural heightfield instead |
| Real spherical harmonics basis, zonal Lambert projection, and Hanning anti-ringing windowing | Ramamoorthi and Hanrahan, SIGGRAPH 2001; Sloan, Kautz and Snyder, SIGGRAPH 2002; Peter-Pike Sloan, "Stupid Spherical Harmonics (SH) Tricks", GDC 2008 | math, original GLSL ES 3.00 implementation |
| Thin-leaf Beer-Lambert chlorophyll transmittance | Jacquemoud and Baret, "PROSPECT: A model of leaf optical properties spectra", Remote Sensing of Environment 34(2), 1990 | optical attenuation concept, original implementation |
| Relightable transfer factorization & coarse-proxy bounce comparison | Informed by [Akella `20-cocoon`](https://github.com/akella/codevember-2026/tree/16f83bf/20-cocoon) (separating lamp-direction basis from surface response) and [Mr.doob `19/bake.js`](https://github.com/mrdoob/codevember-2026/blob/6c8166d/19/bake.js) (coarse proxy bounce baseline) | concepts only; original procedural baker, GLSL shaders, and benchmarks |
| Closest point on 3D triangle (Voronoi regions) | Christer Ericson, *Real-Time Collision Detection*, ch. 5.1.5 (2004); Inigo Quilez, [triangle distance](https://iquilezles.org/articles/triangledistance/) | geometry / math, original implementation |
| Angle-weighted pseudonormal signed distance & generalized winding number | J. A. Bærentzen and H. Aanæs, IEEE TVCG 11(3), 2005; A. van Oosterom and J. Strackee, IEEE TBME 1983; A. Jacobson et al., SIGGRAPH 2013 | math, original implementation |
| BVH closest-triangle SDF baking & 3D SDF volume raymarching | Garrett Johnson, [gkjohnson/three-mesh-bvh](https://github.com/gkjohnson/three-mesh-bvh/blob/4b838772d70b34482cf9042c1fd60414c706a615/example/utils/GenerateSDFMaterial.js) (`GenerateSDFMaterial.js`, `RayMarchSDFMaterial.js`) | MIT reference; original GLSL and Python BVH implementation |
| 2D Jump Flooding Algorithm (JFA) nearest-seed propagation | XorDev, [XorDev/GM_JFA](https://github.com/XorDev/GM_JFA/blob/ee31ea97258a7419eb0bb40bfc64af7f073cf22f/GM_JFA/shaders/shd_jfa/shd_jfa.fsh) (`shd_jfa.fsh`); Rong and Tan, I3D 2006 | reference only; original GLSL ES 3.00 and Python implementation |
| Anisotropic 3D Gaussian EWA covariance projection, energy-preserving minimum footprint clamping, and near-plane / eigenvalue validation | Zwicker et al., "EWA Splatting" (IEEE TVCG 2002); Kerbl et al., "3D Gaussian Splatting" (SIGGRAPH 2023); Yu et al., "Mip-Splatting" (CVPR 2024); [MichaelMoroz/VRChatGaussianSplatting (`GSMath.cginc` L74)](https://github.com/MichaelMoroz/VRChatGaussianSplatting/blob/b9e3db370ce017460eeb96e70ddc6a7c3eeb48c1/Shaders/GSMath.cginc#L74) | formulas and near-plane/eigenvalue safety checks reimplemented in original GLSL/JS; no third-party source copied |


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
| Tidal inlet shallow-water & sediment | [Audusse et al., SIAM J. Sci. Comput. 25(6), 2004](https://doi.org/10.1137/S1064827503431090); [Mei, Decaudin and Hu, PG 2007](https://dl.acm.org/doi/10.5555/1338439.1338496); [Lisyarus, Shallow Water](https://lisyarus.github.io/blog/posts/simulating-water-on-gpu.html) | 4-pipe conservative shallow-water solver with hydrostatic face reconstruction, per-cell outflow scaling, liftable sluice gate, and mobile bed sediment |
| Temporal reprojection & reflection hit parity | [SamG-Coder, SmartImposter-WebGPU](https://github.com/SamG-Coder/SmartImposter-WebGPU/tree/a7097fd) (`temporal.wgsl`, `tf_far_metric.wgsl`); [0beqz, realism-effects](https://github.com/0beqz/realism-effects/tree/061daea) (`reproject.frag`) | Original GLSL ES 3.00 library (`temporal.glsl`), 2x2 depth validity, tone-compressed YCoCg variance clamping, virtual reflection-hit reprojection via ray length, and wet slate + reed study |
| Parallax forest impostor LOD & shared shading | [SamG-Coder, SmartImposter-WebGPU](https://github.com/SamG-Coder/SmartImposter-WebGPU/tree/a7097fd) (`march.wgsl`, `tf_far_metric.wgsl`); [SamG-Coder, LawnGrass](https://github.com/SamG-Coder/LawnGrass/tree/73e7cd9) (`sward.wgsl`) | Multi-view octahedral/grid atlas ray-march, motion-compensated luminance shimmer metric, and shared near/far vegetation shading |
| Grass contact field & LOD continuity | SamG-Coder ([BakedVoxelLighting](https://github.com/SamG-Coder/BakedVoxelLighting), [LawnGrass](https://github.com/SamG-Coder/LawnGrass)), SimonDev ([Quick_Grass](https://github.com/SimonDevYoutube/Quick_Grass)), [glsl-studies wind](https://github.com/gokayfem/glsl-studies/blob/main/common/wind.glsl) | Original toroidal contact grid, critically damped recovery, rest-pose wind+contact bend, near bent blades and far ground-cover normal/AO response |
| Crack-free quadtree & cube-sphere terrain (`terrain-lod`) | [Kenny Pirman (`kenjinp/hello-terrain`)](https://github.com/kenjinp/hello-terrain/blob/b203ef2b38224af7179a1213fca34cff66a60def/packages/three/src/quadtree/balance2to1.ts) (`balance2to1.ts`, `seams.ts`); [SimonDev (`ProceduralTerrain_Part10`)](https://github.com/SimonDevYoutube/ProceduralTerrain_Part10/blob/09448f7cf6fa98a624cb50999109cafd378295a8/src/terrain-builder-threaded-worker.js) (`terrain-builder-threaded-worker.js`) | Original JS/GLSL ES 3.00 implementation: 2:1 balanced quadtree with 2-slot edge neighbors, 16-variant index stitching, neighbor-LOD edge normal repair, and canonical 3D cube-sphere sampling |
| Salt-marsh channel WFC topology & shoreline wave mask | [Felix Turner, hex-map-wfc](https://github.com/felixturner/hex-map-wfc) (`HexWFCCore.js`, `WavesMask.js`), [Bruno Simon, wave-function-collapse-2d-tiles](https://github.com/brunosimon/wave-function-collapse-2d-tiles) (`Solver.js`), and `glsl-studies` `08_tidal_marsh.glsl` | Original typed-socket hex WFC solver with level-preserving edge keys, outlet-graph reachability pass, failure diagnostics, top-down shoreline wave mask, and intertidal marsh shader |
| Mesh-to-SDF baking & 2D JFA slice | [Garrett Johnson (`three-mesh-bvh`)](https://github.com/gkjohnson/three-mesh-bvh), [XorDev (`GM_JFA`)](https://github.com/XorDev/GM_JFA) | Original Python BVH + pseudonormal/ray-parity/GWN baker, 2D slice-atlas GLSL sampler with conservative bisection stepping, and 2D JFA+1 slice error study |
| Bent-duct smoke & multigrid | [Vassvik, vertex-grid-multigrid](https://github.com/vassvik/vertex-grid-multigrid/blob/a074401020db3eab256111a3e2ae11ee92a8f5a2/main.odin#L522); Bridson, *Fluid Simulation for Computer Graphics* | Original 2D MAC staggered-grid solver, scaled Galerkin V-cycle (RB-GS, residual/restrict/prolongate), and 3D extruded glass-duct volume display |

## World studies

The patch lighting studies use the classical diffuse interreflection formulation of Goral, Torrance, Greenberg and Battaile, [Modeling the Interaction of Light Between Diffuse Surfaces](https://doi.org/10.1145/800031.808601). The templates approximate patch transfer with center-to-center visibility and bounded diffuse weights. The bundled worlds retain the original MIT notices for [Maksymilian Dendura’s dive](worlds/dive/LICENSE) and [SamG-Coder’s landscape engine](worlds/landscape-engine/LICENSE).
