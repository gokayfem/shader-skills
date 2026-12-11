"""Exercise the standalone gallery, debug selection, feedback simulation and deterministic reset in Chromium."""
import argparse
import base64
import json
import sys
import tempfile
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]


sys.path.insert(0, str(ROOT / "skills/shader-art-coding/scripts"))
import build_viewer


def check_preview(page):
    """Build a user's shader outside the skill and exercise it without a server."""
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "my test.glsl"
        preview = source.with_suffix(".html")
        source.write_text("""// @render time=3.5
// @variant QUALITY=1
// </script> inside a shader comment must remain data.
#define QUALITY 2 // 1 fast | 2 detailed
#define DEBUG_MODE 0 // 0 final | 2 normals
void mainImage(out vec4 color, in vec2 pixel) {
#if DEBUG_MODE == 2
    color = vec4(0, 0, 1, 1);
#else
    color = vec4(saturate(float(QUALITY) * 0.5), iTimeDelta, 0.0, 1.0);
#endif
}
""", encoding="utf-8")
        build_viewer.build(preview, shader=source)
        page.goto(preview.as_uri() + "?paused=1&quality=1")
        assert not page.locator("#error").inner_text()
        assert page.title() == source.name
        assert page.evaluate("VIEWER_API.getState().time") == 3.5
        assert page.evaluate("nextFrame === 0 && !playing")
        pixel = "Array.from(VIEWER_API.readCanvas().slice(0, 3))"
        assert page.evaluate(pixel)[0] in (127, 128)
        page.select_option("#quality", label="Detailed")
        assert page.evaluate(pixel)[0] == 255
        page.select_option("#mode", label="Normals")
        assert page.evaluate(pixel) == [0, 0, 255]
        page.select_option("#mode", "0")
        page.evaluate("VIEWER_API.step(0.25)")
        assert page.evaluate(pixel)[1] in (63, 64)
        assert page.evaluate("VIEWER_API.getState().time") == 3.75
        page.click("#play")
        page.wait_for_function("VIEWER_API.getState().frame > 2")
        page.click("#play")
        assert page.evaluate("nextFrame === 0 && !playing")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--save-simulation", action="store_true")
    parser.add_argument("--disk-frames", type=int, default=9, help="paired animation frames including warm-up")
    args = parser.parse_args()
    if args.disk_frames < 3:
        parser.error("--disk-frames must be at least 3")
    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=["--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        page = browser.new_page()
        errors = []
        page.on("pageerror", lambda error: errors.append(str(error)))
        check_preview(page)
        page.goto((ROOT / "gallery/studies.html").as_uri())
        page.click("#play")
        page.select_option("#size", "480")
        for mode, steady, slow in [("auto", 32, 50), ("auto60", 18, 25)]:
            page.select_option("#size", mode)
            for interval, windows, expected in [(slow, 1, 480), (steady, 1, 480),
                                                 (16, 3, 480), (16, 1, 640)]:
                page.evaluate("""([ms, windows])=>{
                    for(let i=0;i<45*windows;i++)trackCadence(ms);
                    show();
                }""", [interval, windows])
                assert page.locator("#view").evaluate("c=>c.width") == expected
        page.select_option("#size", "480")
        scenes = page.locator("#scene option").evaluate_all("options => options.map(o=>o.value)")
        checks = {}
        for name in scenes:
            page.select_option("#scene", name)
            page.wait_for_function("element('error').textContent || image !== null")
            assert not page.locator("#error").inner_text(), name + ": " + page.locator("#error").inner_text()
            modes = page.locator("#mode option").evaluate_all("options => options.map(o=>o.value)")
            if len(modes) > 1:
                page.select_option("#mode", modes[-1])
                page.select_option("#mode", "0")
            mean = page.evaluate("""() => {
                show(); const pixels=new Uint8Array(canvas.width*canvas.height*4);
                gl.readPixels(0,0,canvas.width,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,pixels);
                if(gl.getError()!==gl.NO_ERROR) throw Error('WebGL drawing error');
                let sum=0; for(let i=0;i<pixels.length;i+=4) sum+=pixels[i]+pixels[i+1]+pixels[i+2];
                return sum/(3*canvas.width*canvas.height);
            }""")
            assert 2 < mean < 250, (name, mean)
            assert not page.locator("#error").inner_text(), name
            live = page.evaluate("""() => {
                const shaders = [image, buffer, ...(typeof passes !== 'undefined' ? passes.map(p => p.shader) : [])];
                return Object.keys(parameters).every(name => shaders.some(shader =>
                    shader && gl.getUniformLocation(shader.p, name) !== null));
            }""")
            assert live, name + ": inactive art control"
            if name == "volumetric-clouds":
                original = page.evaluate("canvas.toDataURL()")
                assert page.evaluate("VIEWER_API.getState().quality") == 2
                for preset in ("1", "3"):
                    page.select_option("#quality", preset)
                    assert page.evaluate("canvas.toDataURL()") != original
                page.select_option("#quality", "2")
                assert page.evaluate("canvas.toDataURL()") == original
                page.select_option("#mode", "5")
                page.get_by_label("Cloud cover").fill("0")
                assert page.evaluate("VIEWER_API.readCanvas().every((x,i)=>i%4===3 || !x)")
                page.get_by_label("Cloud cover").fill("0.48")
                assert page.evaluate("VIEWER_API.readCanvas().some((x,i)=>i%4===0 && x>128)")
                page.select_option("#quality", "1")
                page.get_by_label("Extinction").fill("10")
                with page.expect_download() as saved:
                    page.click("#source")
                exported = saved.value.path().read_text(encoding="utf-8")
                assert "#define QUALITY 1" in exported and "#define DEBUG_MODE 5" in exported
                assert "const float DENSITY = 10.0;" in exported and "uniform float" not in exported
                # Compile the exported constants and render without the viewer's uniform substitutions.
                assert page.evaluate("""src=>{
                    const original=parameters;
                    parameters={};
                    const file=link(src);
                    const current=VIEWER_API.readCanvas();
                    draw(file,null,null,frame);
                    gl.deleteProgram(file.p);
                    parameters=original;
                    // Constant folding vs uniform arithmetic can round across an 8-bit threshold.
                    return VIEWER_API.readCanvas().every((v,i)=>Math.abs(v-current[i])<=1);
                }""", exported)
            if name == "temporal-slate-reed":
                assert page.locator("#source").is_hidden()
                page.click("#step")
                before = page.evaluate("VIEWER_API.getState().time")
                page.select_option("#size", "800")
                assert page.evaluate("VIEWER_API.getState().time") == before
                assert page.evaluate("VIEWER_API.readCanvas().some((x,i)=>i%4===0 && x>32)")
                page.select_option("#size", "480")
            if name == "comb-jelly":
                before = page.locator("#view").evaluate("c=>c.toDataURL()")
                slider = page.get_by_label("Side light", exact=False)
                slider.fill("0")
                assert page.locator("#view").evaluate("c=>c.toDataURL()") != before
                slider.fill("1")
                assert page.locator("#view").evaluate("c=>c.toDataURL()") == before
            if name == "woodland-edge":
                page.select_option("#mode", "5")
                clearing = page.get_by_label("Clearing radius", exact=False)
                clearing.fill("0")
                read_fields = """() => {
                    show();
                    const pixels = new Uint8Array(canvas.width * canvas.height * 4);
                    gl.readPixels(0, 0, canvas.width, canvas.height, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
                    return Array.from(pixels);
                }"""
                before = bytes(page.evaluate(read_fields))
                clearing.fill("3.5")
                after = bytes(page.evaluate(read_fields))
                assert before[1::4] == after[1::4], "Clearing moved the wet bank"
                for channel in (0, 2):
                    old, new = before[channel::4], after[channel::4]
                    assert sum(new) < sum(old) and all(b <= a for a, b in zip(old, new)), channel
            if name == "patinated-brass":
                page.select_option("#mode", "5")
                # An 8-bit readback can round each input and the product separately.
                masks = page.evaluate("""() => {
                    function read(shuffle) {
                        parameters.SHUFFLE=shuffle;
                        show();
                        const pixels=new Uint8Array(canvas.width*canvas.height*4);
                        gl.readPixels(0,0,canvas.width,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,pixels);
                        return pixels;
                    }
                    const plain=read(0), varied=read(1);
                    let changed=0, coated=0, clear=0;
                    for(let i=0;i<plain.length;i+=4) {
                        if(plain[i+1]!==varied[i+1]) throw Error('Engraving moved with the grain');
                        if(Math.abs(varied[i]*varied[i+1]/255-varied[i+2])>2)
                            throw Error('Patina lost a mask input');
                        if(plain[i]!==varied[i]) changed++;
                        if(varied[i+2]>32) coated++;
                        if(varied[i+1]===0) clear++;
                    }
                    return {changed,coated,clear};
                }""")
                assert all(value > 0 for value in masks.values()), masks
            if name == "salt-marsh":
                assert modes == ["0", "1", "2", "3", "4", "5", "6"], modes
                before = page.locator("#view").evaluate("c=>c.toDataURL()")
                solved = page.evaluate("""() => ({
                    ok: window.LAST_SALT_MARSH_SOLVE?.ok,
                    verifOk: window.LAST_SALT_MARSH_SOLVE?.verification?.ok,
                    seed: window.LAST_SALT_MARSH_SOLVE?.seed,
                    states: window.LAST_SALT_MARSH_SOLVE?.cellStates,
                })""")
                assert solved["ok"] and solved["verifOk"], solved
                tide_slider = page.get_by_label("Tide (m)", exact=False)
                tide_slider.fill("0.55")
                assert page.locator("#view").evaluate("c=>c.toDataURL()") != before
                tide_slider.fill("0.1")
                seed_slider = page.get_by_role("slider", name="Seed", exact=True)
                alt_seed = "42" if solved["seed"] != 42 else "19"
                seed_slider.fill(alt_seed)
                alt_states = page.evaluate("window.LAST_SALT_MARSH_SOLVE?.cellStates")
                assert alt_states != solved["states"] and page.locator("#view").evaluate("c=>c.toDataURL()") != before
                seed_slider.fill(str(solved["seed"]))
                page.select_option("#mode", "6")
                solved_m6 = page.locator("#view").evaluate("c=>c.toDataURL()")
                failed_slider = page.get_by_label("Failed seed", exact=False)
                failed_slider.fill("1")
                failed = page.evaluate("""() => ({
                    ok: window.LAST_SALT_MARSH_SOLVE?.ok,
                    seed: window.LAST_SALT_MARSH_SOLVE?.seed,
                    pub: window.SaltMarshSolver?.PUBLISHED_FAILED_SEED,
                    constraint: window.LAST_SALT_MARSH_SOLVE?.failure?.constraint,
                    hint: element('hint').textContent,
                })""")
                assert failed["ok"] is False and failed["seed"] == failed["pub"] and failed["constraint"] in failed["hint"], failed
                assert page.locator("#view").evaluate("c=>c.toDataURL()") != solved_m6
                failed_slider.fill("0")
                page.select_option("#mode", "0")
                assert not page.locator("#error").inner_text(), name
            checks[name] = round(mean, 2)
        page.select_option("#scene", "room-radiosity")
        radiance = page.evaluate("""() => {
            function read() {
                const t=targets[0], rgb=new Float32Array(t.w*t.h*4);
                gl.bindFramebuffer(gl.FRAMEBUFFER,t.fb);
                gl.readPixels(0,0,t.w,t.h,gl.RGBA,gl.FLOAT,rgb);
                if(gl.getError()!==gl.NO_ERROR) throw Error('Radiosity readback failed');
                return rgb.filter((_,i)=>i%4!==3);
            }
            draw(buffer,targets[1],targets[0].tex,0);
            targets.reverse();
            const direct=read();
            solveRoom();
            const solved=read();
            solveRoom();
            const repeated=read();
            return {finite:solved.every(Number.isFinite), brighter:solved.some((v,i)=>v>direct[i]+0.01),
                    repeat:solved.every((v,i)=>v===repeated[i])};
        }""")
        assert all(radiance.values()), radiance
        lamp = page.get_by_label("Lamp position", exact=False)
        before = page.locator("#view").evaluate("c=>c.toDataURL()")
        lamp.fill("-0.7")
        assert page.locator("#view").evaluate("c=>c.toDataURL()") != before
        page.select_option("#scene", "curled-leaf-transfer")
        leaf_transfer = page.evaluate("""() => {
            const t = targets[0], rgb = new Float32Array(t.w * t.h * 4);
            gl.bindFramebuffer(gl.FRAMEBUFFER, t.fb);
            gl.readPixels(0, 0, t.w, t.h, gl.RGBA, gl.FLOAT, rgb);
            if (gl.getError() !== gl.NO_ERROR) throw Error('Leaf transfer atlas readback failed');
            let finite = true, front = 0, back = 0;
            const half = (t.h / 2) * t.w * 4;
            for (let i = 0; i < rgb.length; i += 4) {
                if (!Number.isFinite(rgb[i]) || !Number.isFinite(rgb[i+1]) || !Number.isFinite(rgb[i+2]) || !Number.isFinite(rgb[i+3])) finite = false;
                const v = Math.abs(rgb[i]) + Math.abs(rgb[i+1]) + Math.abs(rgb[i+2]) + Math.abs(rgb[i+3]);
                if (i < half) front += v; else back += v;
            }
            return {w: t.w, h: t.h, finite, front: front > 1, back: back > 1};
        }""")
        assert leaf_transfer["finite"] and leaf_transfer["front"] and leaf_transfer["back"], leaf_transfer
        leaf_lamp = page.get_by_label("Lamp angle", exact=False)
        leaf_before = page.locator("#view").evaluate("c=>c.toDataURL()")
        leaf_lamp.fill("1.05")
        assert page.locator("#view").evaluate("c=>c.toDataURL()") != leaf_before
        page.select_option("#scene", "lensed-disk")
        comparison = page.evaluate("""count => {
            const direct=link(scene.image), bytes=canvas.width*canvas.height*4;
            const frames=[], samples=[[],[]];
            const start=performance.now();refreshTransfer();
            const probe=new Float32Array(4);
            gl.readPixels(0,0,1,1,gl.RGBA,gl.FLOAT,probe);
            const bakeMs=performance.now()-start;
            for (let i=0;i<count;i++) {
                time=0.25+0.65*i;
                const images=[new Uint8Array(bytes),new Uint8Array(bytes)];
                for(let j=0;j<2;j++){
                    const k=(i+j)%2, begin=performance.now();
                    draw(k===0?direct:image,null,k===0?null:targets[0].tex,i);
                    gl.readPixels(0,0,canvas.width,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,images[k]);
                    if(i>0)samples[k].push(performance.now()-begin);
                }
                let sum=0;
                for(let n=0;n<bytes;n++)sum+=Math.abs(images[0][n]-images[1][n]);
                frames.push(sum/(bytes*0.75));
            }
            gl.deleteProgram(direct.p);
            const median=a=>{a.sort((x,y)=>x-y);const m=(a.length-1)/2;return 0.5*(a[Math.floor(m)]+a[Math.ceil(m)]);};
            return {width:canvas.width,height:canvas.height,frames:count,bakeMs,
                    maxFrameMeanRGB:Math.max(...frames),medianMs:samples.map(median)};
        }""", args.disk_frames)
        assert comparison["maxFrameMeanRGB"] < 0.2, comparison
        page.select_option("#scene", "reaction-diffusion")
        page.click("#reset")
        page.click("#step")
        assert page.locator("#clock").inner_text() == "Step 2"
        with page.expect_download() as download:
            page.click("#save")
        assert download.value.suggested_filename == "reaction-diffusion-2.png"
        data = page.evaluate("""() => {
            function read() {
                const t=targets[0]; gl.bindFramebuffer(gl.FRAMEBUFFER,t.fb);
                const v=new Float32Array(t.w*t.h*4);
                gl.readPixels(0,0,t.w,t.h,gl.RGBA,gl.FLOAT,v);
                if(gl.getError()!==gl.NO_ERROR) throw Error('Simulation readback failed');
                return v;
            }
            reset();const initial=read();advanceSimulation(400);const evolved=read();
            let changed=0, low=1, high=0;
            for(let i=0;i<evolved.length;i+=4){
                const v=evolved[i+1]; if(!Number.isFinite(v)) throw Error('Nonfinite concentration');
                if(Math.abs(v-initial[i+1])>0.08)changed++;
                low=Math.min(low,v);high=Math.max(high,v);
            }
            show();const img=canvas.toDataURL();
            reset();const replay=read();
            return {changed:changed/(initial.length/4),low,high,img,repeat:initial.every((v,i)=>v===replay[i])};
        }""")
        assert data["repeat"] and data["changed"] > 0.1 and 0 <= data["low"] < 0.1 < data["high"] < 1, data.keys()
        img = data.pop("img")
        if args.save_simulation:
            (ROOT / "gallery/reaction-diffusion.png").write_bytes(base64.b64decode(img.split(",")[1]))
        page.select_option("#scene", "duct-smoke")
        page.click("#reset")
        page.click("#step")
        assert page.locator("#clock").inner_text() == "Step 2"
        cam_before = page.locator("#view").evaluate("c=>c.toDataURL()")
        page.get_by_role("slider", name="Camera orbit").fill("1.2")
        assert page.locator("#view").evaluate("c=>c.toDataURL()") != cam_before
        duct_check = page.evaluate("""() => {
            reset();
            stepDuct(8);
            const diag = duct.diag;
            gl.bindFramebuffer(gl.FRAMEBUFFER, diag.fb);
            const arr = new Float32Array(diag.w * diag.h * 4);
            gl.readPixels(0, 0, diag.w, diag.h, gl.RGBA, gl.FLOAT, arr);
            if (gl.getError() !== gl.NO_ERROR) throw Error('Duct readback failed');
            let pre2 = 0, post2 = 0, n = 0;
            for (let i = 0; i < arr.length; i += 4) {
                if (!Number.isFinite(arr[i]) || !Number.isFinite(arr[i + 3])) throw Error('Nonfinite duct field');
                pre2 += arr[i + 2] * arr[i + 2];
                post2 += arr[i + 3] * arr[i + 3];
                n++;
            }
            return { preDivL2: Math.sqrt(pre2 / n), postDivL2: Math.sqrt(post2 / n) };
        }""")
        assert duct_check["postDivL2"] < duct_check["preDivL2"] * 0.1, duct_check
        assert not errors, errors
        print(json.dumps({"scenes": len(checks), "meanRGB": checks, "simulation": data, "ductSmoke": duct_check, "diskTransfer": comparison}, indent=2))


if __name__ == "__main__":
    main()
