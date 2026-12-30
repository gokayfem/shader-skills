import json
import re
import shutil
from pathlib import Path
from layout import E, copy, detail, gh, home, install, link, out, poster

viewer = Path("gallery/studies.html").read_text()
scenes = json.loads(re.search(r"const DATA=(.*);", viewer)[1])["scenes"]
notes = dict(
    line.split(" ", 1)
    for line in """alpine-valley Follow a lowland corridor between layers of procedurally eroded ridges.
banded-agate Light passes through translucent layers inside a slice of agate.
cloudline-forest Watch clusters of fir branches resolve against the alpine sky.
coastal-water Explore wave motion and refraction in shallow water.
comb-jelly Trace light through the curved surfaces of a transparent sea gooseberry.
curled-leaf Relight the folding surface of a leaf.
kelp-passage Move beneath the water through staggered curtains of kelp.
lensed-disk Trace the paths of light around a Schwarzschild black hole.
meadow-wind Follow the wind from individual blades of grass to the distant meadow.
mesh-sdf-baker Inspect a mesh baked into a signed distance field.
morpho Explore wing veins and iridescence on a butterfly in a forest clearing.
noise-progression Explore ten constructions of procedural noise.
noise-terrain-map Layer warped hills and ridged noise into a landscape.
ocean Watch the low sun catch the moving ocean surface.
patinated-brass Relight a stamped panel of weathered brass.
pattern-swatches Explore six material patterns generated without texture maps.
pigment-chamber Study colored light on a plaster sphere.
procedural-city Build a skyline from parcels, setbacks, roofs and facades.
raymarch-sdf Explore a still life assembled from blended distance fields.
ribbed-wreck Orbit a broken wooden hull embedded in sand.
salt-marsh Generate connected tidal channels on a hexagonal grid.
sdf-2d-poster Draw a striped sun and layered silhouettes with distance functions.
seed-head-splats Render fine milkweed fibres with depth-sorted splats.
sparse-fog-transport Follow a sun shaft through patches of fog.
sponge-shelf Move in close to the rims and interiors of barrel sponges.
streamline-press Trace potential flow as a two-color relief print.
terrain Explore eroded mountain forms at golden hour.
tide-observatory Watch a weather front pass a coastal observatory.
volumetric-clouds Change the cloud cover and watch the setting sun light the edges of the cumulus layer.
woodland-edge Explore the transition from open meadow to groves in plan view.
room-radiosity Watch light bounce between surfaces inside a room.
alpine-cache Explore a mountain landscape built with cached terrain data.
reaction-diffusion Watch a feedback simulation grow branching chemical patterns.
tidal-inlet Follow the changing surface of a tidal inlet.
duct-smoke Watch smoke travel through a simulated duct.
temporal-slate-reed Explore frame accumulation in a scene of slate and reeds.
curled-leaf-transfer Study how a curled leaf transports light.
grass-contact Inspect how grass responds to contact.
sparse-volume-grid Explore a volume stored in a sparse grid.
mesh-sdf-volume Inspect slices through a mesh distance field.
jfa-2d-slice Follow jump flooding as it propagates nearest-seed positions.
forest-lod Explore how tree geometry changes with viewing distance.
terrain-lod Inspect the changing mesh density of a terrain renderer.""".splitlines()
)
(out / "viewer.html").write_text(
    viewer.replace(
        "<style>",
        "<style>main>header{display:none!important}main{padding:12px!important}select{min-width:0}",
        1,
    )
)
ordered = ["lensed-disk", "morpho", "coastal-water", "comb-jelly"]
for key in dict.fromkeys(ordered + list(scenes)):
    scene = scenes[key]
    title = scene.get("title") or key.replace("-", " ").title().replace(
        "Sdf", "SDF"
    ).replace("Lod", "LOD").replace("Jfa", "JFA")
    image = Path("gallery", key + ".png")
    pic = poster(key, image if image.exists() else Path("pages/posters", key + ".jpg"))
    source = Path("gallery", key + ".glsl")
    if not source.exists():
        source = Path("gallery", key)
    if not source.exists():
        source = Path("skills/shader-art-coding/multipass", key)
    assert source.exists(), key
    url = gh + ("/tree/main/" if source.is_dir() else "/blob/main/") + str(source)
    prompt = f"Use shader-art-coding to adapt {title} from {url}. {notes[key]} Make an editable WebGL2 scene, preserve the required passes, and verify that it renders."
    detail(
        key,
        title,
        "Multi-pass" if scene.get("kind") else "Single pass",
        notes[key],
        pic,
        f'<img id="poster" src="{pic}" style="width:100%" alt="{E(title)}"><iframe hidden id="studio" title="{E(title)} controls" data-scene="{key}"></iframe><p>WebGL2 required. Shared links retain shader sliders, view mode and quality where available. Simulation history and camera gestures stay local.</p>'
        + install(),
        link("View source ↗", url) + copy("Copy prompt", prompt),
        '<script defer src="studio.js"></script>',
    )
for key, title, desc, preview, directory in [
    (
        "dive",
        "Kelp dive",
        "Swim with WASD, ascend with E and descend with Q. Use a desktop browser with WebGPU.",
        "dive",
        "dive",
    ),
    (
        "landscape",
        "Temple landscape",
        "Bake a temple scene and run the streamed landscape engine locally with the pinned Rust toolchain.",
        "temple",
        "landscape-engine",
    ),
]:
    pic = poster(key, Path("worlds", preview + "-preview.png"))
    actions = link("Build instructions ↗", gh + "/tree/main/worlds/" + directory)
    if key == "dive":
        shutil.copytree("worlds/dive", out / "dive", dirs_exist_ok=True)
        actions = link("Launch dive", "dive/index.html", True) + actions
    detail(
        key,
        title,
        "WebGPU",
        desc,
        pic,
        f'<img style="width:100%" src="{pic}" alt="{title}">',
        actions,
    )
home(
    f"Explore {len(scenes)} interactive shader studies. Adjust a scene, share its settings and use the GLSL skill in your coding agent.",
    "Scenes",
    "volumetric-clouds",
    link("Try the clouds ↗", "volumetric-clouds.html", True)
    + link("Install guide ↗", gh + "#install"),
    install(),
    '<p>Explore <a href="https://gokayfem.github.io/glsl-studies/">the GLSL source collection</a> or find the skill on <a href="https://skills.sh/gokayfem/shader-skills/shader-art-coding">skills.sh</a>.</p>',
)
