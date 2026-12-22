"""Offline checks for the upstream TDLib build scripts."""

import shlex
import subprocess
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class BuildScriptTests(unittest.TestCase):
    def test_windows_generator_follows_the_installed_generation(self):
        script = (ROOT / "scripts" / "build-desktop-lib.sh").read_text()
        start = script.index("    vs_generator='Visual Studio 17 2022'")
        end = script.index('    cmake -S "$TD_SOURCE"', start)
        selector = script[start:end]
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary) / "vs18"
            command = (
                "cygpath() { printf '%s' " + shlex.quote(str(directory)) + "; }\n"
                + selector + "\nprintf '%s' \"$vs_generator\""
            )

            def selected():
                return subprocess.run(
                    ["bash", "-c", command],
                    check=True,
                    capture_output=True,
                    text=True,
                ).stdout

            self.assertEqual(selected(), "Visual Studio 17 2022")
            directory.mkdir()
            self.assertEqual(selected(), "Visual Studio 18 2026")

    def test_build_scripts_fetch_official_upstream_without_patches(self):
        for name in (
            "build-android-libs.sh",
            "build-desktop-lib.sh",
            "build-ios-xcframework.sh",
        ):
            script = (ROOT / "scripts" / name).read_text()
            with self.subTest(script=name):
                self.assertIn(
                    'TD_REPO="${TD_REPO:-https://github.com/tdlib/td.git}"', script
                )
                self.assertIn('TD_COMMIT="${TD_COMMIT:-master}"', script)
                self.assertNotIn("apply-mithka-patches", script)
                self.assertNotIn("td_mithka_", script)
                self.assertNotIn("patch_openssl", script)


if __name__ == "__main__":
    unittest.main()
