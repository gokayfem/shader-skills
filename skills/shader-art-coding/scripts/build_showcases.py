#!/usr/bin/env python3
"""Build an offline, searchable WebGL2 showcase from editable library examples."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import glsl_tools as gt


def assemble(check: bool):
    library = gt.Library()
    root = gt.SKILL_DIR / "showcases"
    entries = json.loads((root / "catalog.json").read_text(encoding="utf-8"))
    functions = {item.signature: item for item in library.items if item.kind == "fn"}
    seen = set()
    units = {}
    for entry in entries:
        key = entry["key"]
        if key in seen:
            raise SystemExit(f"Duplicate showcase {key}")
        seen.add(key)
        buffer = (gt.SKILL_DIR / entry["source"]).with_name("buffer-a.glsl")
        if buffer.exists():
            entry["buffer"] = gt.bundle_source(library, buffer.read_text(encoding="utf-8"))
            entry["bufferCode"] = gt.VIEWER_PRELUDE + entry["buffer"] + gt.MAIN_BUFFER
            units[f"{key}/buffer-a"] = entry["bufferCode"]
        target = None
        if key.startswith("fn-"):
            target = functions.get(entry["title"])
            if not target or target.module != entry["module"]:
                raise SystemExit(f"{key} does not match the library")
        for label in ("baseline", "source"):
            src = (gt.SKILL_DIR / entry[label]).read_text(encoding="utf-8")
            if target:
                functions_here = gt.parse(src)
                if any(it.kind == "fn" and it.name == target.name for it in functions_here):
                    raise SystemExit(f"{key} redefines {target.name}")
                _, dependencies = library.bundle(src)
                if not any(it.key == target.key for it in dependencies):
                    raise SystemExit(f"{key} does not use {target.name}")
            bundle = gt.bundle_source(library, src)
            entry[label + "Code"] = bundle
            if check:
                for variant, code in [("default", bundle), *gt.template_variants(bundle)]:
                    units[f"{key}/{label}/{variant}"] = gt.VIEWER_PRELUDE + code + gt.MAIN_COMPLETE
    if check:
        errors = gt.glslang_compile(units)
        if errors is None:
            raise SystemExit("Install glslangValidator to run --check.")
        if errors:
            raise SystemExit("\n".join(str(f) for f in errors))
        print(f"Compiled {len(units)} units")
    return {"entries": entries, "header": gt.VIEWER_PRELUDE, "footer": gt.MAIN_COMPLETE}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, nargs="?", default=Path("build/showcases.html"))
    parser.add_argument("--check", action="store_true", help="compile the gallery and its annotated variants")
    args = parser.parse_args()
    data = assemble(args.check)
    html = (gt.SKILL_DIR / "viewer/showcases.html").read_text(encoding="utf-8")
    html = html.replace("/*BUFFER_SETUP*/", (gt.SKILL_DIR / "viewer/showcase-buffer.js").read_text(encoding="utf-8"))
    payload = json.dumps(data, separators=(",", ":")).replace("<", "\\u003c")
    args.output.parent.mkdir(exist_ok=True, parents=True)
    args.output.write_text(html.replace("/*SHOWCASES*/null", payload), encoding="utf-8")
    print(f"{len(data['entries'])} showcases in {args.output}")


if __name__ == "__main__":
    main()
