"""Regression coverage for dependency insertion around quality-preset preprocessor blocks."""
import contextlib
import io
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "skills/shader-art-coding/scripts"))
import glsl_tools as gt


class ConditionalPreamble(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.lib = gt.Library()

    def test_open_conditional_does_not_hide_dependencies(self):
        source = """#define QUALITY 2
#if QUALITY == 3
const int AA = 4;
#else
const int AA = 1;
#endif
float scene(vec2 p) { return gradientNoise(p); }
"""
        result = gt.bundle_source(self.lib, source)
        self.assertLess(result.index("#define QUALITY"), result.index("float gradientNoise("))
        self.assertLess(result.index("float gradientNoise("), result.index("#if QUALITY"))
        self.assertIn("const int AA = 1;", result)

    def test_balanced_macro_block_stays_before_library(self):
        source = """#define QUALITY 2
#if QUALITY == 3
#define AA 4
#else
#define AA 1
#endif
float scene(vec2 p) { return gradientNoise(p); }
"""
        result = gt.bundle_source(self.lib, source)
        self.assertLess(result.index("#endif"), result.index("float gradientNoise("))

    def test_indented_open_conditional_is_safe(self):
        source = "  #if QUALITY == 3\nconst int AA = 4;\n  #endif\nfloat scene(vec2 p) { return gradientNoise(p); }"
        result = gt.bundle_source(self.lib, source)
        self.assertLess(result.index("float gradientNoise("), result.index("#if QUALITY"))

    def test_multiline_define_and_comment_survive_insertion(self):
        source = ("// /* not a block comment\n"
                  "#define OFFSET(x) \\\n"
                  "   ((x) + 1.0) /* description\n"
                  "   continues */ float scene(float x) { return saturate(OFFSET(x)); }")
        result = gt.bundle_source(self.lib, source)
        code = gt.strip_comments(result)
        self.assertLess(code.index("((x) + 1.0)"), code.index("float saturate("))
        self.assertLess(code.index("float saturate("), code.index("float scene("))

    def test_trailing_backslash_terminates_parse(self):
        self.assertEqual(gt.parse("#define OFFSET \\")[0].name, "OFFSET")

    def test_comments_cannot_hide_a_call_or_introduce_another(self):
        source = "// /*\nfloat f(float x) { return saturate(x); }\n// */ fbm(x, 3)"
        result, _ = self.lib.bundle(source)
        self.assertIn("float saturate(", result)
        self.assertNotIn("float fbm(", result)

    def test_annotated_variant_changes_only_its_define(self):
        variants = gt.template_variants("// @variant QUALITY=3\n#define QUALITY 2 // budget\n#define DEBUG_MODE 0\n")
        self.assertEqual(variants[0][0], "quality-3")
        self.assertIn("#define QUALITY 3 // budget", variants[0][1])
        self.assertIn("#define DEBUG_MODE 0", variants[0][1])

    def test_combined_presets_include_defaults_and_deduplicate(self):
        src = """// @variant QUALITY=1
// @variant QUALITY=1
// @variant DEBUG_MODE=5
#define QUALITY 2
#define DEBUG_MODE 0
"""
        variants = dict(gt.preset_combinations(src))
        self.assertEqual(len(variants), 3)
        self.assertIn("#define DEBUG_MODE 5", variants["QUALITY=1, DEBUG_MODE=5"])
        self.assertIn("#define QUALITY 1", variants["QUALITY=1, DEBUG_MODE=5"])

    def test_missing_variant_define_is_rejected(self):
        with self.assertRaises(ValueError):
            gt.template_variants("// @variant QUALITY=3\n#define DEBUG_MODE 0\n")


class CompilerChecks(unittest.TestCase):
    def test_require_compiler(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp, "check.glsl")
            path.write_text("void mainImage(out vec4 c, in vec2 p){c = vec4(1.0);}")
            with mock.patch.object(gt.shutil, "which", return_value=None), contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(gt.main(["check", str(path)]), 0)
                self.assertEqual(gt.main(["check", "--require-compiler", str(path)]), 1)

    @unittest.skipUnless(shutil.which("glslangValidator"), "needs glslangValidator")
    def test_standalone_catches_missing_dependency(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
            path = Path(tmp, "check.glsl")
            path.write_text("void mainImage(out vec4 c, in vec2 p){c = vec4(saturate(p.x));}")
            self.assertEqual(gt.main(["check", str(path)]), 0)
            self.assertEqual(gt.main(["check", "--standalone", str(path)]), 1)
            path.write_text(gt.bundle_source(gt.Library(), path.read_text()))
            self.assertEqual(gt.main(["check", "--standalone", str(path)]), 0)

    @unittest.skipUnless(shutil.which("glslangValidator"), "needs glslangValidator")
    def test_bad_combination_is_reported(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()) as output:
            path = Path(tmp, "combination.glsl")
            path.write_text("""// @variant QUALITY=1
// @variant DEBUG_MODE=5
#define QUALITY 2
#define DEBUG_MODE 0
#if QUALITY == 1 && DEBUG_MODE == 5
#error incompatible
#endif
void mainImage(out vec4 c, in vec2 p){c = vec4(1.0);}
""")
            self.assertEqual(gt.main(["check", "--standalone", "--variants", str(path)]), 1)
            self.assertIn("QUALITY=1, DEBUG_MODE=5", output.getvalue())
            self.assertIn("1 error(s)", output.getvalue())

    @unittest.skipUnless(shutil.which("glslangValidator"), "needs glslangValidator")
    def test_batch_diagnostics_name_each_bad_file(self):
        units = {str(i): gt.SHADERTOY_PRELUDE + gt.MAIN_DEFS for i in range(68)}
        for i in ("1", "63", "64"):
            units[i] += "float bad = missingValue;"
        findings = gt.glslang_compile(units)
        self.assertEqual([f.where for f in findings], ["1", "63", "64"])
        self.assertTrue(all("missingValue" in f.message for f in findings))


class ShaderLint(unittest.TestCase):
    def test_smoothstep_edges(self):
        for edges in ("1., .25", "2e-2, 0.02", "-0.2, -1.0"):
            self.assertTrue(gt.lint_shader(f"smoothstep({edges}, x)", "test", False))
        source = "smoothstep(-0.5, 0.0, x) + smoothstep(lo, hi, x); // smoothstep(1., 0., x)"
        self.assertFalse(gt.lint_shader(source, "test", False))


if __name__ == "__main__":
    unittest.main()
