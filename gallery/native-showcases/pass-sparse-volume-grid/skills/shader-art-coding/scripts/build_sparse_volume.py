"""Build the two paste-ready Shadertoy passes from the single-pass sparse-fog-transport template."""
import argparse
from pathlib import Path

import glsl_tools as gt


def passes(lib=None):
    folder = gt.SKILL_DIR / "multipass/sparse-volume-grid"
    scene = (gt.TEMPLATE_DIR / "sparse-fog-transport.glsl").read_text(encoding="utf-8")
    items = gt.parse(scene)
    funcs = {it.name: it.text for it in items if it.kind == "fn"}
    # Keep scene constants needed by Buffer A to evaluate sparseFogDensityExact.
    shared_consts = "\n".join(
        it.text for it in items
        if it.kind == "const" and it.name in ("VOL_MIN", "VOL_MAX", "BRICK_DIMS", "SIGMA_T_MAX")
    )
    domain = (folder / "domain.glsl").read_text(encoding="utf-8")
    bake = "\n".join([
        shared_consts,
        funcs["strandCenter1"],
        funcs["strandCenter2"],
        funcs["sparseFogDensityExact"],
        domain,
        (folder / "buffer-a.glsl").read_text(encoding="utf-8"),
    ])
    lookup = (folder / "lookup.glsl").read_text(encoding="utf-8")
    image = scene
    for fn_name in ("sparseFogDensity", "sparseBrickMajorant", "sparseBrickDensity"):
        if fn_name not in funcs or funcs[fn_name] not in image:
            raise ValueError(f"Could not replace {fn_name} in sparse-fog-transport.glsl")
        image = image.replace(funcs[fn_name], "", 1)
    # Keep the single-pass template untouched. Share its tracking kernels and output transform.
    renderer = (folder / "image.glsl").read_text(encoding="utf-8")
    image = image.replace(funcs["renderScene"], renderer, 1)
    marker = "float sunShaftProfile(vec3 p)"
    if marker not in image:
        raise ValueError("Could not find sunShaftProfile anchor in sparse-fog-transport.glsl")
    image = image.replace(marker, domain + "\n" + lookup + "\n" + marker, 1)
    lib = lib or gt.Library()
    return {name: gt.bundle_source(lib, src) for name, src in [("buffer-a", bake), ("image", image)]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    for name, shader in passes().items():
        path = args.directory / (name + ".glsl")
        if args.check:
            if not path.exists() or path.read_text(encoding="utf-8") != shader:
                parser.exit(1, f"Stale sparse volume pass: {path}\n")
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(shader, encoding="utf-8")
