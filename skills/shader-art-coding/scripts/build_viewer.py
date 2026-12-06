"""Build an offline WebGL2 viewer for the templates and the multipass examples."""
import argparse
import json
import re
from pathlib import Path

import glsl_tools as gt
from build_alpine_cache import passes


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
    temporal_dir = gt.SKILL_DIR / "multipass/temporal-slate-reed"
    temporal_common = (temporal_dir / "common.glsl").read_text()
    temporal = {
        name: gt.bundle_source(lib, temporal_common + "\n" + (temporal_dir / (name + ".glsl")).read_text(), keep_docs=False)
        for name in ("buffer-a", "buffer-b", "buffer-c", "image")
    }
    return {
        "room-radiosity": ("radiosity", room),
        "alpine-cache": ("cache", passes()),
        "reaction-diffusion": ("simulation", reaction),
        "temporal-slate-reed": ("temporal", temporal),
    }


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
    for name, (kind, stages) in multipass_sources(lib).items():
        if kind == "temporal":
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
            scenes[name] = {"kind": kind, "image": stages["image"], "buffer": stages["buffer-a"]}
    custom_scenes, custom_js = custom_renderers()
    scenes.update(custom_scenes)
    for scene in scenes.values():
        if "modes" not in scene and "image" in scene:
            scene["modes"] = sorted({int(m) for m in re.findall(r"#(?:el)?if\s+DEBUG_MODE\s*==\s*(\d+)", scene["image"])} | {0})
    assets = gt.SKILL_DIR / "viewer"
    data = {"prelude": gt.SHADERTOY_PRELUDE.replace("uniform sampler2D", "uniform highp sampler2D"), "main": gt.MAIN_COMPLETE, "scenes": scenes}
    html = (assets / "viewer.html").read_text().replace("/*VIEWER_JS*/", (assets / "viewer.js").read_text())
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
