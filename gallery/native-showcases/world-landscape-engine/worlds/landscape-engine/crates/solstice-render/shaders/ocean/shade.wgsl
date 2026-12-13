// The water pass: where the sea's surface is nearer than the opaque scene, shades it and puts it
// over the lit scene, and gives the water's own depth and motion to everything after. Elsewhere
// the lit scene passes through unchanged.
//
// The scene and sky reflected by Fresnel's law off a surface as rough as its unresolved ripples,
// the sun's highlight, and what is seen through the water: the bed, refracted, dimmed by the
// water's absorption over the path down to it and back, and the glow of the water's own body,
// all under the sun's shadows and through the same haze as everything else (docs/ocean.md,
// step 3). Breaking crests carry diffuse aerated water.

#include "common/environment.wgsl"
#include "common/brdf.wgsl"
#include "ocean/surface_params.wgsl"
#include "lighting/sun_shadow.wgsl"
#include "gi/screen_trace.wgsl"
#include "ocean/seabed.wgsl"
#include "ocean/optics.wgsl"
#include "rain/rings.wgsl"
#include "common/wind.wgsl"

// The opaque scene, lit, with its depth and motion.
@group(0) @binding(0) var lit: texture_2d<f32>;
// On a GPU allowing 16 sampled textures per stage, the depth pyramid's mip 0, the same depth,
// is read in its place.
// opaque-depth:begin
@group(0) @binding(1) var opaque_depth: texture_2d<f32>;
// opaque-depth:end
@group(0) @binding(2) var opaque_motion: texture_2d<f32>;
// The water layer: its depth, and where its water lay on the calm sea.
@group(0) @binding(3) var water_depth: texture_depth_2d;
@group(0) @binding(4) var water_calm: texture_2d<f32>;
// The waves' slopes and stretch, and their displacement (its shear in w), per cascade.
@group(0) @binding(5) var derivatives: texture_2d_array<f32>;
@group(0) @binding(6) var displacement: texture_2d_array<f32>;
@group(0) @binding(7) var wave_sampler: sampler;
@group(0) @binding(8) var<uniform> surface: SurfaceParams;
@group(0) @binding(9) var out_color: texture_storage_2d<rgba16float, write>;
@group(0) @binding(10) var out_depth: texture_storage_2d<r32float, write>;
@group(0) @binding(11) var out_motion: texture_storage_2d<rg32float, write>;
// The sun's shadows, as the lighting pass has them.
@group(0) @binding(12) var<uniform> shadows: Shadows;
@group(0) @binding(13) var shadow_maps: texture_depth_2d_array;
@group(0) @binding(14) var shadow_sampler: sampler_comparison;
// For reflections of the scene: the opaque scene's closest-depth pyramid, and its normals.
@group(0) @binding(15) var depth_pyramid: texture_2d<f32>;
@group(0) @binding(16) var normal_tex: texture_2d<f32>;
// The seabed under the sea, seen from above, for how deep the water is.
@group(0) @binding(17) var seabed_map: texture_depth_2d;

const DEBUG_OCEAN: u32 = 10u;
// Depth of water over which the sea fades into the shore, in metres.
const SHORE_FADE: f32 = 0.3;

struct Breaker {
    normal: vec3f,
    energy: f32,
    lift: f32,
}

// Lagrangian texture: the calm coordinates already follow the horizontal FFT motion.
// Erode the thick mat into filaments, reverting to mean coverage below resolution.
fn spume_hash(cell: vec2i) -> f32 {
    var v = (u32(cell.x) * 1597334677u) ^ (u32(cell.y) * 3812015801u);
    v = (v ^ (v >> 16u)) * 2246822519u;
    return f32(v ^ (v >> 13u)) * 2.32830644e-10;
}

fn spume_field(p: vec2f, width: f32) -> f32 {
    let i = vec2i(floor(p));
    let w = smoothstep(vec2f(0.0), vec2f(1.0), fract(p));
    let a = mix(spume_hash(i), spume_hash(i + vec2i(1,0)), w.x);
    let b = mix(spume_hash(i + vec2i(0,1)), spume_hash(i + vec2i(1,1)), w.x);
    return mix(mix(a,b,w.y), 0.5, smoothstep(0.25, 0.85, width));
}

fn spume_cover(calm: vec2f, footprint: f32, energy: f32) -> f32 {
    if energy < 0.001 { return 0.0; }
    let q = vec2f(calm.x + 0.43 * calm.y, calm.y - 0.43 * calm.x);
    let eddy = spume_field(q * 1.7, footprint * 1.9);
    let lace = spume_field(calm * 7.0 + vec2f(eddy * 2.7), footprint * 8.0);
    let grain = spume_field(q * 31.0, footprint * 34.0);
    let holes = abs(eddy * 0.42 + lace * 0.38 + grain * 0.20 - 0.5);
    let mat = 1.0 - smoothstep(0.09 * energy, 0.08 + 0.19 * energy, holes);
    return energy * mix(mat, 0.69, smoothstep(0.04, 0.45, footprint));
}

// The surface's normal at `calm`, from every cascade's slopes at the level whose texels match
// `footprint` metres, over water `depth` deep: as the waves shrink in the shallows (`shoal`), so
// do their slopes.
fn wave_normal(calm: vec2f, footprint: f32, depth: f32) -> Breaker {
    var d = vec4f(0.0);
    var shear = 0.0;
    var height = 0.0;
    for (var cascade = 0u; cascade < 3u; cascade++) {
        let tile = surface.sizes[cascade];
        let level = max(log2(footprint / (tile / surface.grid.x)), 0.0);
        d += textureSampleLevel(derivatives, wave_sampler, calm / tile, cascade, level);
        let moved = textureSampleLevel(displacement, wave_sampler, calm / tile, cascade, level);
        shear += moved.w;
        height += moved.y;
    }
    let sway = clamp(depth / SWAY_DEPTH, 0.0, 1.0);
    d = vec4f(d.xy * shoal_slope(height, depth), d.zw * sway);
    shear *= sway;
    // The displaced surface's tangents along x and z, with the horizontal displacement's
    // stretch and shear (∂Dz/∂x = ∂Dx/∂z), and their cross product. Where a crest folds over,
    // the surface turns back on itself; it is held upright rather than flipped.
    let choppiness = surface.grid.y;
    let along_x = vec3f(1.0 + choppiness * d.z, d.x, choppiness * shear);
    let along_z = vec3f(choppiness * shear, d.y, 1.0 + choppiness * d.w);
    // y = L tanh(h/L). Include the variation of L along a sloping beach.
    // Limit differences across depth discontinuities at piers and cliff edges.
    var tx = along_x;
    var tz = along_z;
    let ratio = clamp(height / wave_limit(depth), -10.0, 10.0);
    if depth > 0.003 && abs(ratio) > 0.15 {
        let ds = max(0.18, footprint);
        let grad = (vec2f(water_depth_at(calm + vec2f(ds,0.0)),
                          water_depth_at(calm + vec2f(0.0,ds))) - vec2f(depth)) / ds;
        let slope = clamp(grad, vec2f(-0.55), vec2f(0.55)) * CREST_PER_DEPTH
            * (tanh(ratio) - ratio * shoal_slope(height, depth)) * smoothstep(0.15, 0.5, abs(ratio));
        tx.y += slope.x;
        tz.y += slope.y;
    }
    var normal = cross(tz, tx);
    // Signed horizontal area before the fold clamp. Shallow waves lose horizontal
    // motion, so additionally test for crests compressed by the depth limiter.
    let fold = 1.0 - smoothstep(0.18, 0.57, normal.y);
    let spilling = smoothstep(0.63, 1.55, ratio) * smoothstep(0.01, 0.095, depth);
    let breaking = 1.0 - (1.0 - fold) * (1.0 - spilling);
    normal.y = max(normal.y, 0.05);
    return Breaker(normalize(normal), breaking, height);
}

// The surface's roughness, as GGX alpha, for a pixel `footprint` metres across: the slopes of
// every wave too short to show in it, whether finer than the pixel or than the cascades draw,
// from the spectrum (spectrum.rs, `unresolved_slopes`). Further off, more waves fall below a
// pixel, so the water turns rougher and the sun's glitter spreads towards the horizon.
fn surface_roughness(footprint: f32) -> f32 {
    let shown = min(PI / max(footprint, 1.0e-4), surface.slope_range.z);
    let at = clamp((log2(shown) / log2(10.0) - surface.slope_range.x) / surface.slope_range.y, 0.0, 31.0);
    let i = u32(floor(at));
    let j = min(i + 1u, 31u);
    let below = surface.slopes[i / 4u][i % 4u];
    let above = surface.slopes[j / 4u][j % 4u];
    let mean_square_slope = mix(below, above, at - f32(i));
    let smoothest = surface.slope_range.w;
    return sqrt(smoothest * smoothest + mean_square_slope);
}


@compute @workgroup_size(8, 8)
fn main(@builtin(global_invocation_id) id: vec3u) {
    let size = vec2u(frame.viewport);
    if any(id.xy >= size) {
        return;
    }
    let pixel = vec2i(id.xy);
    let behind = textureLoad(lit, pixel, 0);
    let scene_depth = textureLoad(opaque_depth, pixel, 0).r;
    let water = textureLoad(water_depth, pixel, 0);
    // Reversed depth: nearer is larger. No water here, or something stands in front of it; or a
    // debug view of the opaque scene, which water would hide.
    let other_view = frame.debug_mode != DEBUG_NONE && frame.debug_mode != DEBUG_OCEAN;
    if water <= scene_depth || other_view {
        textureStore(out_color, pixel, behind);
        textureStore(out_depth, pixel, vec4f(scene_depth, 0.0, 0.0, 0.0));
        textureStore(out_motion, pixel, textureLoad(opaque_motion, pixel, 0));
        return;
    }

    let center = vec2f(id.xy) + vec2f(0.5);
    let world = reconstruct_world(frame, center, water);
    let to_camera = frame.camera_position - world;
    let distance = length(to_camera);
    let view = to_camera / distance;
    // How much sea one pixel covers: wider at grazing angles.
    let next = reconstruct_world(frame, center + vec2f(1.0, 0.0), water);
    let footprint = length(next - world) / sqrt(max(abs(view.y), 0.02));
    let calm = textureLoad(water_calm, pixel, 0).xy;
    let calm_depth = water_depth_at(calm);
    let crest = wave_normal(calm, footprint, calm_depth);
    var normal = crest.normal;
    // Transfer a small portion of unresolved variance to coherent short waves.
    // The same patch moves with the FFT. Long crests modulate the short-wave phase.
    let wind = unpack_wind(surface.wind[0], surface.wind[1]);
    let speed = length(wind.mean);
    let axis = wind.mean / max(speed, 0.01);
    let cap = smoothstep(0.2, 3.5, speed) * (1.0 - smoothstep(0.012, 0.064, footprint))
        * smoothstep(0.015, 0.14, calm_depth);
    let sigma = surface_roughness(footprint);
    if cap > 0.0 {
        let crosswind = vec2f(-axis.y, axis.x);
        let a = axis * 0.8 + crosswind * 0.6;
        let b = axis * 0.6 - crosswind * 0.8;
        let slope = a * cos(46.0 * dot(calm, a) - 21.24 * frame.time + 4.7 * crest.lift)
            + b * cos(68.0 * dot(calm, b) - 25.83 * frame.time + 7.3 * crest.lift);
        normal = normalize(normal - vec3f(slope.x, 0.0, slope.y) * (0.42 * sigma * cap));
    }
    // Rain rings the water and roughens it (rain/rings.wgsl).
    let rained = rain_rings(world.xz, frame.time, clouds.rain, footprint);
    normal = normalize(normal + vec3f(-rained.x, 0.0, -rained.y));
    // Waves turned away from the camera show their backs only at grazing angles; lean them back
    // into view, as the waves in front would hide them.
    let facing = dot(normal, view);
    if facing < 0.02 {
        normal = normalize(normal + view * (0.02 - facing));
    }

    var color: vec3f;
    if frame.debug_mode == DEBUG_OCEAN {
        color = normal * 0.5 + vec3f(0.5);
    } else {
        let n_dot_v = max(dot(normal, view), 1.0e-3);
        let fresnel = WATER_F0 + (1.0 - WATER_F0) * pow(1.0 - n_dot_v, 5.0);
        // Gusts roughen the short waves as they cross, more than the long ones can follow:
        // cat's paws, dark patches running downwind. Cox and Munk found the waves' mean square
        // slope grows with the wind's speed as 0.003 + 0.00512 U.
        let air = wind;
        let here = length(wind_velocity(air, world.xz));
        let paws = (0.003 + 0.00512 * here) / (0.003 + 0.00512 * length(air.mean));
        let roughness = sqrt(sq(sigma) * max(0.12, paws - sq(0.42 * cap)) + rained.z);
        // One reflected ray per pixel, off a facet the ripples tilt at random by the surface's
        // roughness; temporal accumulation gathers them into the blurred reflection.
        let jitter = vec2f(
            interleaved_gradient_noise(vec2f(id.xy), frame.frame_index),
            interleaved_gradient_noise(vec2f(id.yx) + vec2f(31.0, 17.0), frame.frame_index),
        );
        let spread = sqrt(-2.0 * log(max(1.0 - jitter.x, 1.0e-4))) * roughness * 0.7071;
        let basis = orthonormal_basis(normal);
        let facet = normalize(normal + (basis[0] * cos(TAU * jitter.y) + basis[1] * sin(TAU * jitter.y)) * spread);
        var direction = reflect(-view, facet);
        if dot(direction, normal) <= 0.0 {
            direction = reflect(-view, normal);
        }
        let reflected = reflection(world, normal, direction);

        // Sunlight at the water, after the clouds, and the shadows of what stands in its way:
        // cliffs, the fort, the ship. Shadows show on water by dimming its highlight and the
        // light it scatters from within; the sky it reflects is untouched.
        let noise = interleaved_gradient_noise(vec2f(id.xy) + vec2f(5.3, 11.7), frame.frame_index);
        let shadow = sun_shadow(world, vec3f(0.0, 1.0, 0.0), distance, noise);
        let sun_light = sun_irradiance_at(world) * shadow;

        // The sun's highlight off the waves.
        let sun = frame.sun_direction;
        let n_dot_l = dot(normal, sun);
        var highlight = vec3f(0.0);
        if n_dot_l > 0.0 {
            let a = roughness;
            let h = normalize(view + sun);
            let specular = d_ggx(max(dot(normal, h), 0.0), a) * v_smith(n_dot_v, n_dot_l, a)
                * f_schlick(vec3f(WATER_F0), max(dot(view, h), 0.0));
            highlight = specular * n_dot_l * sun_light;
        }

        // Light scattered back out of the water's body: its share of what is not absorbed, of
        // the light from the sky and sun that gets in.
        let extinction = surface.absorption.rgb + surface.scattering.rgb;
        let albedo = surface.scattering.rgb / max(extinction, vec3f(1.0e-4));
        let skylight = clear_sky_radiance(vec3f(0.0, 1.0, 0.0)) * PI;
        let sunlight = sun_light * max(sun.y, 0.0);
        // A short path through a lifted crest favours forward scattering.
        // Bound the lobe and tint it by the actual single scattering albedo.
        let forward = pow(max(dot(-view, sun), 0.0), 4.0);
        let raised = smoothstep(0.0, 0.14, crest.lift);
        let scatter = raised * (0.12 + 0.88 * forward) * smoothstep(0.0, 0.12, sun.y);
        let body = albedo * (0.5 * (skylight + sunlight) + scatter * sun_light) / PI;

        let underwater = through_water(center, world, view, normal, water, scene_depth, body, extinction);
        color = mix(underwater, reflected, fresnel) + highlight;
        // Wave contact at banks and protruding rocks. The seabed lookup is
        // independent of screen depth, so objects in front cannot seed halos.
        let contact = (1.0 - smoothstep(0.035, 0.24, calm_depth))
            * smoothstep(0.0, 0.035, calm_depth) * smoothstep(0.005, 0.08, abs(crest.lift));
        let foam = spume_cover(calm, footprint, max(crest.energy, contact));
        let foam_light = skylight * (0.5 + 0.5 * normal.y) + sun_light * max(n_dot_l, 0.0);
        color = mix(color, vec3f(0.75, 0.81, 0.79) * foam_light / PI, foam);
        color = aerial_perspective(color, world, view, distance);
        // At the very edge, where the water thins to nothing over the sand, it fades into the
        // shore rather than ending in a line: a sheet a few centimetres deep barely shows. The
        // shore behind has its own haze already.
        if scene_depth > 0.0 {
            let bed = reconstruct_world(frame, center, scene_depth);
            let depth_here = max(world.y - bed.y, 0.0);
            color = mix(behind.rgb, color, smoothstep(0.0, mix(SHORE_FADE, 0.055, foam), depth_here));
        }
    }

    let prev_clip = frame.prev_view_proj * vec4f(world, 1.0);
    let current_clip = frame.unjittered_view_proj * vec4f(world, 1.0);
    let motion = (prev_clip.xy / prev_clip.w - current_clip.xy / current_clip.w) * vec2f(0.5, -0.5);

    textureStore(out_color, pixel, vec4f(color, 1.0));
    textureStore(out_depth, pixel, vec4f(water, 0.0, 0.0, 0.0));
    textureStore(out_motion, pixel, vec4f(motion, 0.0, 0.0));
}
