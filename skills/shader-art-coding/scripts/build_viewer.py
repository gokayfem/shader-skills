"""Build an offline WebGL2 viewer for the templates and the multipass examples."""
import argparse
import json
import re
from pathlib import Path

import glsl_tools as gt
from build_alpine_cache import passes
from build_sparse_volume import passes as sparse_volume_passes


def _split_leading_defines(source):
    lines = source.splitlines()
    lead = []
    rest = []
    in_lead = True
    for line in lines:
        if in_lead and (not line.strip() or line.lstrip().startswith(("//", "#define"))):
            lead.append(line)
        else:
            in_lead = False
            rest.append(line)
    return "\n".join(lead) + "\n", "\n".join(rest) + "\n"


def multipass_sources(lib):
    folder = gt.SKILL_DIR / "multipass/reaction-diffusion"
    reaction = {name: gt.bundle_source(lib, (folder / (name + ".glsl")).read_text(), keep_docs=False)
                for name in ("image", "buffer-a")}
    room_dir = gt.SKILL_DIR / "multipass/room-radiosity"
    chamber = (gt.TEMPLATE_DIR / "pigment-chamber.glsl").read_text()
    geometry, image = chamber.split("void mainImage(", 1)
    common = geometry + (room_dir / "transport.glsl").read_text()
    room = {"image": gt.bundle_source(lib, "#define ROOM_RADIOSITY 1\n" + common + "void mainImage(" + image),
            "buffer-a": gt.bundle_source(lib, common + (room_dir / "buffer-a.glsl").read_text())}
    tidal_dir = gt.SKILL_DIR / "multipass/tidal-inlet"
    tidal_common = (tidal_dir / "common.glsl").read_text()
    tidal = {}
    for name in ("flux", "state", "diag", "image"):
        pass_src = (tidal_dir / f"{name}.glsl").read_text()
        lines = pass_src.splitlines()
        head = 0
        while head < len(lines) and (lines[head].lstrip().startswith(("#", "//")) or not lines[head].strip()):
            head += 1
        combined = "\n".join(lines[:head]) + "\n\n" + tidal_common + "\n" + "\n".join(lines[head:])
        tidal[name] = gt.bundle_source(lib, combined, keep_docs=False)
    temporal_dir = gt.SKILL_DIR / "multipass/temporal-slate-reed"
    temporal_common = (temporal_dir / "common.glsl").read_text()
    temporal = {
        name: gt.bundle_source(lib, temporal_common + "\n" + (temporal_dir / (name + ".glsl")).read_text(), keep_docs=False)
        for name in ("buffer-a", "buffer-b", "buffer-c", "image")
    }
    leaf_dir = gt.SKILL_DIR / "multipass/curled-leaf"
    leaf_tpl = (gt.TEMPLATE_DIR / "curled-leaf.glsl").read_text()
    leaf_geom, leaf_img = leaf_tpl.split("void mainImage(", 1)
    leaf_common = leaf_geom + (leaf_dir / "transport.glsl").read_text()
    leaf = {"image": gt.bundle_source(lib, "#define LEAF_TRANSFER_ATLAS 1\n" + leaf_common + "void mainImage(" + leaf_img),
            "buffer-a": gt.bundle_source(lib, leaf_geom + (leaf_dir / "buffer-a.glsl").read_text())}
    grass_dir = gt.SKILL_DIR / "multipass/grass-contact"
    grass_common = (grass_dir / "common.glsl").read_text()
    grass = {
        "image": gt.bundle_source(lib, grass_common + "\n" + (grass_dir / "image.glsl").read_text(), keep_docs=False),
        "buffer-a": gt.bundle_source(lib, grass_common + "\n" + (grass_dir / "buffer-a.glsl").read_text(), keep_docs=False),
    }

    sdf_dir = gt.SKILL_DIR / "multipass/mesh-sdf-baker"
    sdf_common = (sdf_dir / "common.glsl").read_text()
    sdf_lead, sdf_body = _split_leading_defines((sdf_dir / "image.glsl").read_text())
    sdf_vol = {
        "buffer-a": gt.bundle_source(lib, sdf_common + "\n" + (sdf_dir / "buffer-a.glsl").read_text(), keep_docs=False),
        "image": gt.bundle_source(lib, sdf_lead + sdf_common + "\n" + sdf_body, keep_docs=False),
    }

    jfa_dir = gt.SKILL_DIR / "multipass/jfa-2d-slice"
    jfa_common = (jfa_dir / "common.glsl").read_text()
    jfa_lead, jfa_body = _split_leading_defines((jfa_dir / "image.glsl").read_text())
    jfa = {
        "buffer-a": gt.bundle_source(lib, jfa_common + "\n" + (jfa_dir / "buffer-a.glsl").read_text(), keep_docs=False),
        "image": gt.bundle_source(lib, jfa_lead + jfa_common + "\n" + jfa_body, keep_docs=False),
    }

    duct_dir = gt.SKILL_DIR / "multipass/duct-smoke"
    duct_common = (duct_dir / "common.glsl").read_text()
    duct_map = {
        "image": "image.glsl",
        "buffer-a": "advect-vel.glsl",
        "mask": "mask.glsl",
        "mg-coarsen": "mg-coarsen.glsl",
        "advect-dye": "advect-dye.glsl",
        "divergence": "divergence.glsl",
        "smooth": "smooth.glsl",
        "residual": "residual.glsl",
        "restrict": "restrict.glsl",
        "prolongate": "prolongate.glsl",
        "project": "project.glsl",
    }
    duct = {name: gt.bundle_source(lib, duct_common + "\n" + (duct_dir / fname).read_text(), keep_docs=False)
            for name, fname in duct_map.items()}
    return {
        "room-radiosity": ('radiosity', room),
        "alpine-cache": ('cache', passes()),
        "reaction-diffusion": ('simulation', reaction),
        "tidal-inlet": ('pipeline', tidal),
        "temporal-slate-reed": ('temporal', temporal),
        "curled-leaf-transfer": ('leaf-transfer', leaf),
        "grass-contact": ('contact', grass),
        "sparse-volume-grid": ('volume-grid', sparse_volume_passes()),
        "mesh-sdf-volume": ('sdf-volume', sdf_vol),
        "jfa-2d-slice": ('jfa', jfa),
        "duct-smoke": ('fluid', duct),
    }



def pipeline_scene(name, shaders):
    if name == "tidal-inlet":
        grid = {"width": 256, "height": 144, "format": "RGBA32F", "filter": "NEAREST", "pingPong": True}
        return {
            "kind": "pipeline",
            "image": shaders["image"],
            "displayReads": {"iChannel0": "state.curr", "iChannel1": "diag.curr"},
            "targets": {"state": dict(grid), "flux": dict(grid), "diag": dict(grid)},
            "passes": [
                {"name": "flux", "source": shaders["flux"],
                 "reads": {"iChannel0": "state.prev", "iChannel1": "flux.prev", "iChannel2": "diag.prev"},
                 "write": "flux.curr", "preserveAlpha": True},
                {"name": "state", "source": shaders["state"],
                 "reads": {"iChannel0": "state.prev", "iChannel1": "flux.curr", "iChannel2": "diag.prev"},
                 "write": "state.curr", "preserveAlpha": True},
                {"name": "diag", "source": shaders["diag"],
                 "reads": {"iChannel0": "state.prev", "iChannel1": "state.curr", "iChannel2": "flux.curr", "iChannel3": "diag.prev"},
                 "write": "diag.curr", "preserveAlpha": True},
            ],
            "clock": {"fixedDt": 0.008, "substepsPerFrame": 4, "maxFrameDt": 0.05},
            "hint": "256 × 144 RGBA32F shallow-water tidal inlet & liftable sluice gate. Adjust knobs and press Reset for initial modes.",
        }
    raise ValueError(f"Unknown pipeline scene: {name}")


def custom_renderers():
    scenes = {}
    scripts = []
    mp_root = gt.SKILL_DIR / "multipass"
    for folder in sorted(mp_root.iterdir()):
        if not folder.is_dir() or not (folder / "renderer.js").is_file():
            continue
        manifest = {}
        manifest_path = folder / "manifest.json"
        if manifest_path.is_file():
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        shaders = {}
        for ext in ("*.glsl", "*.vert", "*.frag"):
            for sp in sorted(folder.glob(ext)):
                shaders[sp.name] = sp.read_text(encoding="utf-8")
        js_files = [p for p in sorted(folder.glob("*.js")) if p.name != "renderer.js"] + [folder / "renderer.js"]
        for jp in js_files:
            scripts.append(f"(function(){{\n{jp.read_text(encoding='utf-8')}\n}})();")
        scenes[folder.name] = {
            "kind": "custom",
            "renderer": manifest.get("renderer", folder.name),
            "time": manifest.get("time", 0),
            "modes": manifest.get("modes", [0]),
            "modeNames": manifest.get("modeNames", {}),
            "paths": manifest.get("paths", ["still", "strafe", "wind-only", "disocclusion", "cut"]),
            "defaultPath": manifest.get("defaultPath", "still"),
            "cameraRig": manifest.get("cameraRig", {}),
            "seed": manifest.get("seed", 1337),
            "knobs": manifest.get("knobs", []),
            "hint": manifest.get("hint", ""),
            "manifest": manifest,
            "shaders": shaders,
        }
    return scenes, "\n".join(scripts)


def build(output, check=False):
    lib = gt.Library()
    scenes = {}
    for path in sorted(gt.TEMPLATE_DIR.glob("*.glsl")):
        source = path.read_text()
        time = re.search(r"@render time=([\d.]+)", source)
        scenes[path.stem] = {"image": gt.bundle_source(lib, source, keep_docs=False),
                             "time": float(time[1]) if time else 0}
    # Both variants share the tested orbit solver and shading from the single-pass template.
    disk = scenes["lensed-disk"]
    disk["kind"] = "transfer"
    disk["buffer"] = disk["image"].replace("#define DISK_PASS 0", "#define DISK_PASS 1")
    disk["cachedImage"] = disk["image"].replace("#define DISK_PASS 0", "#define DISK_PASS 2")
    if "salt-marsh" in scenes:
        scenes["salt-marsh"]["kind"] = "salt-marsh"
    for name, (kind, stages) in multipass_sources(lib).items():
        if kind == "pipeline":
            scenes[name] = pipeline_scene(name, stages)
        elif kind == "temporal":
            scenes[name] = {
                "kind": kind,
                "image": stages["image"],
                "bufferA": stages["buffer-a"],
                "bufferB": stages["buffer-b"],
                "bufferC": stages["buffer-c"],
                "paths": ["still", "strafe", "wind-only", "disocclusion", "cut"],
                "defaultPath": "still",
                "cameraRig": {
                    "heroRo": [0.0, 0.72, 3.4],
                    "heroTa": [0.0, 0.24, -0.4],
                    "fov": 44.0,
                    "roll": 0.0,
                    "strafeAmp": [0.75, 0.04, 0.12],
                    "strafeFreq": 1.2,
                    "disoccludeStart": [-0.48, 0.68, 3.3],
                    "disoccludeEnd": [0.48, 0.68, 3.12],
                    "disoccludePeriod": 3.2,
                    "cutB": {"ro": [1.55, 1.05, 2.1], "ta": [-0.15, 0.25, -0.3], "fov": 48.0, "roll": 0.0},
                    "cutPeriod": 0.5,
                    "near": 0.05,
                    "far": 200.0,
                },
            }
        else:
            time_m = re.search(r"@render time=([\d.]+)", stages["image"])
            scenes[name] = {"kind": kind, "image": stages["image"], "buffer": stages["buffer-a"],
                            **({"time": float(time_m[1])} if time_m else {})}
            if kind == "fluid":
                scenes[name]["passes"] = {k: v for k, v in stages.items() if k not in ("image", "buffer-a")}
    custom_scenes, custom_js = custom_renderers()
    scenes.update(custom_scenes)
    terrain_dir = gt.SKILL_DIR / "multipass/terrain-lod"
    if terrain_dir.is_dir():
        scenes["terrain-lod"] = {
            "kind": "mesh-terrain",
            "time": 0.0,
            "modes": [0, 1, 2, 3, 4],
            "image": (terrain_dir / "terrain.frag.glsl").read_text(),
            "vert": (terrain_dir / "terrain.vert.glsl").read_text(),
            "skyFrag": (terrain_dir / "sky.frag.glsl").read_text(),
            "skyVert": (terrain_dir / "sky.vert.glsl").read_text(),
        }
    for scene in scenes.values():
        if "modes" not in scene and "image" in scene:
            scene["modes"] = sorted({int(m) for m in re.findall(r"#(?:el)?if\s+DEBUG_MODE\s*==\s*(\d+)", scene["image"])} | {0})
    assets = gt.SKILL_DIR / "viewer"
    solver_js = (gt.SKILL_DIR / "scripts/salt_marsh_solver.js").read_text()
    data = {"prelude": gt.SHADERTOY_PRELUDE.replace("uniform sampler2D", "uniform highp sampler2D"), "main": gt.MAIN_COMPLETE, "scenes": scenes}
    terrain_js = (assets / "terrain-lod.js").read_text() if (assets / "terrain-lod.js").is_file() else ""
    html = (assets / "viewer.html").read_text().replace("/*TERRAIN_JS*/", terrain_js).replace("/*VIEWER_JS*/", solver_js + "\n" + (assets / "viewer.js").read_text())
    html = html.replace("/*CUSTOM_RENDERERS*/", custom_js)
    html = html.replace("/*SCENE_DATA*/null", json.dumps(data, separators=(",", ":")).replace("</", "<\\/"))
    if check:
        if not output.is_file() or output.read_text() != html:
            raise SystemExit(f"Regenerate {output}")
    else:
        output.parent.mkdir(exist_ok=True, parents=True)
        output.write_text(html)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    build(args.output, args.check)
