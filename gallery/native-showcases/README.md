# Native studies

Each directory contains the modified source files for one study, with paths relative to the repository root. The gallery uses separate single-pass adaptations for immediate comparison. Native studies keep their own hosts, texture bindings, passes and simulation state.

To try an upgraded host in isolation, start in a checkout of this repository. For example, these commands create a temporary skill directory, add the alpine study and build the viewer. The original files remain untouched.

```sh
sandbox=$(mktemp -d)
cp -R skills "$sandbox/"
cp -R gallery/native-showcases/pass-alpine-cache/skills/. "$sandbox/skills/"
python3 "$sandbox/skills/shader-art-coding/scripts/build_viewer.py" "$sandbox/alpine.html"
```

Open the generated HTML in a WebGL2 browser. Use a fresh temporary directory for each study. Some studies change the same template or viewer code. See the notes for each example for test results, specific controls, assumptions and limitations. World examples require the corresponding [world host](../../worlds/README.md).
